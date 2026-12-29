#!/usr/bin/env bash
set -Eeuo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

fail() { printf 'Erro: %s\n' "$*" >&2; exit 1; }
usage() {
  echo 'Uso: ./deploy-production.sh [--init] [--recreate]'
  echo '  --init      permite criar o volume e inicializar um banco vazio na primeira instalação'
  echo '  --recreate  substitui o container do PostgreSQL mantendo o volume'
}

init=false
options=()
for arg in "$@"; do
  case "$arg" in
    --init) init=true ;;
    --recreate) options+=(--force-recreate) ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

exec 9<deploy-production.sh
flock -n 9 || fail 'Já existe um deploy do banco em andamento.'
: "${RUMO_POSTGRES_PASSWORD_FILE:?Exporte o caminho absoluto da senha administrativa}"
[[ $RUMO_POSTGRES_PASSWORD_FILE = /* && -f $RUMO_POSTGRES_PASSWORD_FILE && -s $RUMO_POSTGRES_PASSWORD_FILE ]] ||
  fail 'O arquivo de senha administrativa deve existir, ter conteúdo e usar caminho absoluto.'
export RUMO_POSTGRES_VOLUME=${RUMO_POSTGRES_VOLUME:-rumo-bd-prod_postgres-data}
export RUMO_PROD_NETWORK=${RUMO_PROD_NETWORK:-rumo-insights-prod}
[[ $RUMO_POSTGRES_VOLUME =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+$ && $RUMO_POSTGRES_VOLUME != rumo-bd-dev_postgres-data ]] ||
  fail 'Nome de volume de produção inválido.'
[[ $RUMO_PROD_NETWORK =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+$ && $RUMO_PROD_NETWORK != rumo-insights-dev ]] ||
  fail 'Nome de rede de produção inválido.'

compose=(docker compose --env-file /dev/null -p rumo-bd-prod -f compose.prod.yml)
"${compose[@]}" config --quiet
docker info >/dev/null
existing=$("${compose[@]}" ps -aq postgres)
if [[ -n $existing ]]; then
  mounted=$(docker inspect --format '{{range .Mounts}}{{if eq .Destination "/var/lib/postgresql"}}{{.Name}}{{end}}{{end}}' "$existing")
  [[ $mounted = "$RUMO_POSTGRES_VOLUME" ]] || fail "O container existente usa outro volume ($mounted). Deploy interrompido."
fi

if ! docker volume inspect "$RUMO_POSTGRES_VOLUME" >/dev/null 2>&1; then
  [[ $init = true && -z $existing ]] || fail "Volume $RUMO_POSTGRES_VOLUME ausente. Confira o host e o backup. Use --init apenas na primeira instalação."
  docker volume create "$RUMO_POSTGRES_VOLUME" >/dev/null
fi
attached=$(docker ps -q --no-trunc --filter "volume=$RUMO_POSTGRES_VOLUME")
[[ -z $attached || $attached = "$existing" ]] ||
  fail 'Outro container está usando o volume escolhido. Confira a instalação antes de prosseguir.'
if ! docker network inspect "$RUMO_PROD_NETWORK" >/dev/null 2>&1; then
  docker network create --internal "$RUMO_PROD_NETWORK" >/dev/null
fi
[[ $(docker network inspect -f '{{.Internal}}' "$RUMO_PROD_NETWORK") = true ]] ||
  fail 'A rede do banco deve ser interna. Verifique RUMO_PROD_NETWORK.'

# Use PGDATA from the exact Compose image. Never let a different major version
# initialize an empty directory beside a cluster already on this volume.
image=$("${compose[@]}" config --images)
docker run --rm --network none --entrypoint sh \
  --mount "type=volume,source=$RUMO_POSTGRES_VOLUME,target=/var/lib/postgresql,readonly,volume-nocopy" \
  "$image" -ec '
    if [ -s "$PGDATA/PG_VERSION" ]; then
      [ "$(cat "$PGDATA/PG_VERSION")" = "$PG_MAJOR" ] && [ -s "$PGDATA/global/pg_control" ] ||
        { echo "Cluster incompleto ou versão incompatível." >&2; exit 1; }
    elif [ "$1" != true ] || [ -n "$(find /var/lib/postgresql -mindepth 1 -maxdepth 1 -print -quit)" ]; then
      echo "Cluster PostgreSQL ausente ou incompatível no volume. Inicialização recusada." >&2
      exit 1
    fi
  ' check "$init"

printf 'Volume persistente: %s\n' "$RUMO_POSTGRES_VOLUME"
"${compose[@]}" up -d --wait --wait-timeout 180 "${options[@]}" postgres
"${compose[@]}" exec -T postgres sh /usr/local/bin/rumo-migrate
"${compose[@]}" exec -T postgres psql -X -U rumo_admin -d rumo -v ON_ERROR_STOP=1 \
  -c 'SELECT current_database() AS banco, max(version) AS versao FROM rumo_meta.schema_migrations;'

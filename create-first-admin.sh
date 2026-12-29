#!/usr/bin/env bash
set -Eeuo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

usage() {
  cat <<'HELP'
Uso: ./create-first-admin.sh [--dev | --production] [operação]
  --first-admin    primeiro administrador da Rumo para o emissor
  --company        nova empresa e sua primeira conta administradora
  --company-user   conta administradora adicional em uma empresa pelo UUID

Sem argumentos, escolha o ambiente e a operação no menu.
Exporte RUMO_OIDC_ISSUER conforme a API. Em produção, exporte também
RUMO_POSTGRES_PASSWORD_FILE. O usuário já deve existir no provedor com MFA.
HELP
}
fail() { printf 'Erro: %s\n' "$*" >&2; exit 1; }
ask() {
  local answer
  printf '%s ' "$1" >&2
  IFS= read -r answer || fail 'Entrada interrompida.'
  [[ -n $answer && $answer != *[[:cntrl:]]* && $answer != [[:space:]]* && $answer != *[[:space:]] ]] ||
    fail 'Informe um valor sem caracteres de controle ou espaços nas extremidades.'
  printf '%s' "$answer"
}

target=
operation=
for arg in "$@"; do
  case "$arg" in
    --dev|--production)
      [[ -z $target ]] || fail 'Escolha um único ambiente.'
      target=${arg#--} ;;
    --first-admin|--company|--company-user)
      [[ -z $operation ]] || fail 'Escolha uma única operação.'
      operation=${arg#--} ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

if [[ -z $target ]]; then
  case "$(ask 'Ambiente [1] DEV  [2] Produção:')" in
    1) target=dev ;;
    2) target=production ;;
    *) fail 'Ambiente inválido.' ;;
  esac
fi
if [[ -z $operation ]]; then
  case "$(ask '[1] Primeiro admin Rumo  [2] Nova empresa com admin  [3] Admin em empresa existente:')" in
    1) operation=first-admin ;;
    2) operation=company ;;
    3) operation=company-user ;;
    *) fail 'Operação inválida.' ;;
  esac
fi

issuer=${RUMO_OIDC_ISSUER:-}
[[ $issuer =~ ^https://[A-Za-z0-9.-]+(:[0-9]+)?(/[^?#[:space:][:cntrl:]]*)?$ ]] ||
  fail 'Exporte RUMO_OIDC_ISSUER com o emissor HTTPS exato da API.'
if [[ $target = production ]]; then
  : "${RUMO_POSTGRES_PASSWORD_FILE:?Exporte o caminho da senha administrativa usado no deploy}"
  compose=(docker compose --env-file /dev/null -p rumo-bd-prod -f compose.prod.yml)
  dbuser=rumo_admin
else
  compose=(docker compose -p rumo-bd-dev -f compose.yml)
  dbuser=rumo_dev
fi
db=("${compose[@]}" exec -T postgres psql -X -v ON_ERROR_STOP=1 -U "$dbuser" -d rumo)
"${db[@]}" -qAtc 'SELECT 1 FROM rumo_meta.schema_migrations WHERE version=67' </dev/null | grep -qx 1 ||
  fail 'Confira o container e aplique as migrações antes do cadastro.'

printf 'Ambiente %s | Emissor %s | Operação %s\n' "$target" "$issuer" "$operation"
company=
company_id=
case "$operation" in
  first-admin) company='Rumo Insights' ;;
  company) company=$(ask 'Nome da nova empresa:') ;;
  company-user)
    company_id=$(ask 'UUID da empresa existente:')
    [[ $company_id =~ ^[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}$ ]] || fail 'UUID inválido.'
    company=$("${db[@]}" -qAt -v issuer="$issuer" -v org="$company_id" <<'SQL'
SELECT name FROM rumo.organizations WHERE id=:'org' AND kind='client'
  AND archived_at IS NULL AND rumo.organization_in_issuer(id, :'issuer');
SQL
)
    [[ -n $company ]] || fail 'Empresa indisponível para este emissor.' ;;
esac
name=$(ask 'Nome completo da pessoa:')
email=$(ask 'E-mail individual:')
[[ $email =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ && ${#email} -le 254 ]] || fail 'E-mail inválido.'
subject=$(ask 'Identificador sub do usuário neste cliente OIDC (não cole o token):')
[[ ${#subject} -le 255 && $subject != *[[:space:]]* ]] || fail 'Confira o identificador sub.'
printf 'Conceder administração de %s a %s <%s> em %s.\n' "$company" "$name" "$email" "$target"
[[ $(ask 'Digite CRIAR para confirmar:') = CRIAR ]] || fail 'Cadastro cancelado.'

"${db[@]}" -q -v operation="$operation" -v issuer="$issuer" -v subject="$subject" \
  -v company="$company" -v org="$company_id" -v name="$name" -v email="$email" < provision-account.sql
printf 'Cadastro concluído. Use “Entrar com minha conta” e conclua o MFA no provedor.\n'

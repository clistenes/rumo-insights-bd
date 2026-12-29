#!/usr/bin/env bash
set -Eeuo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

usage() {
  cat <<'HELP'
Uso: ./create-first-admin.sh [--dev | --production] [operação]
  --first-admin    primeiro administrador da Rumo para o emissor
  --company        nova empresa e sua primeira conta administradora
  --company-user   conta administradora adicional em uma empresa pelo UUID
  --partner        nova parceira e sua primeira conta de gestão
  --grant-role     conceder um perfil a uma conta nova ou existente
  --revoke-role    retirar um perfil da conta na organização indicada
  --grant-credential   habilitar assinatura após verificar registro profissional
  --revoke-credential  revogar credencial de assinatura pelo UUID
  --list-access    consultar perfis e credenciais da identidade no emissor

Automação da API em produção: --check-first-admin confere o cadastro e
--ensure-first-admin cria a conta ou reconhece o mesmo administrador ativo.
Esses modos leem RUMO_FIRST_ADMIN_NAME, RUMO_FIRST_ADMIN_EMAIL e RUMO_FIRST_ADMIN_SUB.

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
    --first-admin|--company|--company-user|--partner|--check-first-admin|--ensure-first-admin|\
    --grant-role|--revoke-role|--grant-credential|--revoke-credential|--list-access)
      [[ -z $operation ]] || fail 'Escolha uma única operação.'
      operation=${arg#--} ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

auto=false
if [[ $operation = check-first-admin || $operation = ensure-first-admin ]]; then
  [[ $target = production ]] || fail 'A automação exige --production explícito.'
  auto=true
fi
if [[ -z $target ]]; then
  case "$(ask 'Ambiente [1] DEV  [2] Produção:')" in
    1) target=dev ;;
    2) target=production ;;
    *) fail 'Ambiente inválido.' ;;
  esac
fi
if [[ -z $operation ]]; then
  printf '%s\n' '[1] Primeiro admin Rumo  [2] Nova empresa com admin  [3] Admin em empresa existente' \
    '[4] Nova parceira  [5] Conceder perfil  [6] Revogar perfil' \
    '[7] Habilitar assinatura  [8] Revogar credencial  [9] Consultar acessos' >&2
  case "$(ask 'Operação:')" in
    1) operation=first-admin ;;
    2) operation=company ;;
    3) operation=company-user ;;
    4) operation=partner ;;
    5) operation=grant-role ;;
    6) operation=revoke-role ;;
    7) operation=grant-credential ;;
    8) operation=revoke-credential ;;
    9) operation=list-access ;;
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
role=
kind=client
credential=
label=
valid_through=
ask_uuid() {
  local id
  id=$(ask "$1")
  [[ $id =~ ^[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}$ ]] || fail 'UUID inválido.'
  printf '%s' "$id"
}
case "$operation" in
  grant-role|revoke-role)
    cat >&2 <<'ROLES'
Rumo     rumo_admin, method_admin, method_reviewer, library_curator, commercial, finance
Parceira partner_admin, partner_consultant
Cliente  client_admin, client_monitor, cycle_reviewer, effect_reviewer, journey_member,
         plan_member, support_directory, method_directory
ROLES
    role=$(ask 'Código de um perfil:')
    case "$role" in
      rumo_admin|method_admin|method_reviewer|library_curator|commercial|finance) kind=rumo ;;
      partner_admin|partner_consultant) kind=partner ;;
      client_admin|client_monitor|cycle_reviewer|effect_reviewer|journey_member|plan_member|support_directory|method_directory) kind=client ;;
      *) fail 'Perfil desconhecido.' ;;
    esac ;;
  grant-credential|revoke-credential) role=cycle_reviewer ;;
esac
case "$operation" in
  first-admin|check-first-admin|ensure-first-admin) company='Rumo Insights' ;;
  company) company=$(ask 'Nome da nova empresa:') ;;
  partner) company=$(ask 'Nome da nova parceira:') ;;
  company-user|grant-role|revoke-role|grant-credential|revoke-credential)
    if [[ $kind = rumo ]]; then
      company_id=$("${db[@]}" -qAt -v issuer="$issuer" <<'SQL'
SELECT id FROM rumo.organizations WHERE kind='rumo' AND archived_at IS NULL
  AND rumo.organization_in_issuer(id, :'issuer');
SQL
)
      [[ -n $company_id && $company_id != *$'\n'* ]] || fail 'Confira o primeiro administrador deste emissor.'
    else
      company_id=$(ask_uuid 'UUID da empresa ou parceira existente:')
    fi
    company=$("${db[@]}" -qAt -v issuer="$issuer" -v org="$company_id" -v kind="$kind" <<'SQL'
SELECT name FROM rumo.organizations WHERE id=:'org' AND kind=:'kind'
  AND archived_at IS NULL AND rumo.organization_in_issuer(id, :'issuer');
SQL
)
    [[ -n $company && $company != *[[:cntrl:]]* ]] || fail 'Organização indisponível para este perfil ou emissor.'
    printf 'Organização %s (%s)\n' "$company" "$company_id" ;;
esac
if [[ $auto = true ]]; then
  name=${RUMO_FIRST_ADMIN_NAME:?Informe o nome da primeira pessoa administradora}
  email=${RUMO_FIRST_ADMIN_EMAIL:?Informe o e-mail individual}
  subject=${RUMO_FIRST_ADMIN_SUB:?Informe o identificador sub do provedor}
  for value in "$name" "$email" "$subject"; do
    [[ $value != *[[:cntrl:]]* && $value != [[:space:]]* && $value != *[[:space:]] ]] ||
      fail 'Dados de cadastro com caracteres de controle ou espaços nas extremidades.'
  done
else
  name=
  case "$operation" in
    list-access|revoke-role|grant-credential|revoke-credential) ;;
    *) name=$(ask 'Nome completo da pessoa:') ;;
  esac
  email=$(ask 'E-mail individual:')
  subject=$(ask 'Identificador sub do usuário neste cliente OIDC (não cole o token):')
fi
[[ $email =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ && ${#email} -le 254 ]] || fail 'E-mail inválido.'
[[ ${#subject} -le 255 && $subject != *[[:space:]]* ]] || fail 'Confira o identificador sub.'
if [[ $operation = list-access ]]; then
  "${db[@]}" -q -v issuer="$issuer" -v subject="$subject" -v email="$email" <<'SQL'
SELECT a.id AS conta,p.name AS pessoa,o.id AS organizacao,o.name AS nome,g.role_code AS perfil,
       g.expires_at AS fim_do_perfil,c.id AS credencial,c.label AS registro,c.expires_at AS fim_da_credencial
FROM rumo.accounts a JOIN rumo.people p ON p.id=a.person_id
JOIN rumo.access_grants g ON g.account_id=a.id JOIN rumo.organizations o ON o.id=g.organization_id
LEFT JOIN rumo.report_credentials c ON c.organization_id=o.id AND c.account_id=a.id
  AND g.role_code='cycle_reviewer' AND c.revoked_at IS NULL AND (c.expires_at IS NULL OR c.expires_at>now())
WHERE a.identity_issuer=:'issuer' AND a.identity_subject=:'subject' AND lower(btrim(p.email))=lower(:'email')
  AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at>now())
ORDER BY o.name,g.role_code;
SQL
  exit 0
fi
if [[ -n $role ]]; then
  case "$operation" in
    grant-credential)
      label=$(ask 'Registro profissional conferido, como deve aparecer no relatório:')
      valid_through=$(ask 'Último dia da autorização de assinatura (AAAA-MM-DD, Fortaleza):')
      [[ $valid_through =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || fail 'Use AAAA-MM-DD.'
      printf 'Registro %s válido até %s inclusive. Confirme somente após verificar a habilitação.\n' "$label" "$valid_through" ;;
    revoke-credential)
      credential=$(ask_uuid 'UUID da credencial, disponível em --list-access:')
      printf 'Credencial %s\n' "$credential" ;;
    revoke-role)
      [[ $role != cycle_reviewer ]] || printf 'Serão revogadas também as credenciais de assinatura desta conta nesta empresa.\n'
      [[ $role != partner_consultant ]] || printf 'Serão encerradas também as atribuições do consultor nesta parceira.\n' ;;
  esac
  reason=$(ask 'Justificativa da operação ou referência da autorização:')
  confirmation=CONCEDER
  if [[ $operation = revoke-* ]]; then confirmation=REVOGAR; fi
  printf '%s | %s | %s | %s | %s <%s> | sub %s\n' "$target" "$operation" "$company" "$role" "$name" "$email" "$subject"
  [[ $(ask "Digite $confirmation para confirmar:") = "$confirmation" ]] || fail 'Operação cancelada.'
  "${db[@]}" -q -v operation="$operation" -v issuer="$issuer" -v subject="$subject" \
    -v company="$company" -v org="$company_id" -v name="$name" -v email="$email" -v role="$role" \
    -v reason="$reason" -v label="$label" -v valid_through="$valid_through" -v credential="$credential" < manage-access.sql
  printf 'Operação registrada. A pessoa deve entrar novamente para atualizar os acessos.\n'
  exit 0
fi
if [[ $auto = false ]]; then
  printf 'Conceder administração de %s a %s <%s> em %s.\n' "$company" "$name" "$email" "$target"
  [[ $(ask 'Digite CRIAR para confirmar:') = CRIAR ]] || fail 'Cadastro cancelado.'
fi

"${db[@]}" -q -v operation="$operation" -v issuer="$issuer" -v subject="$subject" \
  -v company="$company" -v org="$company_id" -v name="$name" -v email="$email" < provision-account.sql
if [[ $auto = true ]]; then
  printf 'Verificação do primeiro administrador concluída.\n'
  exit 0
fi
printf 'Cadastro concluído. Use “Entrar com minha conta” e conclua o MFA no provedor.\n'

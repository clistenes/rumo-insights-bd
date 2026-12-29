# Rumo Insights | Banco de dados

PostgreSQL 19.0 em Docker, com volume persistente e migrações SQL numeradas. O Compose cria o banco `rumo` ao inicializar um volume novo. A migração cria a estrutura de dados nesse banco.

[Desenvolvimento](#iniciar-o-banco-de-desenvolvimento) · [Primeiro acesso e empresas](#primeiro-acesso-e-empresas) · [Perfis e credenciais](#perfis-e-credenciais) · [Produção no Lightsail](#produção)

## Iniciar o banco de desenvolvimento

Execute os comandos na raiz de `bd/`, com Docker e Compose ativos. Crie a rede compartilhada uma vez por computador. Se ela já existir, pule este comando.

```sh
docker network create rumo-insights-dev
```

O Compose usa a imagem oficial `postgres:19.0-trixie`. O comando `up` baixa a imagem se ela estiver ausente e espera o PostgreSQL ficar saudável. Em seguida, aplique as migrações.

```sh
docker compose up -d --wait postgres
docker compose exec -T postgres sh /usr/local/bin/rumo-migrate
```

## Primeiro acesso e empresas

O [create-first-admin.sh](create-first-admin.sh) cadastra os acessos individuais em DEV e produção. Execute em Bash na pasta `bd/`, em um terminal administrativo no host do PostgreSQL. O script usa o container em execução, com as migrações aplicadas até pelo menos a 0067. O deploy pode ser repetido sem recriar as contas.

### Primeiro administrador pelo build de produção

O [build da API com Auth0](../api/README.md#preparação-automática-com-auth0) pode criar a aplicação OIDC e o primeiro administrador no Lightsail. Atualize os dois repositórios e aplique as migrações do BD primeiro. Em `api/`, use `./build-production.sh --bootstrap` para preparar ou `./deploy-production.sh --bootstrap` para preparar e publicar. Nesse fluxo, pule o cadastro manual `--first-admin`.

O build usa `--production --check-first-admin` para conferir o banco antes de registrar o cliente no Auth0. Após validar a identidade, usa `--production --ensure-first-admin` para criar o acesso em uma transação. A repetição com o mesmo emissor, `sub` e e-mail reconhece o administrador ativo. Uma concessão revogada, uma conta desativada ou um administrador diferente bloqueia a operação. Os modos automáticos não estão disponíveis em DEV. As operações de empresa continuam no assistente.

### Preparar as identidades

1. Configure o [login OIDC da API](../api/docs/acesso-individual.md) e use um cliente próprio de cada ambiente. Cadastre no provedor uma identidade para você e outra para a administradora da empresa. Habilite MFA para as duas.
2. No provedor, confirme o [emissor e o identificador individual](https://openid.net/specs/openid-connect-core-1_0.html#ClaimStability). Exporte o `RUMO_OIDC_ISSUER` da API exatamente como o campo `iss`. Anote o `sub` de cada pessoa para o cliente dessa instalação. É esse identificador que determina quem recebe o acesso. Confira a titularidade antes de confirmar. O e-mail serve para o cadastro.
3. Mantenha senhas, tokens e segredos no provedor e nos arquivos protegidos do servidor. O assistente não cria contas no provedor, não pede senha e não envia e-mail. Os nomes de usuário do PostgreSQL são exclusivos do banco.

### Executar o assistente

Sem parâmetros, `./create-first-admin.sh` mostra os menus de ambiente e operação. Os atalhos abaixo levam às mesmas perguntas. Use a URL real do emissor no lugar do exemplo.

```bash
# Desenvolvimento
export RUMO_OIDC_ISSUER=https://identidade-dev.exemplo.com
./create-first-admin.sh --dev --first-admin
./create-first-admin.sh --dev --company
```

```bash
# Produção, no Lightsail, com os caminhos do deploy
export RUMO_POSTGRES_PASSWORD_FILE=/etc/rumo/postgres-password
export RUMO_OIDC_ISSUER=https://identidade.exemplo.com
./create-first-admin.sh --production --first-admin
./create-first-admin.sh --production --company
```

| Opção | Dados e resultado |
| --- | --- |
| `--first-admin` | Informe seu nome, e-mail e `sub`. Cria a organização Rumo Insights e a primeira conta `rumo_admin` uma única vez por emissor. |
| `--company` | Informe o nome da empresa, nome da pessoa, e-mail e `sub`. Cria uma cliente direta e uma conta `client_admin` restrita a essa empresa. |
| `--company-user` | Informe o UUID da cliente existente, nome, e-mail e `sub` da nova pessoa. Adiciona outra conta `client_admin` à empresa confirmada, sem duplicar o cadastro da empresa. |
| `--partner` | Informe o nome da nova parceira e os dados da pessoa gestora. Cria a parceira e a conta `partner_admin`. Para uma parceira já cadastrada pela interface, use `--grant-role` com o UUID dela. |

Confira a operação, o ambiente, o emissor, a empresa e a identidade. Digite `CRIAR` para gravar. Guarde o UUID da empresa exibido no resultado. Para uma conta adicional, execute `./create-first-admin.sh --dev --company-user` ou `./create-first-admin.sh --production --company-user`. Para funções de menor privilégio, use **Convidar pessoas para a empresa** na interface da cliente.

### Exemplo para Rosalina

Depois de criar seu primeiro administrador, execute `--company` no ambiente escolhido. Informe o nome da empresa que Rosalina administrará, o nome dela, seu e-mail individual e o `sub` da conta dela. Rosalina acessa o site, escolhe **Entrar com minha conta** e conclui o MFA. Em **Acessos ativos**, confira o nome da empresa e **Administração da cliente**. O painel inicial pode mostrar **Nenhum ciclo oficial disponível**. Antes do primeiro ciclo, conclua a [publicação do instrumento](#publicar-o-instrumento-e-preparar-o-primeiro-ciclo).

## Perfis e credenciais

Use um terminal administrativo no host do banco, com as variáveis do [ambiente escolhido](#executar-o-assistente). As operações desta seção são interativas nos dois ambientes. O operador deve confirmar no provedor a identidade de cada pessoa e conferir a autorização para a organização e o perfil. Conserve o identificador de quem autorizou a operação na justificativa. O assistente registra o usuário do PostgreSQL e o motivo na trilha.

Para adicionar uma função, use um dos comandos abaixo e escolha **um** código da tabela. Para a Rumo, o assistente localiza a organização pelo emissor. Para cliente ou parceira informe o UUID que o cadastro retornou. Em seguida, informe nome, e-mail, `sub` e justificativa. Confira os dados antes de digitar `CONCEDER`.

```bash
./create-first-admin.sh --dev --grant-role
./create-first-admin.sh --production --grant-role
```

| Organização | Código | Alcance |
| --- | --- | --- |
| Rumo | `rumo_admin` | Administração adicional da plataforma |
| Rumo | `method_admin`, `method_reviewer` | Autoria e publicação do método, ou revisão independente, em contas distintas |
| Rumo | `library_curator` | Curadoria da biblioteca |
| Rumo | `commercial`, `finance` | Operação comercial ou financeira |
| Parceira | `partner_admin`, `partner_consultant` | Gestão da carteira ou consultoria por atribuição. A conta da pessoa consultora deve pertencer à parceira. A gestão define o acesso a cada cliente na interface. |
| Cliente | `client_admin`, `client_monitor` | Administração ou acompanhamento. Vincule quem acompanha a um ciclo autorizado. |
| Cliente | `cycle_reviewer`, `effect_reviewer` | Revisão técnica da avaliação ou revisão de eficácia |
| Cliente | `journey_member`, `plan_member` | Equipes da Jornada ou do Plano. A edição depende das configurações e das atribuições do projeto. |
| Cliente | `support_directory`, `method_directory` | Consulta cadastral de suporte ou metodologia para a cliente indicada |

Para uma pessoa já cadastrada, repita o nome, o e-mail e o `sub` originais. O script reutiliza a conta daquele emissor e preserva os outros vínculos. Se existir apenas um contato ativo sem conta, nome e e-mail coincidentes permitem associá-lo. Um perfil já ativo, uma identidade incompatível ou uma conta desativada impedem a concessão. A operação não altera dados no provedor.

### Publicar o instrumento e preparar o primeiro ciclo

1. Conceda `method_admin` à pessoa autorizada a submeter a edição. Pode ser a conta de administração da Rumo se essa pessoa também tiver tal atribuição. Execute `--grant-role` novamente e conceda `method_reviewer` a outra pessoa, com identidade própria. Repita a preparação em cada emissor de DEV ou produção.
2. A pessoa autora entra na aplicação, abre **Revisão do COPSOQ II-Br da plataforma**, confere o pacote, informa os direitos de uso e anexa o manual técnico. Em seguida, escolhe **Submeter edição para revisão**.
3. A pessoa revisora entra com a própria conta, confere o pacote, o manual e os gabaritos. Somente se aprovar a edição, registra o parecer favorável com a evidência da revisão.
4. A pessoa autora volta à edição revisada e escolhe **Publicar esta versão do COPSOQ II-Br**. O assistente e o build preservam esse processo de aprovação humana.
5. A administração Rumo configura plano, contrato, vigência e capacidade para a cliente direta. A administração da cliente registra estrutura e população, abre **Preparar novo ciclo** e seleciona a edição publicada. Para revisão de resultados e relatórios, conceda `cycle_reviewer` à pessoa autorizada com o UUID da **cliente**. A assinatura requer também a credencial abaixo.

### Conferir acessos, habilitar assinatura e revogar

Use `--dev` para os exemplos abaixo ou substitua por `--production` no Lightsail. Cada comando é uma operação independente. Alterar perfis ou credenciais encerra as sessões da pessoa na aplicação. Após a alteração, entre novamente com MFA para conferir o novo acesso.

| Operação | Procedimento |
| --- | --- |
| `./create-first-admin.sh --dev --list-access` | Informe e-mail e `sub` para consultar as concessões vigentes, UUIDs das organizações e credenciais de assinatura vinculadas. |
| `./create-first-admin.sh --dev --grant-credential` | Após verificar a habilitação profissional, informe UUID da cliente, e-mail, `sub`, registro como deve aparecer no relatório, último dia autorizado em `AAAA-MM-DD` e justificativa. Confirme com `CONCEDER`. Exige `cycle_reviewer` ativo na cliente. A autorização inicia na gravação e termina à meia-noite de Fortaleza após o dia escolhido. |
| `./create-first-admin.sh --dev --revoke-credential` | Informe UUID da cliente, e-mail, `sub`, UUID da credencial e justificativa. Confirme com `REVOGAR`. Preserva o papel de revisão e o histórico dos relatórios assinados. Para substituir uma credencial vigente, revogue a anterior primeiro. |
| `./create-first-admin.sh --dev --revoke-role` | Informe o código, a organização quando solicitada, e-mail, `sub` e justificativa. Confirme com `REVOGAR`. Preserva outros perfis e impede retirar o último administrador ativo da Rumo. |

A retirada de um perfil também cancela convites pendentes para esse mesmo perfil e endereço na organização. A retirada de `cycle_reviewer` revoga as credenciais de assinatura da conta naquela cliente. A retirada de `partner_consultant` encerra as atribuições da conta na carteira dessa parceira. Antes de reconceder acesso à Jornada, ao Plano ou ao acompanhamento, confira os vínculos anteriores de atividade, execução e ciclo, que permanecem registrados.

### Verificações e manutenção

- A criação de clientes e a concessão de perfis requerem uma administração Rumo ativa no mesmo emissor. Os comandos de cadastro inicial exigem identidade e e-mail novos. Use `--grant-role` para ampliar explicitamente os acessos de uma conta existente.
- Cada alteração é transacional e auditada. As concessões são bloqueadas para organização de outro emissor, arquivada ou cliente com contrato restrito. Para recuperar a primeira conta, use a recuperação de acesso no provedor, preservando o `sub`.
- Se o login falhar, confira a origem HTTPS da API, o retorno `/auth/callback`, o `iss`, o `sub` e a confirmação de MFA do provedor. A API reconhece `mfa` em `amr` ou uma classe confiável em `RUMO_OIDC_MFA_ACR`.
- A migração 0067 revoga as permissões e os convites pendentes das identidades `rumo-local-demo`, invalida sessões e remove os identificadores e dados pessoais fictícios. Mantém os IDs arquivados referenciados pela auditoria e por documentos. As contas OIDC ficam intactas.
- Para validar os fluxos em PostgreSQL temporário, execute `python3 -B tests/first_admin.py`. As cargas históricas em `tests/fixtures/` são exclusivas de testes isolados.

## Consultar e operar o container

| Tarefa | Comando |
| --- | --- |
| Consultar o status | `docker compose ps postgres` |
| Acompanhar os logs | `docker compose logs -f postgres` |
| Abrir o cliente SQL | `docker compose exec postgres psql -U rumo_dev -d rumo` |
| Parar o banco e preservar o volume | `docker compose stop postgres` |

Para ver as migrações registradas:

```sh
docker compose exec -T postgres psql -U rumo_dev -d rumo -c "SELECT version, filename, applied_at FROM rumo_meta.schema_migrations ORDER BY version;"
```

A API acessa `postgres:5432` pela rede Docker. A senha local é configurável por `RUMO_DB_PASSWORD` e deve coincidir com a da API. O PostgreSQL lê a senha de inicialização ao criar o volume pela primeira vez.

Com o banco pronto, veja o [guia da API](../api/README.md) e o [guia do frontend](../app/README.md) para subir o ambiente completo.

## Evoluir o schema

A primeira migração cria organizações e carteiras, cadastros de pessoas e contas, concessões de acesso, unidades, setores e funções, versões do instrumento, ciclos e suas liberações, convites, submissões e auditoria. As submissões ficam em um schema separado, sem vínculo direto a pessoa, conta ou convite. O schema inicial nasce sem dados de exemplo. Acrescentar apuração, Jornada, planos e documentos em migrações dos respectivos módulos, conforme os contratos da API. Veja o [modelo de dados](docs/modelo-de-dados.md).

1. Criar o próximo arquivo em `migrations/`, por exemplo `0002_nome_da_alteracao.sql`. Usar quatro dígitos e um nome em minúsculas com palavras separadas por sublinhado.
2. Manter cada arquivo já aplicado intacto. Para corrigir algo, criar outra versão.
3. Rodar `docker compose exec -T postgres sh /usr/local/bin/rumo-migrate` antes de usar o código que depende da alteração.

O executor aplica as pendências em ordem dentro de uma transação, serializa execuções concorrentes e registra versão, nome, hash SHA-256 e data. Uma nova execução ignora versões já aplicadas. O lote é revertido se qualquer comando falhar. Os scripts devem usar SQL compatível com transações e deixar o controle de transação com o executor. A pasta de migrações é montada como somente leitura nos containers.

## Cópia e conferência em desenvolvimento

O volume do Compose permanece disponível após `docker compose stop postgres`. Para guardar uma cópia lógica em um diretório local, use o formato de arquivo do PostgreSQL. O comando imprime a pasta temporária que recebeu a cópia.

```sh
backup_dir=$(mktemp -d)
docker compose exec -T postgres pg_dump -Fc --no-owner --no-acl -U rumo_dev rumo > "$backup_dir/rumo.dump"
echo "$backup_dir"
```

Para conferir a cópia, crie um banco vazio separado no PostgreSQL de desenvolvimento. Os comandos a seguir usam o nome `rumo_conferencia` para uma primeira conferência. Escolha outro nome livre caso já exista.

```sh
docker compose exec -T postgres createdb -U rumo_dev -T template0 rumo_conferencia
docker compose exec -T postgres pg_restore --exit-on-error --single-transaction --no-owner --no-acl -U rumo_dev -d rumo_conferencia < "$backup_dir/rumo.dump"
docker compose exec -T -e POSTGRES_DB=rumo_conferencia postgres sh /usr/local/bin/rumo-migrate
```

Compare as contagens de ciclos, submissões e eventos na origem e no destino considerando o instante da cópia. Com o checkout correspondente à origem, o executor reconhece as migrações pelos hashes. Em 02/12/2026 essa restauração foi conferida com dados fictícios em uma instância PostgreSQL 19 isolada. [Evidência no plano](../api/docs/plano-execucao.md#ponto-de-retomada-de-02122026--etapa-2)

Após os aceites de documentos e convites, rode `python3 -B tests/restauracao_documental.py` para conferir os originais e o histórico. O teste mantém uma fotografia consistente da origem, restaura a cópia em outro container sem rede e compara os hashes do conteúdo, as versões, as permissões e os eventos. Para as atas e evidências da Jornada, confere também o ciclo, a autoria e os vínculos de cada arquivo com as atividades. Na coleta, compara os estados e prazos dos ciclos, setores, convites, participações, acessos do RH e débitos de capacidade. O PostgreSQL calcula os hashes das participações antes de devolver o resultado da conferência. Para verificar um retorno por portabilidade, execute o aceite em um banco com históricos recuperados. A comparação inclui os ciclos de cada pedido, as prévias, os identificadores de origem e os hashes dos arquivos recuperados. A instância de conferência é temporária.

A conferência também compara as sessões dos visitantes de documentos, os menus e publicações por instalação, os pareceres de adoção, a biblioteca, os tutoriais e as filas de entrega. Para as sessões, o PostgreSQL calcula um hash por registro, incluindo o vínculo com o convite e o prazo de acesso. Para cada resumo do programa, compara a prévia e o hash do PDF. Para as edições metodológicas, compara o pacote, o manual, a evidência da revisão e os dados de publicação. Esses grupos podem estar vazios em uma instalação nova. A saída informa somente a quantidade de registros de cada grupo.

Para conferir as condições de acesso aos documentos, o teste compara as organizações, as permissões das contas, os vínculos de carteira, os contratos de capacidade, suas revisões e o histórico de alterações de acesso contratual. Execute os aceites de capacidade e encerramento em um ambiente de testes isolado para incluir contratos com mudança de situação. A conferência usa as datas e os registros salvos, inclusive revogações e prorrogações.

A conferência dos relatórios inclui as apurações, revisões de risco, registros do inventário, encaminhamentos obrigatórios e arquivos de evidência. O teste compara também as credenciais de assinatura, marcas, revisões editoriais e o histórico de publicação e retirada de cada versão. Para preencher esses grupos na instalação fictícia, execute os testes de apuração, inventário, documentos, relatórios e marcas do repositório da API antes da restauração. O PostgreSQL calcula os hashes dos textos de revisão e das evidências. A saída mostra apenas contagens.

### Conferência de uma instalação que recebeu históricos

Se a empresa recuperou um pacote e ainda não gerou documentos nem convites locais, rode `python3 -B tests/restauracao_documental.py --historicos-recuperados`. Inclua pelo menos um original no pacote. Esse modo exige migrações, organizações, prévias, ciclos recuperados e originais recuperados. Os dois modos comparam os mesmos grupos de dados da origem e da cópia.

Para conferir um PostgreSQL fictício iniciado fora do Compose de desenvolvimento, acrescente `--container-origem NOME_OU_ID`. Em um ensaio entre duas instalações, indique o contêiner que recebeu o ZIP para comparar os registros recuperados. A ferramenta lê a base `rumo` como `rumo_dev` nesse contêiner e restaura a cópia em um terceiro PostgreSQL temporário.

Em ambas as instâncias, o teste confere o identificador de origem de cada ciclo e a quantidade de ciclos inseridos por prévia. Também confronta o caminho no ZIP, o nome, o tamanho e o SHA-256 de cada original com o histórico salvo. A conferência falha se faltar ou sobrar um arquivo, mesmo quando a cópia reproduz a inconsistência da origem.

## Produção

Na instância Linux do Lightsail, instale Bash, Docker Engine com Compose v2 ou superior (com `up --wait --wait-timeout`), `flock` e OpenSSL. Use o mesmo daemon Docker para BD e API. Os exemplos consideram Docker convencional, arquivos protegidos em `/etc/rumo` e um terminal administrativo dentro de `bd/`. A ordem da instalação é **BD → API → frontend no Amplify**.

### Primeira instalação

Crie a senha administrativa uma vez. O bloco recusa a sobrescrita de um arquivo existente. Guarde uma cópia protegida fora da instância.

```bash
install -d -m 0700 /etc/rumo
export RUMO_POSTGRES_PASSWORD_FILE=/etc/rumo/postgres-password
(umask 077; set -C; openssl rand -hex 32 > "$RUMO_POSTGRES_PASSWORD_FILE")
./deploy-production.sh --init
```

O script cria a rede Docker interna `rumo-insights-prod` e o volume externo `rumo-bd-prod_postgres-data`. A imagem inicializa `rumo` com o administrador `rumo_admin` apenas em volume vazio. Depois de confirmar a saúde do PostgreSQL, o script executa `rumo-migrate`. O deploy não cria usuários da aplicação. Use o [assistente de cadastro](#primeiro-acesso-e-empresas) após definir o emissor OIDC. A porta 5432 fica dentro da rede Docker.

O nome do volume é o mesmo que o projeto Compose `rumo-bd-prod` usava antes do script. Se a instalação já existe, confira o volume real com o comando abaixo e use a senha original. Para um nome personalizado, exporte `RUMO_POSTGRES_VOLUME` com esse nome antes do deploy. Para uma rede personalizada, defina o mesmo `RUMO_PROD_NETWORK` interno no BD e na API.

```bash
docker volume ls
docker inspect rumo-bd-prod-postgres-1 --format '{{range .Mounts}}{{println .Name .Destination}}{{end}}'
```

O [volume externo](https://docs.docker.com/reference/compose-file/volumes/#external) é montado em `/var/lib/postgresql`, conforme a [imagem oficial do PostgreSQL](https://hub.docker.com/_/postgres). O script valida o cluster no diretório da versão em uso antes da subida. Uma mudança de versão principal exige migração planejada.

### Usuário de serviço da API

Em banco novo, execute uma vez na mesma sessão. O bloco cria o login separado e gera a DSN para o usuário 65532 da imagem da API. Com uma conta já provisionada, preserve a DSN e revise as concessões existentes.

```bash
export RUMO_API_DATABASE_URL_FILE=/etc/rumo/api-database-url
(
  set -euo pipefail
  umask 077
  set -C
  test ! -e "$RUMO_API_DATABASE_URL_FILE"
  db=(docker compose -p rumo-bd-prod -f compose.prod.yml exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_admin -d rumo)
  "${db[@]}" -c 'CREATE ROLE rumo_api LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS'
  senha=$(openssl rand -hex 32)
  printf 'postgresql://rumo_api:%s@postgres:5432/rumo?sslmode=disable\n' "$senha" > "$RUMO_API_DATABASE_URL_FILE"
  chown 65532:65532 "$RUMO_API_DATABASE_URL_FILE"
  chmod 0400 "$RUMO_API_DATABASE_URL_FILE"
  printf '%s\n%s\n' "$senha" "$senha" | "${db[@]}" -c '\password rumo_api'
  "${db[@]}" < permissions-api.sql
)
```

A DSN usa o nome de serviço `postgres` e a rede interna do mesmo host, sem TLS entre esses dois containers. Para outro ambiente com TLS no PostgreSQL, configure o certificado e a política de verificação na DSN. O arquivo [permissions-api.sql](permissions-api.sql) concede operações de dados nos schemas da aplicação. Ele não concede administração nem acesso ao histórico de migrações. Revise as [permissões](https://www.postgresql.org/docs/current/sql-grant.html) ao habilitar novos módulos.

### Atualizações, cópia e reconstrução

Em cada nova sessão exporte novamente os caminhos e eventuais nomes personalizados. Os scripts leem variáveis exportadas. Para uma atualização em uma instância já ativa, faça uma cópia antes de aplicar migrações.

```bash
export RUMO_POSTGRES_PASSWORD_FILE=/etc/rumo/postgres-password
db=(docker compose -p rumo-bd-prod -f compose.prod.yml)
install -d -m 0700 /var/backups/rumo
backup="/var/backups/rumo/rumo-$(date -u +%Y%m%dT%H%M%SZ).dump"
(umask 077; set -C; "${db[@]}" exec -T postgres pg_dump -U rumo_admin -Fc rumo > "$backup")
"${db[@]}" exec -T postgres pg_restore --list < "$backup" > /dev/null
```

Avance somente com a cópia concluída. Guarde-a fora do Lightsail e teste periodicamente a restauração em uma instância separada. A listagem do arquivo verifica o catálogo. Uma restauração de fato também exige os papéis e os segredos originais.

```bash
./deploy-production.sh
docker compose -p rumo-bd-prod -f compose.prod.yml exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_admin -d rumo < permissions-api.sql
```

O segundo comando atualiza os privilégios de `rumo_api` sobre os novos objetos. Em instalações com papel próprio, aplique a política equivalente. Para forçar a troca do container, use `./deploy-production.sh --recreate` no lugar da chamada normal e reserve uma janela de indisponibilidade. O nome `deploy_production.sh` também funciona como atalho.

As chamadas seguintes reutilizam o mesmo volume e verificam os hashes das migrações. Sem `--init`, a ausência do volume ou do cluster interrompe a execução. Se isso ocorrer, confira o host, o nome do volume e o backup antes de prosseguir. Não use `--init` para recuperar dados perdidos. Trocar o conteúdo do arquivo de senha não altera a senha de um cluster existente.

Para conferir a persistência, execute antes e depois da reconstrução e compare os resultados.

```bash
docker compose -p rumo-bd-prod -f compose.prod.yml exec -T postgres psql -X -U rumo_admin -d rumo \
  -c 'SELECT system_identifier FROM pg_control_system()' \
  -c 'SELECT count(*), max(version) FROM rumo_meta.schema_migrations'
```

Prossiga com o [deploy da API](../api/README.md#produção-no-lightsail) e com o [cadastro do primeiro administrador](#primeiro-acesso-e-empresas).

## Apuração e escuta

A apuração usa a abrangência e o instrumento congelados no ciclo. A [migração 0006](migrations/0006_cycle_assessments.sql) acrescenta o resultado agregado, as ações obrigatórias e as revisões técnicas. Os controles de liberação usam a tabela de liberações já existente.

A migração 0007 preserva cada revisão da síntese qualitativa por ciclo, recorte e tema. A revisão registra as fontes consideradas, a autoria e a liberação. As respostas abertas originais permanecem no schema da coleta.

A migração 0008 registra notas técnicas de entrevistas, observações, grupos de discussão e documentos. Os códigos de participantes são pseudônimos de campo usados na contagem distinta do ciclo. O modelo não vincula esses códigos às submissões anônimas do questionário.

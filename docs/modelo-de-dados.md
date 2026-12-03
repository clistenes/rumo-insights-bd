# Modelo de dados do Rumo Insights

Referência da estrutura criada pela [migração inicial](../migrations/0001_initial_schema.sql) e pelo [executor de migrações](../migrate.sh). A versão inicial criou 17 tabelas de aplicação e uma tabela de histórico de migrações. A etapa 2 acrescenta a atribuição de RH por ciclo. Cada descrição indica as chaves estrangeiras, de que lado o vínculo é opcional e por que o banco guarda esse vínculo.

| Schema | Conteúdo |
| --- | --- |
| `rumo` | Organizações, acesso, estrutura organizacional, instrumentos, ciclos e auditoria. |
| `rumo_survey` | Convites e respostas da coleta, em um schema próprio para facilitar a separação de permissões. |
| `rumo_meta` | Histórico das versões do banco já aplicadas. |

Uma chave estrangeira exige que o registro referenciado exista. Quando a chave inclui `organization_id`, ela também confere se os registros envolvidos pertencem à mesma organização. Nos convites e nas submissões, a chave que inclui setor e ciclo garante ainda que o setor esteja incluído naquele ciclo. As permissões de consulta, a validade dos links e as transições de estado dependem das regras da API.

## Organizações, acesso e cadastros

### `rumo.organizations`

Cadastro de cada organização, com nome, tipo (`rumo`, `partner` ou `client`), número de documento opcional e data de arquivamento. A organização é a referência para os registros que pertencem a uma empresa ou entidade.

- Uma organização pode ter várias pessoas, unidades, funções, ciclos, concessões e eventos de auditoria. Os respectivos registros usam `organization_id` para indicar a quem pertencem ou a quem a operação diz respeito.
- O setor também guarda `organization_id`. Seu vínculo com a organização é verificado diretamente e, se houver uma unidade, pela chave composta em [setores](#rumosectors).
- A mesma tabela é referenciada em dois papéis por `portfolio_assignments`. Um registro indica a organização parceira e o outro, a cliente.

### `rumo.portfolio_assignments`

Associação entre parceira e cliente, com data de concessão, eventual revogação e indicação de marca própria (`white_label`).

- `partner_id` e `client_id` referenciam obrigatoriamente `organizations.id`. Guardar o par em uma tabela própria permite a uma parceira atender várias clientes e preserva o histórico quando uma atribuição é revogada. A regra de unicidade limita cada par a um vínculo sem revogação.
- O banco exige dois registros distintos. A verificação dos tipos `partner` e `client` para os respectivos papéis cabe à aplicação. O acesso de uma pessoa à cliente é registrado em `access_grants`.

### `rumo.people`

Cadastro de pessoas e contatos, com nome, e-mail opcional e arquivamento. O e-mail, quando preenchido, é único dentro da organização, ignorando maiúsculas e espaços nas pontas.

- `organization_id` referencia obrigatoriamente `organizations.id`. Isso permite organizar contatos e deduplicar e-mails no contexto da própria organização.
- Uma pessoa pode ter zero ou uma conta em `accounts`. Assim, a empresa pode cadastrar um contato mesmo quando ele não precisa entrar no sistema.

### `rumo.accounts`

Conta de acesso da pessoa. Guarda a identidade como um par de identificadores do provedor, `identity_issuer` e `identity_subject`, com possibilidade de desativação.

- `person_id` referencia `people.id` e é obrigatório e único. Isso associa a identidade usada no login a um cadastro de pessoa e impede duas contas para o mesmo cadastro.
- Uma conta pode receber várias concessões em `access_grants` e pode aparecer como autora de concessões, liberações e eventos. Manter esses vínculos na conta identifica a credencial usada em cada ação.

### `rumo.access_grants`

Concessão de um papel a uma conta dentro de uma organização. Guarda o código do papel, a justificativa quando informada e as datas de concessão, expiração e revogação.

- `account_id` referencia obrigatoriamente `accounts.id` e identifica quem recebe o acesso. `organization_id` referencia obrigatoriamente `organizations.id` e define onde o papel vale. Essa estrutura permite que uma conta da Rumo ou de uma parceira receba acesso à empresa atendida, além da organização do seu próprio cadastro.
- `granted_by` referencia opcionalmente `accounts.id`. Quando preenchido, identifica a conta que concedeu o acesso. A aplicação interpreta o papel e verifica vigência e permissão para cada operação.

### `rumo.units`

Cadastro das unidades de uma organização, com nome e arquivamento.

- `organization_id` referencia obrigatoriamente `organizations.id`. Uma organização pode ter várias unidades. A chave única `(organization_id, id)` permite que um setor referencie a unidade dentro da organização correta.
- Uma unidade pode ter vários setores. O vínculo é guardado em `sectors.unit_id`.

### `rumo.sectors`

Cadastro dos setores de uma organização. Um setor pode estar diretamente na organização ou vinculado a uma unidade.

- `organization_id` referencia obrigatoriamente `organizations.id`. A chave opcional `(organization_id, unit_id)` referencia `units(organization_id, id)` e impede a associação a uma unidade de outra organização.
- Um setor pode participar de vários ciclos por meio de `cycle_sectors`. O vínculo separado preserva o cadastro do setor enquanto cada ciclo define seus próprios recortes.

### `rumo.job_functions`

Cadastro das funções de trabalho de cada organização, com nome e arquivamento.

- `organization_id` referencia obrigatoriamente `organizations.id`. A função fica disponível como catálogo da organização. Nesta versão, esse cadastro tem apenas o vínculo com a organização.

## Instrumentos, ciclos e liberações

### `rumo.instruments`

Catálogo de instrumentos de avaliação. Cada instrumento tem um código estável e único, além do nome.

- Um instrumento pode ter várias linhas em `instrument_versions`. Separar catálogo e versões permite publicar novas definições mantendo o mesmo identificador do instrumento.

### `rumo.instrument_versions`

Definição versionada de um instrumento. Guarda a identificação da versão, a definição como objeto JSON e a data de publicação, quando houver.

- `instrument_id` referencia obrigatoriamente `instruments.id`. O par de instrumento e versão é único para identificar a edição exata.
- Vários ciclos podem apontar para a mesma versão. O vínculo permite recuperar a definição utilizada em cada coleta. A chave estrangeira verifica a existência da versão. A homologação e a preservação da definição já utilizada são regras de operação da aplicação.

### `rumo.cycles`

Unidade de acompanhamento da avaliação. Guarda organização, versão do instrumento, finalidade, modo oficial ou teste, estado, tamanho da matriz, população elegível, configurações, retrato da abrangência e datas planejadas e efetivas.

- `organization_id` referencia obrigatoriamente `organizations.id`. `instrument_version_id` referencia obrigatoriamente `instrument_versions.id`. Com esses vínculos é possível identificar quem realizou a avaliação e qual versão orienta a coleta.
- Um ciclo pode ter vários setores participantes, eventos, liberações, convites e submissões. Esses registros usam `(organization_id, cycle_id)` para manter todo o histórico e a coleta na organização correta.

Na demonstração da etapa 2, `test_for_cycle_id` relaciona o teste ao ciclo oficial da mesma empresa. A abertura do oficial encerra o teste ativo na mesma transação. A abrangência, os nomes dos setores, seus elegíveis, o instrumento, a mensagem final e as perguntas adicionais ficam em `scope_snapshot` na abertura. O prazo vencido é calculado na consulta. O estado operacional e os eventos distinguem vencimento, suspensão e encerramento. [Migração de testes](../migrations/0002_cycle_tests.sql) · [Índice de agendamentos](../migrations/0003_scheduled_cycles.sql)

### `rumo.cycle_monitors`

Uma conta de RH com papel vigente na cliente pode receber consulta à adesão de um ciclo oficial. A API verifica empresa, papel, atribuição, revogação e estado da conta em cada consulta. Uma nova concessão após revogação cria outro registro com autoria e data. [Migração de acompanhamento](../migrations/0004_cycle_monitors.sql)

### `rumo.cycle_sectors`

Tabela que associa ciclos e setores. Guarda também o número de pessoas elegíveis daquele setor para o ciclo, quando informado.

- `(organization_id, cycle_id)` referencia `cycles(organization_id, id)`, e `(organization_id, sector_id)` referencia `sectors(organization_id, id)`. As duas chaves são obrigatórias. O mesmo setor pode integrar vários ciclos e cada ciclo pode incluir vários setores da sua própria organização.
- A chave primária `(organization_id, cycle_id, sector_id)` impede duplicar o setor no ciclo. Convites e submissões a usam para validar o recorte setorial.

### `rumo.cycle_events`

Histórico de eventos operacionais de um ciclo. Guarda tipo de evento, momento e eventual conta autora.

- `(organization_id, cycle_id)` referencia obrigatoriamente `cycles(organization_id, id)`. O vínculo reúne o histórico sem precisar guardar todos os eventos na linha de estado atual do ciclo.
- `actor_id` referencia opcionalmente `accounts.id`. Isso permite atribuir um evento a uma conta quando houver uma ação humana e registrar também eventos automáticos.

Na etapa 2, os eventos de prorrogação guardam o prazo anterior e o novo, e a abertura agendada registra a data prevista. A administradora consulta o histórico do ciclo na interface. [Detalhes dos eventos](../migrations/0005_cycle_event_details.sql)

### `rumo.cycle_releases`

Histórico das liberações de resultados do questionário e da matriz de risco. Registra tipo, conta responsável, data de liberação e eventual revogação.

- `(organization_id, cycle_id)` referencia obrigatoriamente `cycles(organization_id, id)`. O vínculo permite controlar a disponibilidade de cada produto no ciclo correspondente. O índice único permite uma liberação sem revogação por tipo e por ciclo.
- `released_by` referencia obrigatoriamente `accounts.id`. A conta identifica quem autorizou a liberação.

## Coleta

### `rumo_survey.invites`

Cadastro de links de coleta, com o hash do token, prazo de validade e eventual revogação.

- `(organization_id, cycle_id)` referencia obrigatoriamente `rumo.cycles(organization_id, id)`. Ao validar um link, a aplicação identifica a coleta e a organização a que ele pertence.
- Quando o convite é setorial, `(organization_id, cycle_id, sector_id)` referencia `rumo.cycle_sectors(organization_id, cycle_id, sector_id)`. Isso impede apontar para um setor fora da abrangência cadastrada. Um convite geral pode ter `sector_id` vazio.
- O modelo não guarda uma chave estrangeira do convite para pessoa ou conta. A tabela representa o acesso à coleta no ciclo ou setor.

### `rumo_survey.submissions`

Cada linha representa um questionário concluído. Guarda respostas fechadas, respostas opcionais, elegibilidade para pontuação e data de envio. As posições das opções fechadas permitem verificar a regra de exclusão da pontuação.

- `(organization_id, cycle_id)` referencia obrigatoriamente `rumo.cycles(organization_id, id)`. Essa chave permite identificar a coleta e, pelo ciclo, recuperar a versão do instrumento.
- Se o setor for informado, `(organization_id, cycle_id, sector_id)` referencia `rumo.cycle_sectors(organization_id, cycle_id, sector_id)`. Isso evita atribuir a resposta a um setor fora da coleta e dá suporte à análise por recorte autorizado.
- A submissão tem uma chave própria de envio, única por organização e ciclo. Uma retentativa com a mesma chave não pode criar outra linha. Não há vínculo direto com convite, pessoa ou conta. O campo `scoring_eligible` permite excluir o questionário da pontuação mantendo o registro disponível para o fluxo autorizado de encaminhamento.

## Auditoria e migrações

### `rumo.audit_events`

Trilha de ações administrativas. Guarda o tipo da ação, o recurso afetado, detalhes e momento.

- `organization_id` referencia obrigatoriamente `organizations.id`. Isso permite consultar a trilha no contexto da organização em que a ação ocorreu.
- `actor_id` referencia opcionalmente `accounts.id`. Identifica quem executou a ação quando houver uma conta associada.
- `resource_type` e `resource_id` identificam o alvo de forma lógica. Como o recurso pode pertencer a módulos diferentes, a tabela não tem uma chave estrangeira para o alvo. A aplicação registra o contexto e decide quais detalhes podem ser preservados sem copiar respostas da coleta.

### `rumo_meta.schema_migrations`

Histórico técnico das migrações aplicadas. Guarda número da versão, nome do arquivo, hash SHA-256 e data de aplicação. O executor consulta essa tabela para aplicar apenas as versões pendentes e detectar alterações ou ausência de arquivos já aplicados.

- A tabela é independente das tabelas de aplicação. Ela acompanha a versão da estrutura do banco como um todo, inclusive quando uma migração cria ou altera vários módulos.

## Apuração de ciclos encerrados

- `rumo.cycle_assessments` guarda a versão do método e a projeção agregada permitida pelas regras de recorte e origem. A chave do ciclo identifica a mesma avaliação para resultados, matriz e inventário.
- `rumo.report_actions` mantém uma ação por ciclo, tipo e setor autorizado. A abrangência Empresa toda usa setor nulo e participa da mesma regra de unicidade. O prazo parte do encerramento. A referência à avaliação garante que uma falha no fechamento reverta também as ações. Responsável, medida e arquivo de evidência acompanham a conclusão. No desenvolvimento, o arquivo fica no PostgreSQL e o download passa pela autorização da API.
- `rumo.risk_reviews` preserva as revisões sucessivas de cada perigo e abrangência, com autoria, data, justificativa, fonte e referência de evidência. Uma nova revisão invalida a liberação vigente da matriz. A cliente consulta a avaliação vigente após nova liberação técnica. [Migração](../migrations/0006_cycle_assessments.sql)

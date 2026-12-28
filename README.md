# Rumo Insights | Banco de dados

PostgreSQL 19.0 em Docker, com volume persistente e migrações SQL numeradas. O Compose cria o banco `rumo` ao inicializar um volume novo. A migração cria a estrutura de dados nesse banco.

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

Para conferir as condições de acesso aos documentos, o teste compara as organizações, as permissões das contas, os vínculos de carteira, os contratos de capacidade, suas revisões e o histórico de alterações de acesso contratual. Execute os aceites de capacidade e encerramento no ambiente fictício para incluir contratos com mudança de situação. A conferência usa as datas e os registros salvos, inclusive revogações e prorrogações.

A conferência dos relatórios inclui as apurações, revisões de risco, registros do inventário, encaminhamentos obrigatórios e arquivos de evidência. O teste compara também as credenciais de assinatura, marcas, revisões editoriais e o histórico de publicação e retirada de cada versão. Para preencher esses grupos na instalação fictícia, execute os testes de apuração, inventário, documentos, relatórios e marcas do repositório da API antes da restauração. O PostgreSQL calcula os hashes dos textos de revisão e das evidências. A saída mostra apenas contagens.

### Conferência de uma instalação que recebeu históricos

Se a empresa recuperou um pacote e ainda não gerou documentos nem convites locais, rode `python3 -B tests/restauracao_documental.py --historicos-recuperados`. Inclua pelo menos um original no pacote. Esse modo exige migrações, organizações, prévias, ciclos recuperados e originais recuperados. Os dois modos comparam os mesmos grupos de dados da origem e da cópia.

Para conferir um PostgreSQL fictício iniciado fora do Compose de desenvolvimento, acrescente `--container-origem NOME_OU_ID`. Em um ensaio entre duas instalações, indique o contêiner que recebeu o ZIP para comparar os registros recuperados. A ferramenta lê a base `rumo` como `rumo_dev` nesse contêiner e restaura a cópia em um terceiro PostgreSQL temporário.

Em ambas as instâncias, o teste confere o identificador de origem de cada ciclo e a quantidade de ciclos inseridos por prévia. Também confronta o caminho no ZIP, o nome, o tamanho e o SHA-256 de cada original com o histórico salvo. A conferência falha se faltar ou sobrar um arquivo, mesmo quando a cópia reproduz a inconsistência da origem.

## Produção

De acordo com a preparação do ambiente, usar o banco já iniciado com `compose.prod.yml` e com `RUMO_POSTGRES_PASSWORD_FILE` apontando para o arquivo protegido da senha administrativa. Fazer backup e validar a restauração conforme a rotina de operação. A partir da raiz de `bd/`, aplicar a migração antes de liberar a versão dependente da API.

```sh
docker compose -f compose.prod.yml exec -T postgres sh /usr/local/bin/rumo-migrate
```

A migração roda com o usuário administrativo do banco dentro do container. A API usa outro usuário, com os privilégios exigidos pelo módulo que está em operação.

## Dados fictícios da etapa 1

Na raiz de `bd/`, com a migração inicial aplicada, carregue os cadastros da demonstração:

```sh
docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_dev -d rumo < seeds/stage1_demo.sql
```

O arquivo cria duas clientes, uma consultoria e as contas fictícias usadas no ambiente local. Uma nova execução preserva as revogações já registradas. Para reativar uma atribuição voluntariamente, crie um novo vínculo pela demonstração.

## Dados fictícios da etapa 2

Com as migrações aplicadas e a carga da etapa 1 presente, carregue o instrumento do pacote V8.1.12, os setores da Alfa e da Beta e a conta de acompanhamento da Alfa.

```sh
docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_dev -d rumo < seeds/stage2_demo.sql
```

A carga pode ser repetida. A administradora da cliente concede a essa conta acesso a cada ciclo oficial pela interface. A definição de demonstração contém os 40 itens fechados, as sete escalas com as opções em ordem de apresentação, as duas perguntas abertas e os textos de participação extraídos de `P.inst` e `TXT_PADRAO` da V8.1.12. A coleta copia estes dados para o ciclo na abertura.

## Apuração da etapa 3

Aplique as migrações e as cargas das etapas 1 e 2. Em seguida carregue o perfil fictício de revisão técnica com atribuição à empresa Alfa.

```sh
docker compose exec -T postgres sh /usr/local/bin/rumo-migrate
docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_dev -d rumo < seeds/stage3_demo.sql
```

A apuração usa a abrangência e o instrumento congelados no ciclo. A [migração 0006](migrations/0006_cycle_assessments.sql) acrescenta o resultado agregado, as ações obrigatórias e as revisões técnicas. Os controles de liberação usam a tabela de liberações já existente.

A migração 0007 preserva cada revisão da síntese qualitativa por ciclo, recorte e tema. A revisão registra as fontes consideradas, a autoria e a liberação. As respostas abertas originais permanecem no schema da coleta.

A migração 0008 registra notas técnicas de entrevistas, observações, grupos de discussão e documentos. Os códigos de participantes são pseudônimos de campo usados na contagem distinta do ciclo. O modelo não vincula esses códigos às submissões anônimas do questionário.

### Dados fictícios da etapa 4

Após aplicar as migrações, use `docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_dev -d rumo < seeds/stage4_demo.sql` em desenvolvimento. Carlos e Joana recebem acesso à Jornada da Alfa. A administração escolhe o modo de edição e pode designar responsáveis por atividade. A carga repetida preserva revogações.

## Documentos e gestão contínua

Após aplicar as migrações e as quatro primeiras cargas, carregue os perfis usados nos aceites de relatórios, eficácia, curadoria e governança metodológica. Na raiz de `bd/`, execute em ordem.

```sh
docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_dev -d rumo < seeds/stage5_demo.sql
docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U rumo_dev -d rumo < seeds/stage6_demo.sql
```

A primeira carga registra a credencial fictícia da responsável por assinatura. A segunda cria as atribuições de eficácia e revisão e os perfis próprios de curadoria e administração metodológica. Os arquivos podem ser reaplicados depois de atualizar o checkout. [Aceites no plano](../api/docs/plano-execucao.md#gestão-contínua-em-desenvolvimento)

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

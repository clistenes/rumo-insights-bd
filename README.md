# Rumo Insights | Banco de dados

PostgreSQL 19.0 em Docker, com volume persistente e migrações SQL numeradas. O Compose cria o banco `rumo` ao inicializar um volume novo. A migração cria a estrutura de dados nesse banco.

## Criar o banco de desenvolvimento

Na raiz deste repositório, com Docker e Compose ativos, criar a rede uma vez no computador e executar os demais comandos.

```sh
docker network create rumo-insights-dev
docker compose up -d --wait postgres
docker compose exec -T postgres sh /usr/local/bin/rumo-migrate
```

Se a rede já existir, partir do `docker compose up`. A API acessa `postgres:5432` pela rede Docker. Para consultar o banco ou checar o histórico:

```sh
docker compose exec postgres psql -U rumo_dev -d rumo
docker compose exec -T postgres psql -U rumo_dev -d rumo -c "SELECT version, filename, applied_at FROM rumo_meta.schema_migrations ORDER BY version;"
```

A senha local é configurável por `RUMO_DB_PASSWORD` e deve coincidir com a da API. O PostgreSQL lê a senha de inicialização ao criar o volume pela primeira vez. `docker compose stop postgres` para o serviço e conserva o volume.

## Evoluir o schema

A primeira migração cria organizações e carteiras, cadastros de pessoas e contas, concessões de acesso, unidades, setores e funções, versões do instrumento, ciclos e suas liberações, convites, submissões e auditoria. As submissões ficam em um schema separado, sem vínculo direto a pessoa, conta ou convite. O schema inicial nasce sem dados de exemplo. Acrescentar apuração, Jornada, planos e documentos em migrações dos respectivos módulos, conforme os contratos da API.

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

# Ensaio T15 de restauração do banco

Na raiz de `bd`, execute o comando abaixo com Python 3 e acesso ao Docker local em `/var/run/docker.sock`. A imagem `postgres:19.0-trixie` precisa estar disponível localmente. O ensaio não baixa imagens.

```sh
python3 tests/restauracao_isolada.py
```

O script cria duas instâncias sucessivas de PostgreSQL com rede desativada, dados em `tmpfs` e remoção automática ao parar. Monta somente `migrations/` e `migrate.sh` para leitura e envia a política de `permissions-api.sql` pelo terminal. Usa o identificador de cada contêiner recém-criado em todos os comandos. Não lê `.env`, bancos existentes, arquivos de backup externos ou volumes do Compose. A autenticação local de teste fica restrita às instâncias descartáveis. O arquivo de backup permanece em memória durante a execução.

## Cenário e verificações

1. A origem recebe as migrações até 0067 e dados fictícios inseridos como `rumo_api`. Há uma empresa, duas contas, um ciclo, dois originais binários com permissões de download diferentes e registros de auditoria. O ensaio revoga uma concessão, desativa a conta correspondente e confirma que o gatilho do banco encerrou a sessão.
2. O script gera um backup lógico com `pg_dump -Fc` e encerra a origem para simular sua perda. Em outra instância, confirma a ausência do esquema `rumo` e restaura com `pg_restore --single-transaction --exit-on-error`. Cada instância cria o próprio papel `rumo_api` sem login. O backup omite proprietários e privilégios, por isso o teste reaplica a política SQL do projeto.
3. O script compara os registros restaurados com os da origem, incluindo o histórico de migrações e eventos, horários, versões, concessões, sessões e seleções de documentos. Verifica que a API consegue ler os registros e que o PostgreSQL recusa alterações da auditoria e exclusões de originais pelo papel da API.
4. O script aplica as migrações seguintes, confere nomes e SHA-256 de cada arquivo com o manifesto no banco e roda `migrate.sh` novamente. O histórico, inclusive os horários de aplicação, e os dados selecionados devem ficar iguais. Também compara os bytes restaurados e seus hashes com valores calculados em Python e insere um evento após a recuperação para conferir a continuidade da sequência.

A saída de sucesso contém `T15 BD OK`, o número de migrações verificadas e código de saída zero. Em caso de erro, consulte a primeira mensagem do PostgreSQL ou a verificação indicada pelo Python. A limpeza é executada em `finally`.

## Execução local em 29 de dezembro de 2026

O comando terminou com código zero. O backup continha 67 migrações e ocupou 376.736 bytes em memória. O destino recebeu as migrações 0068 a 0073. A segunda execução de `migrate.sh` manteve os 73 registros originais do manifesto atualizado e os dados verificados. As duas instâncias foram descartadas.

## Limites

Este ensaio cobre a recuperação lógica de dados fictícios no PostgreSQL. Os originais são amostras binárias usadas para comparar bytes. A abertura de PDF e Word, a autorização de acesso pela aplicação e o login OIDC exigem testes próprios. Também ficam fora do ensaio os backups de produção, a recuperação de alterações posteriores ao backup, a restauração de segredos, a infraestrutura externa, os anexos maliciosos e a indisponibilidade de IA ou de outros serviços.

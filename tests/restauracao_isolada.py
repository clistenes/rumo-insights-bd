"""T15. Restauração lógica entre duas instâncias descartáveis, sem Compose ou dados externos."""
from contextlib import contextmanager
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
DOCKER = ["docker", "--host", "unix:///var/run/docker.sock"]
IMAGE = "postgres:19.0-trixie"
CONNECTION = ["-U", "rumo_admin", "-d", "rumo"]
BASE = 67
TABLES = ("accounts", "access_grants", "individual_sessions", "cycle_events", "audit_events",
          "cycle_documents", "document_originals", "document_selections", "document_selection_items")
FIXTURE = """
DO $test$
DECLARE
    org uuid; author uuid; revoked uuid; instrument uuid; cycle uuid; doc uuid;
BEGIN
    INSERT INTO rumo.organizations(kind,name) VALUES ('client','Empresa fictícia T15') RETURNING id INTO org;
    FOR i IN 1..2 LOOP
        WITH person AS (
            INSERT INTO rumo.people(organization_id,name) VALUES (org,'Pessoa fictícia ' || i) RETURNING id
        )
        INSERT INTO rumo.accounts(person_id,identity_issuer,identity_subject)
            SELECT id,'https://t15.example.test','conta-' || i FROM person RETURNING id INTO revoked;
        IF i=1 THEN author := revoked; END IF;
        INSERT INTO rumo.access_grants(organization_id,account_id,role_code)
            VALUES (org,revoked,CASE WHEN i=1 THEN 'client_admin' ELSE 'plan_member' END);
    END LOOP;
    WITH method AS (
        INSERT INTO rumo.instruments(code,name) VALUES ('t15','Teste') RETURNING id
    )
    INSERT INTO rumo.instrument_versions(instrument_id,version,definition)
        SELECT id,'1','{}' FROM method RETURNING id INTO instrument;
    INSERT INTO rumo.cycles(organization_id,instrument_version_id,name,matrix_size)
        VALUES (org,instrument,'Ciclo fictício',4) RETURNING id INTO cycle;
    INSERT INTO rumo.document_selections(cycle_id,organization_id,revision,author_id)
        VALUES (cycle,org,1,author);
    FOR v IN 1..2 LOOP
        doc := gen_random_uuid();
        INSERT INTO rumo.cycle_documents(organization_id,cycle_id,id,kind,version,title,projection,author_id)
            VALUES (org,cycle,doc,'executive_report',v,'Relatório fictício',jsonb_build_object('v',v),author);
        INSERT INTO rumo.document_originals(cycle_id,document_id,format,name,media_type,content)
            VALUES (cycle,doc,'bin','t15.bin','application/octet-stream',decode('00ff0a0d0' || v,'hex'));
        INSERT INTO rumo.document_selection_items(cycle_id,revision,document_id,allow_download)
            VALUES (cycle,1,doc,v=2);
        INSERT INTO rumo.cycle_events(organization_id,cycle_id,event_type,actor_id)
            VALUES (org,cycle,'t15.version.' || v,author);
        INSERT INTO rumo.audit_events(organization_id,actor_id,action,resource_type,resource_id)
            VALUES (org,author,'t15.version','document',doc);
    END LOOP;
    INSERT INTO rumo.individual_sessions(token_hash,account_id,issuer,subject,mfa)
        SELECT sha256('sessao-ficticia'::bytea),id,identity_issuer,identity_subject,true
        FROM rumo.accounts WHERE id=revoked;
    UPDATE rumo.access_grants SET revoked_at=clock_timestamp() WHERE account_id=revoked;
    UPDATE rumo.accounts SET disabled_at=clock_timestamp() WHERE id=revoked;
    INSERT INTO rumo.audit_events(organization_id,actor_id,action,resource_type,resource_id)
        VALUES (org,author,'t15.revoked','account',revoked);
END
$test$;
"""


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def execute(db, *args, data=b""):
    return subprocess.check_output([*DOCKER, "exec", "-i", db, *args], input=data)


def sql(db, statement):
    return execute(db, "psql", "-XqAt", "-v", "ON_ERROR_STOP=1", *CONNECTION,
                   data=statement.encode()).decode().strip()


@contextmanager
def postgres():
    db = subprocess.check_output([
        *DOCKER, "run", "--rm", "-d", "--pull=never", "--network=none",
        "--tmpfs", "/var/lib/postgresql", "--tmpfs", "/migrations",
        "-v", f"{ROOT / 'migrations'}:/source:ro", "-v", f"{ROOT / 'migrate.sh'}:/migrate.sh:ro",
        "-e", "POSTGRES_DB=rumo", "-e", "POSTGRES_USER=rumo_admin",
        "-e", "POSTGRES_HOST_AUTH_METHOD=trust", IMAGE, "-c", "listen_addresses=127.0.0.1"
    ], text=True).strip()
    try:
        for _ in range(120):
            if not subprocess.call([*DOCKER, "exec", db, "pg_isready", "-q", "-h", "127.0.0.1", *CONNECTION]):
                break
            time.sleep(.25)
        else:
            raise RuntimeError("PostgreSQL descartável não inicializou")
        sql(db, "CREATE ROLE rumo_api NOLOGIN NOSUPERUSER;")
        yield db
    finally:
        subprocess.run([*DOCKER, "stop", "-t", "3", db], check=True, stdout=subprocess.DEVNULL)


def history(db):
    return json.loads(sql(db, "SELECT json_agg(m ORDER BY version) FROM rumo_meta.schema_migrations m;"))


def snapshot(db):
    fields = ", ".join(f"'{name}', (SELECT jsonb_agg(t ORDER BY to_jsonb(t)) FROM rumo.{name} t)"
                       for name in TABLES)
    return json.loads(sql(db, f"SET ROLE rumo_api; SELECT jsonb_build_object({fields});"))


def check_permissions(db):
    sql(db, """
        SET ROLE rumo_api;
        DO $test$
        BEGIN
            BEGIN
                UPDATE rumo.audit_events SET action='alterado' WHERE false;
                RAISE EXCEPTION 'API pôde alterar a auditoria';
            EXCEPTION WHEN insufficient_privilege THEN NULL; END;
            BEGIN
                DELETE FROM rumo.document_originals WHERE false;
                RAISE EXCEPTION 'API pôde excluir um original';
            EXCEPTION WHEN insufficient_privilege THEN NULL; END;
        END
        $test$;
    """)


def run():
    files = sorted((ROOT / "migrations").glob("[0-9][0-9][0-9][0-9]_*.sql"))
    expected = [(int(f.name[:4]), f.name, sha256(f.read_bytes()).hexdigest()) for f in files]
    require(expected[-1][0] > BASE, "Falta migração posterior ao ponto de recuperação")
    permissions = (ROOT / "permissions-api.sql").read_text()
    with postgres() as source:
        base = ["/source/" + name for version, name, _ in expected if version <= BASE]
        execute(source, "cp", *base, "/migrations/")
        execute(source, "sh", "/migrate.sh")
        sql(source, permissions + "\nSET ROLE rumo_api;\n" + FIXTURE)
        check_permissions(source)
        original = snapshot(source)
        require(len(original["audit_events"]) == 3 and len(original["cycle_events"]) == 2,
                "Histórico de origem incompleto")
        require(not original["individual_sessions"] and
                sum(bool(g["revoked_at"]) for g in original["access_grants"]) == 1 and
                sum(bool(a["disabled_at"]) for a in original["accounts"]) == 1,
                "Revogação ou encerramento de sessão falhou")
        before = history(source)
        archive = execute(source, "pg_dump", "-Fc", "--no-owner", "--no-acl", *CONNECTION)
    print(f"Origem descartada. Backup de {len(before)} migrações, {len(archive)} bytes em memória.")

    with postgres() as target:
        require(sql(target, "SELECT to_regnamespace('rumo') IS NULL;") == "t", "Destino não está vazio")
        execute(target, "pg_restore", "--single-transaction", "--exit-on-error", "--no-owner", "--no-acl",
                *CONNECTION, data=archive)
        require(history(target) == before, "Histórico de migrações divergente após restauração")
        sql(target, permissions)
        require(snapshot(target) == original, "O conteúdo restaurado diverge da origem")
        check_permissions(target)
        execute(target, "sh", "-ec", "cp /source/*.sql /migrations/; sh /migrate.sh")
        sql(target, permissions)
        after = history(target)
        require(after[:len(before)] == before and
                [(m["version"], m["filename"], m["sha256"]) for m in after] == expected,
                "Manifesto de migrações divergente")
        execute(target, "sh", "/migrate.sh")
        require(history(target) == after and snapshot(target) == original, "Reaplicação alterou o histórico")
        check_permissions(target)
        rows = sql(target, """
            SET ROLE rumo_api;
            SELECT d.version, encode(o.content,'hex'), o.sha256, i.allow_download
            FROM rumo.cycle_documents d JOIN rumo.document_originals o
                ON (d.cycle_id,d.id)=(o.cycle_id,o.document_id)
            JOIN rumo.document_selection_items i ON (o.cycle_id,o.document_id)=(i.cycle_id,i.document_id)
            ORDER BY d.version;
        """)
        for v, line in enumerate(rows.splitlines(), 1):
            content = bytes.fromhex(f"00ff0a0d0{v}")
            require(line == f"{v}|{content.hex()}|{sha256(content).hexdigest()}|{'t' if v == 2 else 'f'}",
                    "Versão, conteúdo, hash ou permissão de download divergente")
        require(len(rows.splitlines()) == 2, "Faltam documentos")
        new_id = sql(target, """
            SET ROLE rumo_api;
            INSERT INTO rumo.audit_events(organization_id,actor_id,action,resource_type)
            SELECT organization_id,actor_id,'t15.restored','test' FROM rumo.audit_events LIMIT 1 RETURNING id;
        """)
        require(int(new_id) == max(e["id"] for e in original["audit_events"]) + 1,
                "Sequência da auditoria divergente")
    print(f"T15 BD OK. {len(after)} migrações conferidas e reaplicadas. Histórico, documentos, "
          "permissões, revogação e sequência validados. Destino descartado.")


if __name__ == "__main__":
    run()

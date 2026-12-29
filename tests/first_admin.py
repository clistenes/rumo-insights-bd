"""Testa o assistente de cadastro em PostgreSQL descartável, sem volumes ou rede."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = Path(__file__).resolve().parents[1]
ISSUER = "https://id.example.test/tenant"


def docker(*args, **kw):
    return subprocess.check_output(["docker", *args], text=True, **kw).strip()


def run(target, user):
    db = docker("run", "--rm", "-d", "--network", "none", "--tmpfs", "/var/lib/postgresql",
                "-e", "POSTGRES_USER="+user, "-e", "POSTGRES_DB=rumo",
                "-e", "POSTGRES_HOST_AUTH_METHOD=trust", "-v", str(ROOT / "migrations")+":/migrations:ro",
                "-v", str(ROOT / "migrate.sh")+":/migrate.sh:ro", "postgres:19.0-trixie")
    try:
        for _ in range(120):
            if subprocess.call(["docker", "exec", db, "pg_isready", "-q", "-h", "127.0.0.1", "-U", user, "-d", "rumo"]) == 0:
                break
            time.sleep(.25)
        docker("exec", db, "sh", "/migrate.sh")

        def query(sql):
            return docker("exec", "-i", db, "psql", "-XqAt", "-U", user, "-d", "rumo",
                          "-v", "ON_ERROR_STOP=1", input=sql)

        with tempfile.TemporaryDirectory() as directory:
            # Route only compose exec to our private container, never a running installation.
            wrapper = Path(directory) / "docker"
            wrapper.write_text("""#!/bin/bash
set -eu
[[ $1 == compose ]]
while [[ $1 != exec ]]; do shift; done
[[ "$2 $3 $4" == '-T postgres psql' ]]
shift 3
exec "$DOCKER_BIN" exec -i "$TEST_DB" "$@"
""")
            wrapper.chmod(0o700)
            env = dict(os.environ, DOCKER_BIN=shutil.which("docker"), TEST_DB=db, PATH=directory+":"+os.environ["PATH"],
                       RUMO_POSTGRES_PASSWORD_FILE="/unused", RUMO_OIDC_ISSUER=ISSUER)

            def create(mode, *answers, confirm="CRIAR", ok=True, issuer=ISSUER):
                result = subprocess.run([ROOT/"create-first-admin.sh", "--"+target, "--"+mode],
                                        env={**env, "RUMO_OIDC_ISSUER": issuer}, text=True, capture_output=True,
                                        input="\n".join([*answers, confirm, ""]))
                if ok is not None:
                    assert (result.returncode == 0) == ok, result
                return result.returncode == 0

            company = ("Empresa D'Água", "Rosalina", "rosalina@example.test", "rosalina")
            create("company", *company, ok=False)
            create("first-admin", "Ana", "ana@example.test", "ana", confirm="N", ok=False)
            create("first-admin", "Ana", "inválido", "ana", ok=False)
            create("first-admin", "Ana", "ana@example.test", "ana", issuer="http://invalid", ok=False)
            assert query("SELECT count(*) FROM rumo.organizations") == "0"
            with ThreadPoolExecutor(max_workers=2) as pool:
                assert sum(pool.map(lambda i: create("first-admin", "Ana", f"ana{i}@example.test", f"ana{i}", ok=None), (1, 2))) == 1
            create("first-admin", "Bia", "bia@example.test", "bia", ok=False)
            create("company", *company)
            org = query("SELECT id FROM rumo.organizations WHERE kind='client'")
            create("company", "Outra", *company[1:], ok=False)
            create("company", "Outra", "Bia", "ROSALINA@example.test", "bia", ok=False)
            create("company", company[0], "Bia", "bia@example.test", "bia", ok=False)
            create("company-user", org, "Bia", "bia@example.test", "bia", issuer="https://outro.example.test", ok=False)
            create("company-user", query("SELECT id FROM rumo.organizations WHERE kind='rumo'"),
                   "Bia", "bia@example.test", "bia", ok=False)
            create("company-user", org, "Bia D'Ávila", "bia@example.test", "bia")
            assert query("SELECT count(*) FROM rumo.organizations") == "2"
            assert query("SELECT count(*) FROM rumo.audit_events") == "8"
            assert query("""SELECT string_agg(o.kind||'/'||g.role_code,',' ORDER BY o.kind)
                FROM rumo.people p JOIN rumo.accounts a ON a.person_id=p.id
                JOIN rumo.access_grants g ON g.account_id=a.id AND g.organization_id=p.organization_id
                JOIN rumo.organizations o ON g.organization_id=o.id
                WHERE o.archived_at IS NULL AND p.archived_at IS NULL AND a.disabled_at IS NULL
                  AND g.revoked_at IS NULL AND rumo.organization_in_issuer(o.id,a.identity_issuer)""") == (
                    "client/client_admin,client/client_admin,rumo/rumo_admin")
            if target == "dev":
                query("SET rumo.isolated_test='on';\n"+(ROOT/"tests/fixtures/stage1_demo.sql").read_text())
                query("BEGIN;\n"+(ROOT/"migrations/0067_retire_demo_accounts.sql").read_text()+"\nCOMMIT;")
                assert query("SELECT count(*) FROM rumo.accounts WHERE identity_issuer='rumo-local-demo'") == "0"
                assert query("SELECT count(*) FROM rumo.accounts WHERE disabled_at IS NULL") == "3"
                assert query("SELECT count(*) FROM rumo.access_grants WHERE revoked_at IS NULL") == "3"
            admin_issuer = "https://production.example.test/"
            env.update(RUMO_FIRST_ADMIN_NAME="Ana", RUMO_FIRST_ADMIN_EMAIL="ana@example.test",
                       RUMO_FIRST_ADMIN_SUB="auth0|individual")
            if target == "dev":
                create("ensure-first-admin", issuer=admin_issuer, ok=False)
            else:
                create("check-first-admin", issuer=admin_issuer)
                assert query("SELECT count(*) FROM rumo.accounts") == "3"
                with ThreadPoolExecutor(max_workers=2) as pool:
                    assert all(pool.map(lambda _: create("ensure-first-admin", issuer=admin_issuer), range(2)))
                create("check-first-admin", issuer=admin_issuer)
                create("ensure-first-admin", issuer=admin_issuer)
                assert query("SELECT count(*) FROM rumo.accounts") == "4"
                assert query("SELECT count(*) FROM rumo.audit_events") == "11"
                assert query("""SELECT count(*) FROM rumo.access_grants g JOIN rumo.accounts a ON a.id=g.account_id
                                WHERE a.identity_subject='auth0|individual' AND g.role_code='rumo_admin'""") == "1"
                env["RUMO_FIRST_ADMIN_EMAIL"] = "other@example.test"
                create("ensure-first-admin", issuer=admin_issuer, ok=False)
                env["RUMO_FIRST_ADMIN_EMAIL"] = "ana@example.test"
                query("""UPDATE rumo.access_grants SET revoked_at=now() WHERE account_id IN
                         (SELECT id FROM rumo.accounts WHERE identity_subject='auth0|individual')""")
                create("check-first-admin", issuer=admin_issuer, ok=False)
                create("ensure-first-admin", issuer=admin_issuer, ok=False)
                assert query("SELECT count(*) FROM rumo.access_grants WHERE revoked_at IS NULL") == "3"
            print(target, "OK", flush=True)
    finally:
        docker("stop", "-t", "2", db)


if __name__ == "__main__":
    run("dev", "rumo_dev")
    run("production", "rumo_admin")

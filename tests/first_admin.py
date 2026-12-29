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


def check_access(create, query, org):
    reason = "Autorização d'uma empresa fictícia"
    editor = ("Lia", "lia@example.test", "auth0|lia")
    reviewer = ("Luís", "luis@example.test", "auth0|luis")
    admin = query(f"""SELECT p.email || ' ' || a.identity_subject
        FROM rumo.accounts a JOIN rumo.people p ON p.id=a.person_id
        JOIN rumo.access_grants g ON g.account_id=a.id
        WHERE g.role_code='rumo_admin' AND a.identity_issuer='{ISSUER}'""").split()

    def grant(role, *answers, ok=True, issuer=ISSUER):
        return create("grant-role", role, *answers, reason, confirm="CONCEDER", ok=ok, issuer=issuer)

    def revoke(role, *answers, ok=True):
        create("revoke-role", role, *answers, reason, confirm="REVOGAR", ok=ok)

    revoke("rumo_admin", *admin, ok=False)
    grant("unknown_role", *editor, ok=False)
    create("grant-role", "method_admin", *editor, reason, confirm="N", ok=False)
    grant("method_admin", "Ana", *admin)
    grant("method_reviewer", "Ana", *admin, ok=False)
    grant("method_reviewer", "Outra", *admin, ok=False)
    grant("method_reviewer", "Ana", admin[0], "novo-sub", ok=False)
    grant("method_reviewer", "Ana", "novo@example.test", admin[1], ok=False)
    with ThreadPoolExecutor(max_workers=2) as pool:
        assert sum(pool.map(lambda _: grant("method_reviewer", *reviewer, ok=None), range(2))) == 1
    grant("method_admin", *reviewer, ok=False)
    assert query("SELECT count(*) FROM rumo.native_method_editions") == "0"
    assert query("""SELECT count(DISTINCT account_id) FROM rumo.access_grants
                    WHERE role_code IN ('method_admin','method_reviewer') AND revoked_at IS NULL""") == "2"
    grant("cycle_reviewer", org, *reviewer, issuer="https://outro.example.test/", ok=False)
    grant("partner_admin", org, *editor, ok=False)
    grant("cycle_reviewer", org, *reviewer)
    account = query("SELECT id FROM rumo.accounts WHERE identity_subject='auth0|luis'")
    assert query(f"SELECT count(*) FROM rumo.access_grants WHERE account_id='{account}'") == "2"

    def enable(identity, date, ok=True):
        create("grant-credential", org, *identity[1:], "Registro fictício", date, reason, confirm="CONCEDER", ok=ok)

    until = query("SELECT ((now() AT TIME ZONE 'America/Fortaleza')::date+1)::text")
    enable(("Bia","bia@example.test","bia"), until, ok=False)
    enable(reviewer, "2027-02-30", ok=False)
    enable(reviewer, "2000-01-01", ok=False)
    enable(reviewer, until)
    enable(reviewer, until, ok=False)
    credential = query(f"""SELECT id FROM rumo.report_credentials WHERE organization_id='{org}'
        AND account_id='{account}' AND revoked_at IS NULL AND valid_from<=now()
        AND expires_at=(date '{until}'+1)::timestamp AT TIME ZONE 'America/Fortaleza'""")
    assert credential
    create("list-access", *reviewer[1:], contains=credential)
    create("revoke-credential", org, *reviewer[1:], org, reason, confirm="REVOGAR", ok=False)
    create("revoke-credential", org, *reviewer[1:], credential, reason, confirm="REVOGAR")
    enable(reviewer, until)
    query(f"""INSERT INTO rumo.individual_sessions(token_hash,account_id,issuer,subject,mfa)
              VALUES(decode(repeat('ab',32),'hex'),'{account}','{ISSUER}','auth0|luis',true)""")
    revoke("cycle_reviewer", org, *reviewer[1:])
    revoke("cycle_reviewer", org, *reviewer[1:], ok=False)
    assert query(f"SELECT count(*) FROM rumo.individual_sessions WHERE account_id='{account}'") == "0"
    assert query(f"SELECT count(*) FROM rumo.report_credentials WHERE account_id='{account}' AND revoked_at IS NOT NULL") == "2"
    assert query(f"SELECT role_code FROM rumo.access_grants WHERE account_id='{account}' AND revoked_at IS NULL") == "method_reviewer"
    assert query(f"""SELECT count(*) FROM rumo.audit_timeline WHERE organization_id='{org}'
        AND action='access.revoked' AND previous_value->>'role'='cycle_reviewer' AND reason IS NOT NULL""") == "1"

    create("partner", "Parceira inédita", *editor)
    partner = query("SELECT id FROM rumo.organizations WHERE name='Parceira inédita'")
    grant("partner_consultant", partner, *reviewer, ok=False)
    staff = ("Rute", "rute@example.test", "auth0|rute")
    grant("partner_consultant", partner, *staff)
    linked = query(f"""INSERT INTO rumo.portfolio_assignments(partner_id,client_id)
                       VALUES('{partner}','{org}') RETURNING id""")
    query(f"""INSERT INTO rumo.portfolio_seats(assignment_id,account_id,revision,access_mode,reason)
              SELECT '{linked}',id,1,'read','Teste isolado' FROM rumo.accounts WHERE identity_subject='auth0|rute'""")
    revoke("partner_consultant", partner, *staff[1:])
    assert query(f"SELECT access_mode FROM rumo.current_portfolio_seats WHERE assignment_id='{linked}'") == "revoked"

    contact = query(f"""INSERT INTO rumo.people(organization_id,name,email) VALUES
                       ('{org}','Contato','contato@example.test') RETURNING id""")
    grant("journey_member", org, "Outro", "contato@example.test", "contato", ok=False)
    grant("journey_member", org, "Contato", "CONTATO@example.test", "contato")
    assert query("SELECT person_id FROM rumo.accounts WHERE identity_subject='contato'") == contact
    invite = query(f"""INSERT INTO rumo.account_invitations
                       (id,organization_id,person_id,email,role_code,issuer,author_id,author_grant)
                       SELECT gen_random_uuid(),'{org}','{contact}','contato@example.test','journey_member',
                              '{ISSUER}',g.account_id,g.id FROM rumo.access_grants g
                       WHERE g.organization_id='{org}' AND g.role_code='client_admin' LIMIT 1 RETURNING id""")
    revoke("journey_member", org, "contato@example.test", "contato")
    assert query(f"SELECT state FROM rumo.account_invitations WHERE id='{invite}'") == "revoked"
    query("UPDATE rumo.accounts SET disabled_at=now() WHERE identity_subject='contato'")
    grant("plan_member", org, "Contato", "contato@example.test", "contato", ok=False)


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

            def create(mode, *answers, confirm="CRIAR", ok=True, issuer=ISSUER, contains=None):
                result = subprocess.run([ROOT/"create-first-admin.sh", "--"+target, "--"+mode],
                                        env={**env, "RUMO_OIDC_ISSUER": issuer}, text=True, capture_output=True,
                                        input="\n".join([*answers, confirm, ""]))
                if ok is not None:
                    assert (result.returncode == 0) == ok, result
                if contains:
                    assert contains in result.stdout, result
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
            check_access(create, query, org)
            print(target, "OK", flush=True)
    finally:
        docker("stop", "-t", "2", db)


if __name__ == "__main__":
    run("dev", "rumo_dev")
    run("production", "rumo_admin")

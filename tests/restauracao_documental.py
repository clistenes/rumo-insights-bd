"""Confere a cópia lógica do ambiente fictício em outro PostgreSQL isolado."""
import argparse
import hashlib
import subprocess
import tempfile
import time
from contextlib import contextmanager
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ["docker", "compose", "-f", str(ROOT / "compose.yml"), "exec", "-T", "postgres"]
PSQL = ["psql", "-XqAt", "-v", "ON_ERROR_STOP=1", "-U", "rumo_dev", "-d", "rumo"]
DOCUMENT_CHECKS = {
    "originais": """SELECT concat_ws('|',cycle_id,document_id,format,name,media_type,
        octet_length(content),sha256,encode(sha256(content),'hex')) FROM rumo.document_originals ORDER BY cycle_id,document_id,format""",
    "documentos": "SELECT to_jsonb(d) FROM rumo.cycle_documents d ORDER BY cycle_id,id",
    "enquadramentos": "SELECT to_jsonb(p) FROM rumo.document_pathways p ORDER BY cycle_id,revision",
    "origens": "SELECT to_jsonb(s) FROM rumo.document_sources s ORDER BY cycle_id,document_id,source_id",
    "dependências": "SELECT to_jsonb(d) FROM rumo.document_release_dependencies d ORDER BY cycle_id,document_id,release_id",
    "liberações": "SELECT to_jsonb(r) FROM rumo.cycle_releases r ORDER BY id",
    "seleções": "SELECT to_jsonb(s) FROM rumo.document_selections s ORDER BY cycle_id,revision",
    "permissões da seleção": "SELECT to_jsonb(i) FROM rumo.document_selection_items i ORDER BY cycle_id,revision,document_id",
    "convites": "SELECT to_jsonb(i) FROM rumo.document_invitations i ORDER BY id",
    "histórico do ciclo": "SELECT to_jsonb(e) FROM rumo.cycle_events e ORDER BY id",
    "auditoria": "SELECT to_jsonb(a) FROM rumo.audit_events a ORDER BY id",
    "migrações": "SELECT to_jsonb(m) FROM rumo_meta.schema_migrations m ORDER BY version",
}

INSTALLATION_CHECKS = {
    "organizações": """SELECT encode(sha256(convert_to(to_jsonb(o)::text,'UTF8')),'hex')
        FROM rumo.organizations o ORDER BY id""",
    "permissões das contas": """SELECT encode(sha256(convert_to(to_jsonb(g)::text,'UTF8')),'hex')
        FROM rumo.access_grants g ORDER BY id""",
    "vínculos de carteira": "SELECT to_jsonb(a) FROM rumo.portfolio_assignments a ORDER BY id",
    "contratos de capacidade": "SELECT to_jsonb(c) FROM rumo.capacity_contracts c ORDER BY id",
    "revisões dos contratos": """SELECT encode(sha256(convert_to(to_jsonb(t)::text,'UTF8')),'hex')
        FROM rumo.capacity_terms t ORDER BY contract_id,revision""",
    "alterações de acesso contratual": """SELECT encode(sha256(convert_to(to_jsonb(a)::text,'UTF8')),'hex')
        FROM rumo.contract_access_changes a ORDER BY organization_id,revision""",
    "sessões dos visitantes de documentos": """SELECT encode(sha256(convert_to(to_jsonb(s)::text,'UTF8')),'hex')
        FROM rumo.document_guest_sessions s ORDER BY token_hash""",
    "apurações dos ciclos": """SELECT encode(sha256(convert_to(to_jsonb(a)::text,'UTF8')),'hex')
        FROM rumo.cycle_assessments a ORDER BY cycle_id""",
    "revisões de risco": """SELECT encode(sha256(convert_to(to_jsonb(r)::text,'UTF8')),'hex')
        FROM rumo.risk_reviews r ORDER BY id""",
    "registros do inventário": """SELECT encode(sha256(convert_to(to_jsonb(i)::text,'UTF8')),'hex')
        FROM rumo.inventory_entries i ORDER BY id""",
    "encaminhamentos obrigatórios": """SELECT encode(sha256(convert_to((to_jsonb(a)-'evidence')::text,'UTF8')),'hex'),
        octet_length(evidence),encode(sha256(evidence),'hex') FROM rumo.report_actions a ORDER BY id""",
    "credenciais de assinatura de relatórios": """SELECT encode(sha256(convert_to(to_jsonb(c)::text,'UTF8')),'hex')
        FROM rumo.report_credentials c ORDER BY id""",
    "revisões dos relatórios": """SELECT encode(sha256(convert_to(to_jsonb(r)::text,'UTF8')),'hex')
        FROM rumo.report_revisions r ORDER BY cycle_id,kind,revision""",
    "publicações de relatórios": """SELECT to_jsonb(p) FROM rumo.report_publications p
        ORDER BY cycle_id,document_id,revision""",
    "marcas dos relatórios": """SELECT jsonb_build_array(organization_id,id,revision,actor_id,recorded_at,
        octet_length(png),encode(sha256(png),'hex')) FROM rumo.report_logos ORDER BY id""",
    "pedidos de portabilidade": "SELECT to_jsonb(p) FROM rumo.portability_requests p ORDER BY id",
    "ciclos dos pedidos de portabilidade": """SELECT to_jsonb(c) FROM rumo.portability_request_cycles c
        ORDER BY request_id,cycle_id""",
    "prévias de recuperação": "SELECT to_jsonb(p) FROM rumo.portability_previews p ORDER BY id",
    "históricos recuperados": """SELECT encode(sha256(convert_to(to_jsonb(c)::text,'UTF8')),'hex')
        FROM rumo.restored_cycles c ORDER BY id""",
    "originais recuperados": """SELECT jsonb_build_array(organization_id,restored_cycle_id,id,entry,name,sha256,
        octet_length(content),encode(sha256(content),'hex')) FROM rumo.restored_originals ORDER BY id""",
    "ciclos de coleta": """SELECT encode(sha256(convert_to(to_jsonb(c)::text,'UTF8')),'hex')
        FROM rumo.cycles c ORDER BY id""",
    "setores dos ciclos": "SELECT to_jsonb(s) FROM rumo.cycle_sectors s ORDER BY cycle_id,sector_id",
    "convites de coleta": """SELECT encode(sha256(convert_to(to_jsonb(i)::text,'UTF8')),'hex')
        FROM rumo_survey.invites i ORDER BY id""",
    "participações na coleta": """SELECT encode(sha256(convert_to(to_jsonb(s)::text,'UTF8')),'hex')
        FROM rumo_survey.submissions s ORDER BY id""",
    "acessos do RH à coleta": "SELECT to_jsonb(m) FROM rumo.cycle_monitors m ORDER BY id",
    "débitos de capacidade": "SELECT to_jsonb(e) FROM rumo.capacity_entries e ORDER BY cycle_id",
    "arquivos da Jornada": """SELECT jsonb_build_array(cycle_id,id,name,author_id,uploaded_at,
        octet_length(content),encode(sha256(content),'hex')) FROM rumo.journey_evidence ORDER BY cycle_id,id""",
    "vínculos de arquivos da Jornada": """SELECT to_jsonb(l) FROM rumo.journey_evidence_links l
        ORDER BY cycle_id,activity,evidence_id""",
    "resumos do programa": """SELECT jsonb_build_array(organization_id,cycle_id,id,generated_by,generated_at,projection,
        octet_length(pdf),encode(sha256(pdf),'hex')) FROM rumo.program_summaries ORDER BY cycle_id,id""",
    "pacotes do método": """SELECT jsonb_build_array(digest,octet_length(archive),encode(sha256(archive),'hex'))
        FROM rumo.native_method_packages ORDER BY digest""",
    "edições e evidências do método": """SELECT jsonb_build_array(id,issuer,package_digest,author_id,rights,manual_name,
        octet_length(manual),encode(sha256(manual),'hex'),submitted_at,reviewer_id,reviewed_at,review_note,evidence_name,
        octet_length(evidence),encode(sha256(evidence),'hex'),published_by,published_at,published_version)
        FROM rumo.native_method_editions ORDER BY id""",
    "menus por instalação": "SELECT to_jsonb(m) FROM rumo.individual_menu_revisions m ORDER BY issuer,revision",
    "edições da Jornada": "SELECT to_jsonb(e) FROM rumo.journey_editions e ORDER BY revision",
    "publicações por instalação": "SELECT to_jsonb(c) FROM rumo.journey_edition_channels c ORDER BY issuer,revision",
    "pareceres de adoção": "SELECT to_jsonb(r) FROM rumo.journey_edition_reviews r ORDER BY cycle_id,from_revision,to_revision",
    "artigos de ajuda": "SELECT to_jsonb(a) FROM rumo.help_articles a ORDER BY id",
    "revisões de ajuda": "SELECT to_jsonb(r) FROM rumo.help_revisions r ORDER BY article_id,revision",
    "contribuições da biblioteca": "SELECT to_jsonb(c) FROM rumo.library_contributions c ORDER BY id",
    "revisões da biblioteca": "SELECT to_jsonb(r) FROM rumo.library_contribution_revisions r ORDER BY contribution_id,revision",
    "pedidos de e-mail da Jornada": "SELECT to_jsonb(q) FROM rumo.journey_mail_requests q ORDER BY cycle_id,id",
    "entregas da Jornada": "SELECT to_jsonb(d) FROM rumo.journey_mail_deliveries d ORDER BY cycle_id,request_id,person_id",
    "preferências de avisos": "SELECT to_jsonb(p) FROM rumo.notice_preferences p ORDER BY organization_id,category,revision",
    "avisos": "SELECT to_jsonb(e) FROM rumo.notice_events e ORDER BY id",
    "entregas de avisos": "SELECT to_jsonb(d) FROM rumo.notice_deliveries d ORDER BY event_id,person_id,channel",
}


@contextmanager
def snapshot(source=None):
    with subprocess.Popen((source or SOURCE) + PSQL, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as session:
        try:
            session.stdin.write("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\nSELECT pg_export_snapshot();\n")
            session.stdin.flush()
            key = session.stdout.readline().strip()
            if not key or any(ch not in "0123456789ABCDEFabcdef-" for ch in key):
                raise ValueError("O PostgreSQL não forneceu o identificador da cópia.")
            yield key
        finally:
            session.stdin.close()
            session.wait(timeout=15)


HISTORY_REQUIRED = ("migrações", "organizações", "prévias de recuperação",
                    "históricos recuperados", "originais recuperados")

# A faithful copy can still reproduce a broken association in the source.
HISTORY_ERRORS = """
    WITH declared AS (
        SELECT c.organization_id, c.id, f->>'entry', f->>'name', (f->>'size')::bigint, f->>'sha256'
        FROM rumo.restored_cycles c CROSS JOIN LATERAL jsonb_array_elements(c.snapshot->'files') f
    ), stored AS (
        SELECT organization_id, restored_cycle_id, entry, name, octet_length(content), sha256
        FROM rumo.restored_originals
    )
    SELECT 'identificador do ciclo' FROM rumo.restored_cycles
        WHERE snapshot->>'id' IS DISTINCT FROM source_cycle_id::text
           OR jsonb_typeof(snapshot->'files') IS DISTINCT FROM 'array'
    UNION ALL
    SELECT 'quantidade de ciclos da prévia' FROM rumo.portability_previews p
        LEFT JOIN rumo.restored_cycles c ON c.preview_id=p.id AND c.organization_id=p.organization_id
        GROUP BY p.id HAVING count(c.id) <> coalesce(p.inserted,0)
    UNION ALL
    SELECT 'originais do histórico' WHERE EXISTS (
        (TABLE declared EXCEPT ALL TABLE stored) UNION ALL (TABLE stored EXCEPT ALL TABLE declared)
    )
    LIMIT 1"""


def verify_data(command, key=None):
    results = {}
    begin = "BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY; "
    if key:
        begin += f"SET TRANSACTION SNAPSHOT '{key}'; "
    begin += "SET LOCAL TIME ZONE 'UTC'; "
    error = subprocess.check_output(command + PSQL + ["-c", begin + HISTORY_ERRORS + "; COMMIT"], text=True)
    if error.strip():
        raise ValueError("Histórico recuperado inconsistente em " + error.strip())
    for name, query in (DOCUMENT_CHECKS | INSTALLATION_CHECKS).items():
        sql = begin + query + "; COMMIT"
        with subprocess.Popen(command + PSQL + ["-c", sql], stdout=subprocess.PIPE) as proc:
            digest = hashlib.sha256()
            count = 0
            for line in proc.stdout:
                digest.update(line)
                count += 1
            if proc.wait():
                raise RuntimeError("Falha ao conferir " + name)
        results[name] = count, digest.hexdigest()
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--historicos-recuperados", action="store_true",
                        help="exigir históricos e originais recuperados em vez dos dados dos aceites documentais")
    parser.add_argument("--container-origem", help="nome ou ID do PostgreSQL fictício a conferir")
    args = parser.parse_args()
    source = ["docker", "exec", "-i", "--", args.container_origem] if args.container_origem else SOURCE
    with tempfile.TemporaryFile() as backup, snapshot(source) as key:
        expected = verify_data(source, key)
        if args.historicos_recuperados:
            if not all(expected[name][0] for name in HISTORY_REQUIRED):
                raise ValueError("Recupere um pacote com pelo menos um original antes da conferência.")
        elif not all(expected[name][0] for name in DOCUMENT_CHECKS):
            raise ValueError("Execute os aceites documentais e de convite para incluir todos os registros da conferência.")
        subprocess.run(source + ["pg_dump", "-Fc", "--no-owner", "--no-acl", "--snapshot="+key,
                                "-U", "rumo_dev", "rumo"], stdout=backup, check=True)
        # The temporary destination has no published port, external network or persistent data volume.
        container = subprocess.check_output(["docker", "run", "--rm", "--detach", "--network", "none",
            "--tmpfs", "/var/lib/postgresql", "-e", "POSTGRES_USER=rumo_dev", "-e", "POSTGRES_DB=rumo",
            "-e", "POSTGRES_HOST_AUTH_METHOD=trust", "postgres:19.0-trixie"], text=True).strip()
        try:
            restored = ["docker", "exec", "-i", container]
            for _ in range(90):
                if subprocess.run(restored + ["pg_isready", "-q", "-h", "127.0.0.1", "-U", "rumo_dev"]).returncode == 0:
                    break
                time.sleep(.5)
            else:
                raise RuntimeError("A instância de conferência não iniciou.")
            backup.seek(0)
            subprocess.run(restored + ["pg_restore", "--single-transaction", "--exit-on-error", "--no-owner",
                                      "--no-acl", "-U", "rumo_dev", "-d", "rumo"], stdin=backup, check=True)
            actual = verify_data(restored)
            for name, value in expected.items():
                if actual[name] != value:
                    raise ValueError("A restauração divergiu em " + name)
                print(f"{name}: {value[0]} registros conferidos")
        finally:
            subprocess.run(["docker", "stop", container], stdout=subprocess.DEVNULL, check=True)


if __name__ == "__main__":
    main()

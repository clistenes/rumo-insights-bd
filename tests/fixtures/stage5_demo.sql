BEGIN;
DO $$
BEGIN
    IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF;
END
$$;

INSERT INTO rumo.people(id,organization_id,name,email)
VALUES ('20000000-0000-4000-8000-000000000009','10000000-0000-4000-8000-000000000001',
        'Responsável técnica de demonstração','assinatura-alfa@example.invalid') ON CONFLICT (id) DO NOTHING;
INSERT INTO rumo.accounts(id,person_id,identity_issuer,identity_subject)
VALUES ('30000000-0000-4000-8000-000000000009','20000000-0000-4000-8000-000000000009',
        'rumo-local-demo','signer-alfa') ON CONFLICT (id) DO NOTHING;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code)
VALUES ('40000000-0000-4000-8000-000000000011','10000000-0000-4000-8000-000000000002',
        '30000000-0000-4000-8000-000000000009','cycle_reviewer') ON CONFLICT (id) DO NOTHING;
INSERT INTO rumo.report_credentials(id,organization_id,account_id,label,valid_from)
VALUES ('60000000-0000-4000-8000-000000000009','10000000-0000-4000-8000-000000000002',
        '30000000-0000-4000-8000-000000000009','Credencial fictícia para homologação','2026-01-01') ON CONFLICT (id) DO NOTHING;
COMMIT;

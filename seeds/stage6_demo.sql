BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' THEN RAISE EXCEPTION 'Somente no banco de desenvolvimento.'; END IF; END $$;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code)
VALUES ('40000000-0000-4000-8000-000000000012','10000000-0000-4000-8000-000000000002',
        '30000000-0000-4000-8000-000000000006','effect_reviewer') ON CONFLICT (id) DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' THEN RAISE EXCEPTION 'Somente no banco de desenvolvimento.'; END IF; END $$;
INSERT INTO rumo.people(id,organization_id,name,email)
VALUES ('20000000-0000-4000-8000-000000000010','10000000-0000-4000-8000-000000000001',
        'Curadoria da biblioteca · demonstração','curadoria@example.invalid') ON CONFLICT(id) DO NOTHING;
INSERT INTO rumo.accounts(id,person_id,identity_issuer,identity_subject)
VALUES ('30000000-0000-4000-8000-000000000010','20000000-0000-4000-8000-000000000010',
        'rumo-local-demo','library-curator') ON CONFLICT(id) DO NOTHING;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code)
VALUES ('40000000-0000-4000-8000-000000000013','10000000-0000-4000-8000-000000000001',
        '30000000-0000-4000-8000-000000000010','library_curator') ON CONFLICT(id) DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' THEN RAISE EXCEPTION 'Somente no banco de desenvolvimento.'; END IF; END $$;
INSERT INTO rumo.people(id,organization_id,name,email)
VALUES ('20000000-0000-4000-8000-000000000011','10000000-0000-4000-8000-000000000001',
        'Administração metodológica · demonstração','metodo@example.invalid') ON CONFLICT(id) DO NOTHING;
INSERT INTO rumo.accounts(id,person_id,identity_issuer,identity_subject)
VALUES ('30000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000011',
        'rumo-local-demo','method-editor') ON CONFLICT(id) DO NOTHING;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code)
VALUES ('40000000-0000-4000-8000-000000000014','10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000011','method_admin'),
       ('40000000-0000-4000-8000-000000000015','10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000006','method_reviewer')
ON CONFLICT(id) DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' THEN RAISE EXCEPTION 'Somente no banco de desenvolvimento.'; END IF; END $$;
INSERT INTO rumo.commercial_plans(id,label)
VALUES ('70000000-0000-4000-8000-000000000001','Básico'),
       ('70000000-0000-4000-8000-000000000002','Gestão'),
       ('70000000-0000-4000-8000-000000000003','Completo')
ON CONFLICT DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
INSERT INTO rumo.people(id,organization_id,name,email) VALUES
    ('20000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000002','Carlos · demonstração','carlos@example.invalid'),
    ('20000000-0000-4000-8000-000000000008','10000000-0000-4000-8000-000000000002','Joana · demonstração','joana@example.invalid')
    ON CONFLICT (id) DO NOTHING;
INSERT INTO rumo.accounts(id,person_id,identity_issuer,identity_subject) VALUES
    ('30000000-0000-4000-8000-000000000007','20000000-0000-4000-8000-000000000007','rumo-local-demo','carlos-alfa'),
    ('30000000-0000-4000-8000-000000000008','20000000-0000-4000-8000-000000000008','rumo-local-demo','joana-alfa')
    ON CONFLICT (id) DO NOTHING;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code) VALUES
    ('40000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000007','journey_member'),
    ('40000000-0000-4000-8000-000000000008','10000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000008','journey_member')
    ON CONFLICT (id) DO NOTHING;
COMMIT;

-- Explicit Plan grants for the same fictional people, independent of Journey access.
BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code) VALUES
    ('40000000-0000-4000-8000-000000000009','10000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000007','plan_member'),
    ('40000000-0000-4000-8000-000000000010','10000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000008','plan_member')
    ON CONFLICT (id) DO NOTHING;
INSERT INTO rumo.sectors(id,organization_id,name) VALUES
    ('60000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000002','Planejamento Alfa'),
    ('60000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000002','Produção Alfa'),
    ('60000000-0000-4000-8000-000000000006','10000000-0000-4000-8000-000000000002','Qualidade Alfa'),
    ('60000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000002','Recepção Alfa'),
    ('60000000-0000-4000-8000-000000000008','10000000-0000-4000-8000-000000000002','Suprimentos Alfa')
    ON CONFLICT (id) DO NOTHING;
COMMIT;

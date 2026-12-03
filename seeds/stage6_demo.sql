BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' THEN RAISE EXCEPTION 'Somente no banco de desenvolvimento.'; END IF; END $$;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code)
VALUES ('40000000-0000-4000-8000-000000000012','10000000-0000-4000-8000-000000000002',
        '30000000-0000-4000-8000-000000000006','effect_reviewer') ON CONFLICT (id) DO NOTHING;
COMMIT;

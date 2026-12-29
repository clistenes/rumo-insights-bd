BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code)
VALUES ('40000000-0000-4000-8000-000000000012','10000000-0000-4000-8000-000000000002',
        '30000000-0000-4000-8000-000000000006','effect_reviewer') ON CONFLICT (id) DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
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
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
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
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
INSERT INTO rumo.commercial_plans(id,label)
VALUES ('70000000-0000-4000-8000-000000000001','Básico'),
       ('70000000-0000-4000-8000-000000000002','Gestão'),
       ('70000000-0000-4000-8000-000000000003','Completo')
ON CONFLICT DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
INSERT INTO rumo.help_articles(id,created_by)
VALUES ('71000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001'),
       ('71000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000001')
ON CONFLICT DO NOTHING;
INSERT INTO rumo.help_revisions(article_id,revision,state,category,module_code,stage,audience,content,author_id)
VALUES ('71000000-0000-4000-8000-000000000001',1,'published','operational','v7journey',1,'all',
    '{"title":"Preparar uma avaliação","description":"Confira os responsáveis, a população elegível e os critérios de coleta na etapa Preparar e planejar.","transcript":"Na Jornada, abra Preparar e planejar. Registre as atividades de trabalho e as providências do levantamento preliminar. Confira a abrangência do ciclo e distribua as responsabilidades antes de abrir a coleta.","language":"pt-BR","version":"V8.1.12"}',
    '30000000-0000-4000-8000-000000000001'),
    ('71000000-0000-4000-8000-000000000002',1,'published','operational','resultados',NULL,'all',
    '{"title":"Consultar a matriz","description":"Abra os resultados liberados do ciclo e confira a legenda da matriz.","transcript":"Consulte o nível do perigo no inventário do mesmo ciclo e recorte. A revisão técnica registra a justificativa e as evidências de cada alteração.","language":"pt-BR","version":"V8.1.12"}',
    '30000000-0000-4000-8000-000000000001')
ON CONFLICT DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
INSERT INTO rumo.people(id,organization_id,name,email) VALUES
 ('20000000-0000-4000-8000-000000000012','10000000-0000-4000-8000-000000000004','Gestão da Horizonte','gestao-horizonte@example.invalid'),
 ('20000000-0000-4000-8000-000000000013','10000000-0000-4000-8000-000000000004','Consultor técnico Horizonte','tecnico-horizonte@example.invalid')
ON CONFLICT DO NOTHING;
INSERT INTO rumo.accounts(id,person_id,identity_issuer,identity_subject) VALUES
 ('30000000-0000-4000-8000-000000000012','20000000-0000-4000-8000-000000000012','rumo-local-demo','partner-admin'),
 ('30000000-0000-4000-8000-000000000013','20000000-0000-4000-8000-000000000013','rumo-local-demo','partner-technical')
ON CONFLICT DO NOTHING;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code) VALUES
 ('40000000-0000-4000-8000-000000000016','10000000-0000-4000-8000-000000000004','30000000-0000-4000-8000-000000000012','partner_admin'),
 ('40000000-0000-4000-8000-000000000017','10000000-0000-4000-8000-000000000004','30000000-0000-4000-8000-000000000013','partner_consultant')
ON CONFLICT DO NOTHING;
COMMIT;

BEGIN;
DO $$ BEGIN IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN RAISE EXCEPTION 'Somente no banco descartável de testes.'; END IF; END $$;
INSERT INTO rumo.people(id,organization_id,name,email) VALUES
 ('20000000-0000-4000-8000-000000000014','10000000-0000-4000-8000-000000000001','Comercial de demonstração','comercial@example.invalid'),
 ('20000000-0000-4000-8000-000000000015','10000000-0000-4000-8000-000000000001','Suporte de demonstração','suporte@example.invalid')
ON CONFLICT DO NOTHING;
INSERT INTO rumo.accounts(id,person_id,identity_issuer,identity_subject) VALUES
 ('30000000-0000-4000-8000-000000000014','20000000-0000-4000-8000-000000000014','rumo-local-demo','commercial'),
 ('30000000-0000-4000-8000-000000000015','20000000-0000-4000-8000-000000000015','rumo-local-demo','support')
ON CONFLICT DO NOTHING;
INSERT INTO rumo.access_grants(id,organization_id,account_id,role_code) VALUES
 ('40000000-0000-4000-8000-000000000018','10000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000014','commercial'),
 ('40000000-0000-4000-8000-000000000019','10000000-0000-4000-8000-000000000003','30000000-0000-4000-8000-000000000015','support_directory'),
 ('40000000-0000-4000-8000-000000000020','10000000-0000-4000-8000-000000000003','30000000-0000-4000-8000-000000000011','method_directory')
ON CONFLICT DO NOTHING;
COMMIT;

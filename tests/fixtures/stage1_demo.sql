BEGIN;

DO $$
BEGIN
    IF current_user<>'rumo_dev' OR current_setting('rumo.isolated_test',true) IS DISTINCT FROM 'on' THEN
        RAISE EXCEPTION 'Somente no banco descartável de testes.';
    END IF;
END
$$;

INSERT INTO rumo.organizations (id, kind, name) VALUES
    ('10000000-0000-4000-8000-000000000001', 'rumo', 'Equipe Rumo · demonstração'),
    ('10000000-0000-4000-8000-000000000002', 'client', 'Empresa Alfa'),
    ('10000000-0000-4000-8000-000000000003', 'client', 'Empresa Beta'),
    ('10000000-0000-4000-8000-000000000004', 'partner', 'Consultoria Horizonte')
ON CONFLICT (id) DO NOTHING;

INSERT INTO rumo.people (id, organization_id, name, email) VALUES
    ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001',
        'Administradora Rumo', 'rumo@example.invalid'),
    ('20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000002',
        'Administrador Alfa', 'alfa@example.invalid'),
    ('20000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000003',
        'Administradora Beta', 'beta@example.invalid'),
    ('20000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000004',
        'Consultora Horizonte', 'horizonte@example.invalid')
ON CONFLICT (id) DO NOTHING;

INSERT INTO rumo.accounts (id, person_id, identity_issuer, identity_subject) VALUES
    ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001',
        'rumo-local-demo', 'rumo-admin'),
    ('30000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000002',
        'rumo-local-demo', 'client-alfa'),
    ('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000003',
        'rumo-local-demo', 'client-beta'),
    ('30000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000004',
        'rumo-local-demo', 'partner-consultant')
ON CONFLICT (id) DO NOTHING;

INSERT INTO rumo.access_grants (id, organization_id, account_id, role_code) VALUES
    ('40000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001',
        '30000000-0000-4000-8000-000000000001', 'rumo_admin'),
    ('40000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000002',
        '30000000-0000-4000-8000-000000000002', 'client_admin'),
    ('40000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000003',
        '30000000-0000-4000-8000-000000000003', 'client_admin'),
    ('40000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000004',
        '30000000-0000-4000-8000-000000000004', 'partner_consultant')
ON CONFLICT (id) DO NOTHING;

INSERT INTO rumo.portfolio_assignments (id, partner_id, client_id) VALUES
    ('50000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000004',
        '10000000-0000-4000-8000-000000000002')
ON CONFLICT DO NOTHING;

DO $$ BEGIN
    IF to_regclass('rumo.portfolio_seats') IS NOT NULL THEN
        INSERT INTO rumo.portfolio_seats(assignment_id,account_id,revision,access_mode,reason)
        SELECT id,'30000000-0000-4000-8000-000000000004',1,'directory','Acesso cadastral de demonstração.'
        FROM rumo.portfolio_assignments WHERE id='50000000-0000-4000-8000-000000000001' AND revoked_at IS NULL
        ON CONFLICT DO NOTHING;
    END IF;
END $$;
COMMIT;

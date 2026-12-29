-- Executado pelo operador via create-first-admin.sh. Nenhuma função permanente.
BEGIN;
SET LOCAL lock_timeout = '10s';
-- Serializa o primeiro acesso e as verificações de duplicidade entre operadores.
SELECT pg_advisory_xact_lock(725419891, 2) \gset

CREATE FUNCTION pg_temp.provision(
    operation text, provider text, subject text, company text, existing uuid,
    full_name text, address text
) RETURNS TABLE (empresa uuid, conta uuid, papel text) LANGUAGE plpgsql AS $$
DECLARE
    person uuid;
    grant_id uuid;
    audit jsonb;
BEGIN
    IF operation NOT IN ('first-admin', 'check-first-admin', 'ensure-first-admin', 'company', 'company-user', 'partner')
       OR (operation='company-user') <> (existing IS NOT NULL)
       OR length(full_name) NOT BETWEEN 1 AND 150 OR length(company) NOT BETWEEN 1 AND 200 THEN
        RAISE EXCEPTION 'Confira a operação, o nome da pessoa (até 150 caracteres) e da empresa (até 200).';
    END IF;

    -- On retry, accept only the same active administrator. Never restore a revoked grant.
    IF operation IN ('check-first-admin','ensure-first-admin') THEN
        SELECT o.id,a.id,g.role_code INTO empresa,conta,papel
        FROM rumo.accounts a JOIN rumo.people p ON p.id=a.person_id
        JOIN rumo.organizations o ON o.id=p.organization_id
        JOIN rumo.access_grants g ON g.account_id=a.id AND g.organization_id=o.id
        WHERE a.identity_issuer=provider AND a.identity_subject=subject AND lower(btrim(p.email))=lower(address)
          AND o.kind='rumo' AND g.role_code='rumo_admin' AND g.revoked_at IS NULL
          AND (g.expires_at IS NULL OR g.expires_at>now()) AND a.disabled_at IS NULL
          AND p.archived_at IS NULL AND o.archived_at IS NULL;
        IF FOUND THEN
            RETURN NEXT;
            RETURN;
        END IF;
    END IF;

    IF EXISTS (SELECT FROM rumo.accounts a JOIN rumo.people p ON p.id=a.person_id
               WHERE a.identity_issuer=provider AND
                   (a.identity_subject=subject OR lower(btrim(p.email))=lower(address))) THEN
        RAISE EXCEPTION 'Identidade ou e-mail já cadastrado neste emissor. Nenhum acesso foi alterado.';
    END IF;

    IF operation IN ('first-admin','check-first-admin','ensure-first-admin') THEN
        IF EXISTS (SELECT FROM rumo.organizations o WHERE o.kind='rumo'
                   AND rumo.organization_in_issuer(o.id,provider)) THEN
            RAISE EXCEPTION 'A instalação já tem uma organização Rumo. O primeiro acesso não pode ser repetido.';
        END IF;
        papel := 'rumo_admin';
    ELSE
        IF NOT EXISTS (
            SELECT FROM rumo.access_grants g JOIN rumo.accounts a ON a.id=g.account_id
            JOIN rumo.people p ON p.id=a.person_id JOIN rumo.organizations o ON o.id=g.organization_id
            JOIN rumo.organizations home ON home.id=p.organization_id
            WHERE a.identity_issuer=provider AND o.kind='rumo' AND g.role_code='rumo_admin'
              AND o.archived_at IS NULL AND home.archived_at IS NULL AND a.disabled_at IS NULL
              AND p.archived_at IS NULL AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at>now())
        ) THEN
            RAISE EXCEPTION 'É necessário um administrador Rumo ativo neste emissor.';
        END IF;
        papel := CASE WHEN operation='partner' THEN 'partner_admin' ELSE 'client_admin' END;
    END IF;

    audit := jsonb_build_object('source','create-first-admin.sh','operator',session_user,'issuer',provider,
                                'reason','Cadastro administrativo via terminal');
    IF existing IS NULL THEN
        IF EXISTS (SELECT FROM rumo.organizations o WHERE rumo.directory_search_key(o.name)=rumo.directory_search_key(company)
                   AND rumo.organization_in_issuer(o.id,provider)) THEN
            RAISE EXCEPTION 'Nome de organização já cadastrado. Confira o UUID e use --grant-role.';
        END IF;
        IF operation='check-first-admin' THEN
            RETURN;
        END IF;
        INSERT INTO rumo.organizations(kind,name)
          VALUES (CASE papel WHEN 'rumo_admin' THEN 'rumo' WHEN 'partner_admin' THEN 'partner' ELSE 'client' END,company)
          RETURNING id INTO empresa;
        INSERT INTO rumo.audit_events(organization_id,action,resource_type,resource_id,details)
          VALUES (empresa,'organization.created','organization',empresa,audit);
    ELSE
        SELECT o.id INTO empresa FROM rumo.organizations o
        WHERE o.id=existing AND o.name=company AND o.kind='client' AND o.archived_at IS NULL
          AND rumo.organization_in_issuer(o.id,provider) AND rumo.contract_access(o.id) IN ('active','warning')
        FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Empresa alterada, indisponível para este emissor ou com acesso restrito.';
        END IF;
    END IF;

    INSERT INTO rumo.people(organization_id,name,email) VALUES (empresa,full_name,address) RETURNING id INTO person;
    INSERT INTO rumo.accounts(person_id,identity_issuer,identity_subject)
      VALUES (person,provider,subject) RETURNING id INTO conta;
    INSERT INTO rumo.access_grants(organization_id,account_id,role_code,justification)
      VALUES (empresa,conta,papel,'Cadastro administrativo via create-first-admin.sh') RETURNING id INTO grant_id;
    INSERT INTO rumo.audit_events(organization_id,action,resource_type,resource_id,details) VALUES
      (empresa,'account.created','account',conta,audit),
      (empresa,'access.granted','access_grant',grant_id,
       audit || jsonb_build_object('current',jsonb_build_object('account',conta,'role',papel)));
    RETURN NEXT;
END $$;

SELECT * FROM pg_temp.provision(:'operation', :'issuer', :'subject', :'company',
                               NULLIF(:'org','')::uuid, :'name', :'email');
COMMIT;

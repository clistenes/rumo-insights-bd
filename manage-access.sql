-- Operação interativa do create-first-admin.sh. Nenhuma permissão no banco da API é ampliada.
BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL TIME ZONE 'America/Fortaleza';
SELECT pg_advisory_xact_lock(725419891, 2) \gset

CREATE TEMP VIEW central_admins AS
    SELECT g.organization_id,g.account_id,a.identity_issuer
    FROM rumo.access_grants g JOIN rumo.accounts a ON a.id=g.account_id
    JOIN rumo.people p ON p.id=a.person_id JOIN rumo.organizations h ON h.id=p.organization_id
    JOIN rumo.organizations o ON o.id=g.organization_id
    WHERE o.kind='rumo' AND g.role_code='rumo_admin' AND g.revoked_at IS NULL
      AND (g.expires_at IS NULL OR g.expires_at>now()) AND a.disabled_at IS NULL
      AND p.archived_at IS NULL AND h.archived_at IS NULL AND o.archived_at IS NULL;

CREATE FUNCTION pg_temp.manage_access(
    operation text, provider text, subject text, company text, target uuid, full_name text, address text,
    requested text, reason text, registration text, through_day date, credential_id uuid
) RETURNS TABLE (organizacao uuid, conta uuid, perfil text, credencial uuid) LANGUAGE plpgsql AS $$
DECLARE
    expected_kind text;
    home uuid;
    person uuid;
    grant_id uuid;
    expires timestamptz;
    stamp jsonb := jsonb_build_object('source','create-first-admin.sh','operator',session_user,
                                      'issuer',provider,'reason',reason);
    change jsonb;
    granting boolean := operation IN ('grant-role','grant-credential');
BEGIN
    IF operation NOT IN ('grant-role','revoke-role','grant-credential','revoke-credential')
       OR length(btrim(reason)) NOT BETWEEN 1 AND 1000
       OR (operation='grant-role' AND length(btrim(full_name)) NOT BETWEEN 1 AND 150)
       OR (operation IN ('grant-credential','revoke-credential') AND requested <> 'cycle_reviewer') THEN
        RAISE EXCEPTION 'Confira operação, nome (até 150 caracteres) e justificativa (até 1000).';
    END IF;
    expected_kind := CASE
      WHEN requested IN ('rumo_admin','commercial','finance','method_admin','method_reviewer','library_curator') THEN 'rumo'
      WHEN requested IN ('partner_admin','partner_consultant') THEN 'partner'
      WHEN requested IN ('client_admin','client_monitor','cycle_reviewer','effect_reviewer','journey_member',
                         'plan_member','support_directory','method_directory') THEN 'client' END;
    SELECT o.id INTO organizacao FROM rumo.organizations o
      WHERE o.id=target AND o.kind=expected_kind AND o.name=company AND o.archived_at IS NULL
        AND rumo.organization_in_issuer(o.id,provider)
        AND (NOT granting OR o.kind<>'client' OR rumo.contract_access(o.id) IN ('active','warning'))
      FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Organização alterada ou indisponível para o perfil, emissor ou contrato.';
    END IF;
    IF granting AND NOT EXISTS(SELECT FROM central_admins WHERE identity_issuer=provider) THEN
        RAISE EXCEPTION 'É necessário um administrador Rumo ativo neste emissor.';
    END IF;

    -- A identidade é o par emissor/sub. O e-mail serve para conferência, nunca para trocar o sub.
    SELECT a.id,p.organization_id INTO conta,home
      FROM rumo.accounts a JOIN rumo.people p ON p.id=a.person_id JOIN rumo.organizations h ON h.id=p.organization_id
      WHERE a.identity_issuer=provider AND a.identity_subject=subject AND lower(btrim(p.email))=lower(address)
        AND (NOT granting OR (a.disabled_at IS NULL AND p.archived_at IS NULL AND h.archived_at IS NULL))
        AND (operation<>'grant-role' OR lower(btrim(p.name))=lower(full_name))
      FOR UPDATE OF a,p;
    IF NOT FOUND THEN
        IF operation<>'grant-role' OR EXISTS(
            SELECT FROM rumo.accounts a JOIN rumo.people p ON p.id=a.person_id
            WHERE a.identity_issuer=provider AND
                  (a.identity_subject=subject OR lower(btrim(p.email))=lower(address))
        ) THEN
            RAISE EXCEPTION 'Identidade indisponível. Confira emissor, sub, e-mail, nome e situação da conta.';
        END IF;
        -- Preserva o contato criado anteriormente na organização e seus vínculos.
        SELECT p.id INTO person FROM rumo.people p WHERE p.organization_id=target
          AND lower(btrim(p.email))=lower(address) FOR UPDATE;
        IF FOUND THEN
            IF NOT EXISTS(SELECT FROM rumo.people p WHERE p.id=person AND p.archived_at IS NULL
                          AND lower(btrim(p.name))=lower(full_name))
               OR EXISTS(SELECT FROM rumo.accounts a WHERE a.person_id=person) THEN
                RAISE EXCEPTION 'O contato preexistente precisa de conferência. Nenhum vínculo foi modificado.';
            END IF;
        ELSE
            INSERT INTO rumo.people(organization_id,name,email) VALUES(target,full_name,address) RETURNING id INTO person;
        END IF;
        INSERT INTO rumo.accounts(person_id,identity_issuer,identity_subject)
          VALUES(person,provider,subject) RETURNING id INTO conta;
        home := target;
        INSERT INTO rumo.audit_events(organization_id,action,resource_type,resource_id,details)
          VALUES(target,'account.created','account',conta,stamp);
    END IF;

    perfil := requested;
    change := jsonb_build_object('account',conta,'role',requested);
    IF operation='grant-role' THEN
        IF requested='partner_consultant' AND home<>target THEN
            RAISE EXCEPTION 'A conta do consultor precisa pertencer à equipe desta parceira.';
        END IF;
        IF EXISTS(SELECT FROM rumo.access_grants g WHERE g.account_id=conta AND g.organization_id=target
                  AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at>now())
                  AND (g.role_code=requested OR
                      (requested IN ('method_admin','method_reviewer') AND g.role_code IN ('method_admin','method_reviewer')))) THEN
            RAISE EXCEPTION 'Perfil já ativo ou incompatível. Autoria e revisão do método exigem pessoas distintas.';
        END IF;
        INSERT INTO rumo.access_grants(organization_id,account_id,role_code,justification)
          VALUES(target,conta,requested,reason) RETURNING id INTO grant_id;
        INSERT INTO rumo.audit_events(organization_id,action,resource_type,resource_id,details)
          VALUES(target,'access.granted','access_grant',grant_id,stamp || jsonb_build_object('current',change));
    ELSIF operation='revoke-role' THEN
        IF requested='rumo_admin' AND NOT EXISTS(
            SELECT FROM central_admins WHERE identity_issuer=provider AND organization_id=target AND account_id<>conta
        ) THEN
            RAISE EXCEPTION 'Cadastre outro administrador ativo antes de remover o último administrador Rumo.';
        END IF;
        WITH revoked AS (
            UPDATE rumo.access_grants g SET revoked_at=clock_timestamp()
              WHERE g.account_id=conta AND g.organization_id=target AND g.role_code=requested
                AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at>now()) RETURNING g.id
        )
        INSERT INTO rumo.audit_events(organization_id,action,resource_type,resource_id,details)
          SELECT target,'access.revoked','access_grant',id,stamp || jsonb_build_object('previous',change) FROM revoked;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'A conta não tem o perfil ativo nesta organização.';
        END IF;
        -- Impede que um convite antigo volte a conceder o acesso retirado.
        UPDATE rumo.account_invitations i SET state='revoked',decided_at=clock_timestamp(),
            mail_state=CASE WHEN mail_state='queued' THEN 'cancelled' ELSE mail_state END
          WHERE i.issuer=provider AND i.organization_id=target AND lower(i.email)=lower(address)
            AND i.role_code=requested AND i.state='pending';
        IF requested='partner_consultant' THEN
            INSERT INTO rumo.portfolio_seats(assignment_id,account_id,revision,access_mode,reason)
              SELECT s.assignment_id,conta,s.revision+1,'revoked',manage_access.reason
              FROM rumo.current_portfolio_seats s JOIN rumo.portfolio_assignments p ON p.id=s.assignment_id
              WHERE s.account_id=conta AND p.partner_id=target AND p.revoked_at IS NULL AND s.access_mode<>'revoked';
        END IF;
    ELSIF operation='grant-credential' THEN
        IF NOT EXISTS(SELECT FROM rumo.access_grants g WHERE g.organization_id=target
                      AND g.account_id=conta AND g.role_code='cycle_reviewer'
                      AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at>now())) THEN
            RAISE EXCEPTION 'A assinatura requer o perfil cycle_reviewer ativo nesta cliente.';
        END IF;
        IF length(btrim(registration)) NOT BETWEEN 1 AND 150 OR through_day IS NULL OR through_day<current_date THEN
            RAISE EXCEPTION 'Informe o registro profissional (até 150 caracteres) e uma validade vigente.';
        END IF;
        IF EXISTS(SELECT FROM rumo.report_credentials c WHERE c.account_id=conta AND c.organization_id=target
                  AND c.revoked_at IS NULL AND (c.expires_at IS NULL OR c.expires_at>now())) THEN
            RAISE EXCEPTION 'Já existe credencial vigente. Consulte --list-access e revogue antes de substituir.';
        END IF;
        expires := (through_day+1)::timestamptz;
        INSERT INTO rumo.report_credentials(id,organization_id,account_id,label,valid_from,expires_at)
          VALUES(gen_random_uuid(),target,conta,registration,now(),expires) RETURNING id INTO credencial;
        INSERT INTO rumo.audit_events(organization_id,action,resource_type,resource_id,details)
          VALUES(target,'credential.granted','report_credential',credencial,
                 stamp || jsonb_build_object('current',change || jsonb_build_object('expires',expires)));
    END IF;

    IF operation='revoke-credential' OR (operation='revoke-role' AND requested='cycle_reviewer') THEN
        WITH revoked AS (
            UPDATE rumo.report_credentials c SET revoked_at=clock_timestamp()
              WHERE c.organization_id=target AND c.account_id=conta AND c.revoked_at IS NULL
                AND (c.expires_at IS NULL OR c.expires_at>now())
                AND (operation='revoke-role' OR c.id=credential_id)
              RETURNING c.id,c.expires_at
        )
        INSERT INTO rumo.audit_events(organization_id,action,resource_type,resource_id,details)
          SELECT target,'credential.revoked','report_credential',id,
                 stamp || jsonb_build_object('previous',change || jsonb_build_object('expires',expires_at)) FROM revoked;
        IF operation='revoke-credential' THEN
            IF NOT FOUND THEN
                RAISE EXCEPTION 'Credencial vigente não encontrada nesta conta e organização.';
            END IF;
            credencial := credential_id;
        END IF;
    END IF;
    DELETE FROM rumo.individual_sessions WHERE account_id=conta;
    RETURN NEXT;
END $$;

SELECT * FROM pg_temp.manage_access(:'operation', :'issuer', :'subject', :'company', :'org'::uuid, :'name', :'email',
                                    :'role', :'reason', :'label', NULLIF(:'valid_through','')::date, NULLIF(:'credential','')::uuid);
COMMIT;

-- Retain foreign keys used by signed documents and the audit history. Remove
-- only the identities created by the legacy demo, never an OIDC identity.
CREATE TEMP TABLE retired_demo ON COMMIT DROP AS
    SELECT id,person_id FROM rumo.accounts WHERE identity_issuer='rumo-local-demo';

UPDATE rumo.access_grants SET revoked_at=greatest(granted_at,now())
WHERE revoked_at IS NULL AND account_id IN (SELECT id FROM retired_demo);

UPDATE rumo.account_invitations SET state='revoked',decided_at=now(),mail_state='cancelled'
WHERE state='pending' AND (issuer='rumo-local-demo' OR author_id IN (SELECT id FROM retired_demo));

-- The account_session_invalidation trigger also removes these accounts' sessions.
UPDATE rumo.accounts SET disabled_at=coalesce(disabled_at,now()),
    identity_issuer='retired',identity_subject=id::text
WHERE id IN (SELECT id FROM retired_demo);

UPDATE rumo.people SET archived_at=coalesce(archived_at,now()), email=NULL, name='Cadastro fictício removido'
WHERE id IN (SELECT person_id FROM retired_demo);

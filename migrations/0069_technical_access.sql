-- A empresa decide sobre cada pedido. Não cria uma permissão geral de administração.
CREATE TABLE rumo.technical_access_requests (
    id uuid PRIMARY KEY,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    requester_grant uuid NOT NULL REFERENCES rumo.access_grants(id),
    scope text NOT NULL CHECK (scope IN ('plano','evidencias','fiscal')),
    reason text NOT NULL CHECK (length(trim(reason)) BETWEEN 1 AND 500),
    requested_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    decision text CHECK (decision IN ('approved','rejected')),
    decided_at timestamptz,
    decided_by uuid REFERENCES rumo.accounts(id),
    cycle_id uuid,
    expires_at timestamptz,
    revoked_at timestamptz,
    revoked_by uuid REFERENCES rumo.accounts(id),
    FOREIGN KEY(organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id),
    CHECK ((decision IS NULL)=(decided_by IS NULL) AND (decision IS NULL)=(decided_at IS NULL)),
    CHECK ((decision IS NOT DISTINCT FROM 'approved')=(cycle_id IS NOT NULL) AND (cycle_id IS NULL)=(expires_at IS NULL)),
    CHECK (expires_at>decided_at AND expires_at<=decided_at+interval '30 days'),
    CHECK ((revoked_at IS NULL)=(revoked_by IS NULL) AND (revoked_at IS NULL OR cycle_id IS NOT NULL))
);
CREATE INDEX technical_access_company ON rumo.technical_access_requests(organization_id,requested_at DESC);
CREATE VIEW rumo.current_technical_access AS
SELECT t.*,g.account_id AS requester,p.name AS person,a.identity_issuer AS issuer,
    CASE WHEN t.revoked_at IS NOT NULL THEN 'revoked'
        WHEN t.decision='rejected' THEN 'rejected'
        WHEN g.revoked_at IS NOT NULL OR g.expires_at<=statement_timestamp()
            OR a.disabled_at IS NOT NULL OR p.archived_at IS NOT NULL OR home.archived_at IS NOT NULL
            OR EXISTS(SELECT FROM rumo.portfolio_assignments pa WHERE pa.client_id=t.organization_id
                AND (pa.revoked_at IS NULL OR pa.granted_at>=t.requested_at)) THEN 'revoked'
        WHEN COALESCE(t.expires_at,t.requested_at+interval '30 days')<=statement_timestamp() THEN 'expired'
        ELSE COALESCE(t.decision,'pending') END AS state
FROM rumo.technical_access_requests t
JOIN rumo.access_grants g ON g.id=t.requester_grant AND g.role_code='rumo_admin'
JOIN rumo.organizations home ON home.id=g.organization_id AND home.kind='rumo'
JOIN rumo.accounts a ON a.id=g.account_id JOIN rumo.people p ON p.id=a.person_id;

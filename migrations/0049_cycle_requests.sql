ALTER TABLE rumo.portfolio_assignments ADD UNIQUE(client_id,id);
CREATE TABLE rumo.cycle_requests (
    id uuid PRIMARY KEY,
    client_id uuid NOT NULL REFERENCES rumo.organizations(id),
    assignment_id uuid,
    requested_by uuid NOT NULL REFERENCES rumo.accounts(id),
    requested_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    state text NOT NULL DEFAULT 'requested' CHECK(state IN ('requested','received','withdrawn')),
    decided_by uuid REFERENCES rumo.accounts(id),
    decided_at timestamptz,
    FOREIGN KEY(client_id,assignment_id) REFERENCES rumo.portfolio_assignments(client_id,id),
    CHECK((state='requested')=(decided_by IS NULL) AND (decided_by IS NULL)=(decided_at IS NULL))
);
CREATE INDEX cycle_requests_client ON rumo.cycle_requests(client_id,requested_at DESC);

-- Central staff receive only the partner's commercial identity for indirect requests.
CREATE VIEW rumo.current_cycle_requests AS
SELECT r.*,o.name AS client_name,a.partner_id,p.name AS partner_name
FROM rumo.cycle_requests r JOIN rumo.organizations o ON o.id=r.client_id AND o.archived_at IS NULL
LEFT JOIN rumo.portfolio_assignments a ON a.id=r.assignment_id AND a.client_id=r.client_id AND a.revoked_at IS NULL
LEFT JOIN rumo.organizations p ON p.id=a.partner_id AND p.archived_at IS NULL
WHERE (r.assignment_id IS NULL AND NOT EXISTS(SELECT FROM rumo.portfolio_assignments x WHERE x.client_id=r.client_id AND x.revoked_at IS NULL))
    OR p.id IS NOT NULL;

CREATE VIEW rumo.cycle_notice_targets AS
SELECT 'ciclo90'::text AS category,t.organization_id,t.client_id,t.source,t.people,t.message FROM rumo.reevaluation_notice_targets t
UNION ALL
SELECT 'novociclo',h.id,r.client_id,r.id::text,
    ARRAY(SELECT DISTINCT who.id FROM rumo.people who JOIN rumo.accounts a ON a.person_id=who.id JOIN rumo.access_grants g ON g.account_id=a.id AND g.organization_id=h.id
        WHERE who.organization_id=h.id AND who.archived_at IS NULL AND a.disabled_at IS NULL AND g.revoked_at IS NULL
          AND (g.expires_at IS NULL OR g.expires_at>statement_timestamp())
          AND ((h.kind='rumo' AND g.role_code IN ('rumo_admin','commercial','finance')) OR (h.kind='partner' AND g.role_code='partner_admin')
              OR (h.kind='partner' AND g.role_code='partner_consultant' AND EXISTS(SELECT FROM rumo.current_portfolio_seats s
                WHERE s.assignment_id=r.assignment_id AND s.account_id=a.id AND s.access_mode IN ('read','edit'))))),
    'Pedido de novo ciclo · '||CASE WHEN h.kind='rumo' THEN COALESCE(r.partner_name,r.client_name) ELSE r.client_name END||' · protocolo '||r.id||'.'
FROM rumo.current_cycle_requests r JOIN rumo.organizations h ON (h.kind='rumo' OR h.id=r.partner_id) AND h.archived_at IS NULL
WHERE r.state IN ('requested','received') AND rumo.contract_access(r.client_id) IN ('active','warning');

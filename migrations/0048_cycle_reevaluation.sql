CREATE TABLE rumo.cycle_reevaluations (
    cycle_id uuid NOT NULL,
    organization_id uuid NOT NULL,
    revision integer NOT NULL CHECK(revision>0),
    due_date date,
    reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 600),
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(cycle_id,revision),
    FOREIGN KEY(organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);
CREATE VIEW rumo.current_reevaluations AS
SELECT DISTINCT ON(cycle_id) * FROM rumo.cycle_reevaluations ORDER BY cycle_id,revision DESC;

-- Recipients and current contracts are rechecked when preparing and delivering the reminder.
CREATE VIEW rumo.reevaluation_notice_targets AS
WITH dates AS (
    SELECT r.organization_id AS client_id,r.cycle_id,r.revision,r.due_date,c.name AS cycle_name,o.name AS company_name
    FROM rumo.current_reevaluations r JOIN rumo.cycles c ON c.id=r.cycle_id JOIN rumo.organizations o ON o.id=r.organization_id
    WHERE c.mode='official' AND c.status='closed' AND o.archived_at IS NULL AND rumo.contract_access(r.organization_id) IN ('active','warning')
        AND r.due_date BETWEEN (statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date
        AND (statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date+90
), targets AS (
    SELECT d.*,d.client_id AS organization_id,ARRAY[]::uuid[] AS people FROM dates d
    UNION ALL
    SELECT d.*,p.id,ARRAY(SELECT DISTINCT who.id FROM rumo.people who JOIN rumo.accounts acc ON acc.person_id=who.id
        JOIN rumo.access_grants g ON g.account_id=acc.id AND g.organization_id=p.id
        WHERE who.organization_id=p.id AND who.archived_at IS NULL AND acc.disabled_at IS NULL
          AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at>statement_timestamp())
          AND (g.role_code='partner_admin' OR (g.role_code='partner_consultant' AND EXISTS(SELECT FROM rumo.current_portfolio_seats s
                WHERE s.assignment_id=a.id AND s.account_id=acc.id AND s.access_mode IN ('read','edit')))))
    FROM dates d JOIN rumo.portfolio_assignments a ON a.client_id=d.client_id AND a.revoked_at IS NULL
    JOIN rumo.organizations p ON p.id=a.partner_id AND p.archived_at IS NULL
)
SELECT t.organization_id,t.client_id,t.cycle_id,t.cycle_id||':'||t.due_date AS source,t.people,
    'Reavaliação de '||t.company_name||' · '||t.cycle_name||' prevista para '||to_char(t.due_date,'DD/MM/YYYY')||'.' AS message
FROM targets t;

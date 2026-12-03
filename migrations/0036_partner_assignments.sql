CREATE TABLE rumo.portfolio_seats (
    assignment_id uuid NOT NULL REFERENCES rumo.portfolio_assignments(id),
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    revision integer NOT NULL CHECK(revision>0),
    access_mode text NOT NULL CHECK(access_mode IN ('directory','read','edit','revoked')),
    actor_id uuid REFERENCES rumo.accounts(id),
    reason text NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(assignment_id,account_id,revision)
);
-- Existing partner accounts retain their earlier directory access on current relationships.
INSERT INTO rumo.portfolio_seats(assignment_id,account_id,revision,access_mode,reason)
SELECT DISTINCT p.id,g.account_id,1,'directory','Preservação do acesso cadastral preexistente.'
FROM rumo.portfolio_assignments p JOIN rumo.access_grants g ON g.organization_id=p.partner_id
WHERE p.revoked_at IS NULL AND g.role_code='partner_consultant' AND g.revoked_at IS NULL
AND (g.expires_at IS NULL OR g.expires_at>statement_timestamp());
CREATE VIEW rumo.current_portfolio_seats AS
SELECT DISTINCT ON(assignment_id,account_id) * FROM rumo.portfolio_seats ORDER BY assignment_id,account_id,revision DESC;

CREATE TABLE rumo.portfolio_brand_history (
    assignment_id uuid NOT NULL REFERENCES rumo.portfolio_assignments(id),
    revision integer NOT NULL CHECK(revision>0),
    white_label boolean NOT NULL,
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    reason text NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(assignment_id,revision)
);

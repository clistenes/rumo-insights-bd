CREATE TABLE rumo.cycle_monitors (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    granted_by uuid NOT NULL REFERENCES rumo.accounts(id),
    granted_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    revoked_by uuid REFERENCES rumo.accounts(id),
    revoked_at timestamptz,
    CHECK ((revoked_at IS NULL) = (revoked_by IS NULL)),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id)
);
CREATE UNIQUE INDEX cycle_monitors_current ON rumo.cycle_monitors (cycle_id, account_id)
    WHERE revoked_at IS NULL;

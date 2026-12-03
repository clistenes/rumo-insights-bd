CREATE TABLE rumo.plan_members (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    administer boolean NOT NULL,
    PRIMARY KEY (cycle_id,account_id),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);

-- Assignment and project access are independent reasons for access. Revoking
-- either takes effect on the next operation unless another reason still exists.
CREATE VIEW rumo.plan_account_access AS
SELECT organization_id,cycle_id,account_id,bool_or(administer) AS administer FROM (
    SELECT organization_id,cycle_id,account_id,administer FROM rumo.plan_members
    UNION ALL
    SELECT l.organization_id,l.cycle_id,unnest(e.responsible_ids),false
    FROM rumo.prevention_cycle_executions l JOIN rumo.current_executions e USING(organization_id,measure_id,execution_id)
) active GROUP BY organization_id,cycle_id,account_id;

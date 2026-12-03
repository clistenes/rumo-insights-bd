CREATE TABLE rumo.commercial_plans (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    label text NOT NULL CHECK (length(btrim(label)) BETWEEN 1 AND 150),
    created_by uuid REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE UNIQUE INDEX commercial_plan_names ON rumo.commercial_plans(lower(btrim(label)));

CREATE TABLE rumo.capacity_contracts (
    id uuid PRIMARY KEY,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    reference text NOT NULL CHECK (length(btrim(reference)) BETWEEN 1 AND 150),
    basis text NOT NULL CHECK (basis IN ('per_opening','headcount')),
    created_by uuid NOT NULL REFERENCES rumo.accounts(id),
    UNIQUE (organization_id,reference),
    UNIQUE (organization_id,id)
);
CREATE TABLE rumo.capacity_terms (
    contract_id uuid NOT NULL REFERENCES rumo.capacity_contracts(id),
    revision integer NOT NULL CHECK (revision > 0),
    plan_id uuid NOT NULL REFERENCES rumo.commercial_plans(id),
    starts_on date NOT NULL,
    ends_on date NOT NULL CHECK (ends_on >= starts_on),
    eligible_limit integer NOT NULL CHECK (eligible_limit > 0),
    registered integer NOT NULL CHECK (registered >= 0),
    overage text NOT NULL CHECK (overage IN ('prepurchase','authorized','upgrade')),
    reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 1000),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (contract_id,revision)
);
CREATE TABLE rumo.capacity_entries (
    organization_id uuid NOT NULL,
    cycle_id uuid PRIMARY KEY,
    contract_id uuid NOT NULL,
    revision integer NOT NULL,
    eligible integer NOT NULL CHECK (eligible > 0),
    debited integer NOT NULL CHECK (debited >= 0),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY (organization_id,contract_id) REFERENCES rumo.capacity_contracts(organization_id,id),
    FOREIGN KEY (contract_id,revision) REFERENCES rumo.capacity_terms(contract_id,revision)
);
CREATE INDEX capacity_entries_contract ON rumo.capacity_entries(contract_id);
CREATE TABLE rumo.capacity_alerts (
    contract_id uuid NOT NULL,
    revision integer NOT NULL,
    eligible_limit integer NOT NULL CHECK (eligible_limit > 0),
    threshold integer NOT NULL CHECK (threshold IN (80,90,100)),
    eligible_used bigint NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (contract_id,eligible_limit,threshold),
    FOREIGN KEY (contract_id,revision) REFERENCES rumo.capacity_terms(contract_id,revision)
);
CREATE VIEW rumo.current_capacity_terms AS
SELECT DISTINCT ON (contract_id) * FROM rumo.capacity_terms ORDER BY contract_id,revision DESC;

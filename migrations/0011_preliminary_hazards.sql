CREATE TABLE rumo.preliminary_hazards (
    cycle_id uuid NOT NULL,
    organization_id uuid NOT NULL,
    id uuid NOT NULL,
    location_activity text NOT NULL CHECK (length(btrim(location_activity)) BETWEEN 1 AND 2000),
    observation text NOT NULL CHECK (length(btrim(observation)) BETWEEN 1 AND 2000),
    source text NOT NULL CHECK (length(btrim(source)) BETWEEN 1 AND 2000),
    immediate_response text NOT NULL CHECK (length(btrim(immediate_response)) BETWEEN 1 AND 2000),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (cycle_id,id),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);
ALTER TABLE rumo.inventory_entries ADD COLUMN preliminary_id uuid,
    ADD FOREIGN KEY (cycle_id,preliminary_id) REFERENCES rumo.preliminary_hazards(cycle_id,id);

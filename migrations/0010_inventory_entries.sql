CREATE TABLE rumo.inventory_entries (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL REFERENCES rumo.cycle_assessments(cycle_id),
    sector_id uuid,
    hazard text NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    characterization jsonb NOT NULL CHECK (jsonb_typeof(characterization)='object'),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY (organization_id,cycle_id,sector_id) REFERENCES rumo.cycle_sectors(organization_id,cycle_id,sector_id),
    UNIQUE NULLS NOT DISTINCT (cycle_id,sector_id,hazard,revision)
);

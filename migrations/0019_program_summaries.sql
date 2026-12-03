ALTER TABLE rumo.journeys ADD COLUMN coordinator text NOT NULL DEFAULT '',
    ADD COLUMN coordination_revision integer NOT NULL DEFAULT 0 CHECK (coordination_revision>=0);
CREATE TABLE rumo.program_summaries (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL REFERENCES rumo.journeys(cycle_id),
    id uuid NOT NULL,
    generated_by uuid NOT NULL REFERENCES rumo.accounts(id),
    generated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    projection jsonb NOT NULL CHECK (jsonb_typeof(projection)='object'),
    pdf bytea NOT NULL CHECK (octet_length(pdf)>0),
    PRIMARY KEY (cycle_id,id),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);

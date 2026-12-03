CREATE TABLE rumo.journeys (
    cycle_id uuid PRIMARY KEY,
    organization_id uuid NOT NULL,
    version text NOT NULL,
    stages jsonb NOT NULL CHECK (jsonb_typeof(stages)='array'),
    started_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    started_by uuid NOT NULL REFERENCES rumo.accounts(id),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);
CREATE TABLE rumo.journey_updates (
    cycle_id uuid NOT NULL REFERENCES rumo.journeys(cycle_id),
    activity text NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    status text NOT NULL CHECK (status IN ('pending','underway','completed','inapplicable')),
    responsible text NOT NULL DEFAULT '',
    due_date date,
    started_on date,
    finished_on date,
    note text NOT NULL DEFAULT '',
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    saved_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (cycle_id,activity,revision),
    CHECK (finished_on IS NULL OR (started_on IS NOT NULL AND started_on<=finished_on)),
    CHECK ((status='completed')=(finished_on IS NOT NULL)),
    CHECK (status<>'inapplicable' OR btrim(note)<>'')
);

CREATE TABLE rumo.prevention_measures (
    organization_id uuid NOT NULL,
    id uuid NOT NULL,
    origin_cycle_id uuid NOT NULL,
    preliminary_id uuid,
    recommendation jsonb,
    library_version text,
    created_by uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (organization_id,id),
    CHECK ((recommendation IS NULL)=(library_version IS NULL)),
    FOREIGN KEY (organization_id,origin_cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY (origin_cycle_id,preliminary_id) REFERENCES rumo.preliminary_hazards(cycle_id,id)
);
CREATE TABLE rumo.prevention_cycle_measures (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    linked_by uuid NOT NULL REFERENCES rumo.accounts(id),
    linked_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (organization_id,cycle_id,measure_id),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY (organization_id,measure_id) REFERENCES rumo.prevention_measures(organization_id,id)
);
CREATE TABLE rumo.prevention_decisions (
    organization_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    recorded_cycle_id uuid NOT NULL,
    decision text NOT NULL CHECK (decision IN ('accept','adapt','replace','create','defer','decline')),
    title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 1000),
    justification text NOT NULL DEFAULT '',
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (organization_id,measure_id,revision),
    FOREIGN KEY (organization_id,recorded_cycle_id,measure_id) REFERENCES rumo.prevention_cycle_measures(organization_id,cycle_id,measure_id)
);

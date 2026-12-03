CREATE TABLE rumo.measure_targets (
    organization_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    revision integer NOT NULL CHECK(revision>0),
    indicator text NOT NULL CHECK(btrim(indicator)<>''),
    baseline text NOT NULL CHECK(btrim(baseline)<>''),
    target text NOT NULL CHECK(btrim(target)<>''),
    due date NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(organization_id,measure_id,revision),
    FOREIGN KEY(organization_id,cycle_id,measure_id) REFERENCES rumo.prevention_cycle_measures(organization_id,cycle_id,measure_id)
);
CREATE TABLE rumo.measure_observations (
    organization_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    id uuid NOT NULL,
    target_revision integer NOT NULL,
    observed date NOT NULL,
    quantitative text NOT NULL,
    qualitative text NOT NULL,
    participation text NOT NULL CHECK(btrim(participation)<>''),
    evidence_name text,
    evidence bytea CHECK(octet_length(evidence) BETWEEN 1 AND 4194304),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(organization_id,measure_id,id),
    FOREIGN KEY(organization_id,measure_id,target_revision) REFERENCES rumo.measure_targets(organization_id,measure_id,revision),
    FOREIGN KEY(organization_id,cycle_id,measure_id) REFERENCES rumo.prevention_cycle_measures(organization_id,cycle_id,measure_id),
    CHECK (btrim(quantitative)<>'' OR btrim(qualitative)<>''),
    CHECK ((evidence_name IS NULL)=(evidence IS NULL))
);
CREATE TABLE rumo.measure_effect_reviews (
    organization_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    observation_id uuid NOT NULL,
    revision integer NOT NULL CHECK(revision>0),
    outcome text NOT NULL CHECK(outcome IN ('effective','partial','ineffective','insufficient')),
    rationale text NOT NULL CHECK(btrim(rationale)<>''),
    cycle_id uuid NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(organization_id,measure_id,observation_id,revision),
    FOREIGN KEY(organization_id,measure_id,observation_id) REFERENCES rumo.measure_observations(organization_id,measure_id,id),
    FOREIGN KEY(organization_id,cycle_id,measure_id) REFERENCES rumo.prevention_cycle_measures(organization_id,cycle_id,measure_id)
);

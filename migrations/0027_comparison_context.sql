CREATE TABLE rumo.comparison_reviews (
    organization_id uuid NOT NULL,
    baseline_id uuid NOT NULL,
    followup_id uuid NOT NULL,
    revision integer NOT NULL CHECK(revision>0),
    compatible boolean NOT NULL,
    rationale text NOT NULL CHECK(btrim(rationale)<>''),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(organization_id,baseline_id,followup_id,revision),
    CHECK (baseline_id<>followup_id),
    FOREIGN KEY(organization_id,baseline_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY(organization_id,followup_id) REFERENCES rumo.cycles(organization_id,id)
);

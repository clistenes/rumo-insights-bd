CREATE TABLE rumo.library_contributions (
    id uuid PRIMARY KEY,
    public_id uuid UNIQUE NOT NULL DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    source_content jsonb NOT NULL CHECK(jsonb_typeof(source_content)='object'),
    reuse_terms text NOT NULL,
    representative_id uuid NOT NULL REFERENCES rumo.accounts(id),
    authorized_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY(organization_id,measure_id) REFERENCES rumo.prevention_measures(organization_id,id)
);
CREATE INDEX library_contributions_by_company ON rumo.library_contributions(organization_id,authorized_at);
CREATE TABLE rumo.library_contribution_revisions (
    contribution_id uuid NOT NULL REFERENCES rumo.library_contributions(id),
    revision integer NOT NULL CHECK(revision>0),
    state text NOT NULL CHECK(state IN ('offered','prepared','authorized','published','withdrawn','removal_requested','removed','declined')),
    candidate jsonb CHECK(jsonb_typeof(candidate)='object'),
    material_change boolean NOT NULL DEFAULT false,
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(contribution_id,revision)
);

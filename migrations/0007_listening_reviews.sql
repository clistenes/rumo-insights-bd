-- Each revision contains only the technical synthesis approved for this scope.
-- Original survey text stays in rumo_survey.
CREATE TABLE rumo.listening_reviews (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL REFERENCES rumo.cycle_assessments(cycle_id),
    sector_id uuid,
    theme text NOT NULL CHECK (btrim(theme) <> ''),
    revision integer NOT NULL CHECK (revision > 0),
    synthesis text NOT NULL CHECK (length(btrim(synthesis)) BETWEEN 1 AND 2000),
    sources text[] NOT NULL CHECK (cardinality(sources) > 0),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    released_at timestamptz,
    released_by uuid REFERENCES rumo.accounts(id),
    CHECK ((released_at IS NULL) = (released_by IS NULL)),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id),
    FOREIGN KEY (organization_id, cycle_id, sector_id) REFERENCES rumo.cycle_sectors(organization_id, cycle_id, sector_id),
    UNIQUE NULLS NOT DISTINCT (cycle_id, sector_id, theme, revision)
);

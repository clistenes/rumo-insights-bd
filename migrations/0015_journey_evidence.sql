CREATE TABLE rumo.journey_evidence (
    cycle_id uuid NOT NULL REFERENCES rumo.journeys(cycle_id),
    id uuid NOT NULL,
    name text NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 200),
    content bytea NOT NULL CHECK (octet_length(content) BETWEEN 1 AND 4194304),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    uploaded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (cycle_id,id)
);
CREATE TABLE rumo.journey_evidence_links (
    cycle_id uuid NOT NULL,
    evidence_id uuid NOT NULL,
    activity text NOT NULL,
    linked_by uuid NOT NULL REFERENCES rumo.accounts(id),
    linked_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (cycle_id,activity,evidence_id),
    FOREIGN KEY (cycle_id,evidence_id) REFERENCES rumo.journey_evidence(cycle_id,id)
);
CREATE INDEX journey_evidence_by_file ON rumo.journey_evidence_links(cycle_id,evidence_id);

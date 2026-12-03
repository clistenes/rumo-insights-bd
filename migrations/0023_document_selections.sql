CREATE TABLE rumo.document_selections (
    cycle_id uuid NOT NULL,
    organization_id uuid NOT NULL,
    revision integer NOT NULL CHECK (revision > 0),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (cycle_id, revision),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id)
);

CREATE TABLE rumo.document_selection_items (
    cycle_id uuid NOT NULL,
    revision integer NOT NULL,
    document_id uuid NOT NULL,
    allow_download boolean NOT NULL,
    PRIMARY KEY (cycle_id, revision, document_id),
    FOREIGN KEY (cycle_id, revision) REFERENCES rumo.document_selections(cycle_id, revision),
    FOREIGN KEY (cycle_id, document_id) REFERENCES rumo.cycle_documents(cycle_id, id)
);

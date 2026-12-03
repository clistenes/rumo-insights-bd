CREATE TABLE rumo.document_release_dependencies (
    cycle_id uuid NOT NULL,
    document_id uuid NOT NULL,
    release_id uuid NOT NULL REFERENCES rumo.cycle_releases(id),
    PRIMARY KEY(cycle_id,document_id,release_id),
    FOREIGN KEY(cycle_id,document_id) REFERENCES rumo.cycle_documents(cycle_id,id)
);
CREATE TABLE rumo.document_sources (
    cycle_id uuid NOT NULL,
    document_id uuid NOT NULL,
    source_id uuid NOT NULL,
    PRIMARY KEY(cycle_id,document_id,source_id),
    CHECK(document_id<>source_id),
    FOREIGN KEY(cycle_id,document_id) REFERENCES rumo.cycle_documents(cycle_id,id),
    FOREIGN KEY(cycle_id,source_id) REFERENCES rumo.cycle_documents(cycle_id,id)
);

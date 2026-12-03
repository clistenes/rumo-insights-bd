CREATE TABLE rumo.document_pathways (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    pathway text NOT NULL CHECK (pathway IN ('pgr','dispensa')),
    grounds text NOT NULL CHECK (pathway<>'dispensa' OR length(btrim(grounds))>0),
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(cycle_id,revision),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);
CREATE TABLE rumo.cycle_documents (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    id uuid NOT NULL,
    kind text NOT NULL,
    version integer NOT NULL CHECK (version>0),
    title text NOT NULL,
    pathway_revision integer NOT NULL,
    release_id uuid REFERENCES rumo.cycle_releases(id),
    projection jsonb NOT NULL CHECK (jsonb_typeof(projection)='object'),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(cycle_id,id),
    UNIQUE(cycle_id,kind,version),
    FOREIGN KEY(organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY(cycle_id,pathway_revision) REFERENCES rumo.document_pathways(cycle_id,revision)
);
CREATE TABLE rumo.document_originals (
    cycle_id uuid NOT NULL,
    document_id uuid NOT NULL,
    format text NOT NULL,
    name text NOT NULL,
    media_type text NOT NULL,
    content bytea NOT NULL CHECK(octet_length(content)>0),
    sha256 text GENERATED ALWAYS AS (encode(sha256(content),'hex')) STORED,
    PRIMARY KEY(cycle_id,document_id,format),
    FOREIGN KEY(cycle_id,document_id) REFERENCES rumo.cycle_documents(cycle_id,id)
);

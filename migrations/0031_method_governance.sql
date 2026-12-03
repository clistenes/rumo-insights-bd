CREATE TABLE rumo.method_proposals (
    id uuid PRIMARY KEY,
    name text NOT NULL CHECK(btrim(name)<>''),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TABLE rumo.method_source_files (
    proposal_id uuid NOT NULL REFERENCES rumo.method_proposals(id),
    kind text NOT NULL CHECK(kind IN ('questionnaire','manual')),
    name text NOT NULL,
    content bytea NOT NULL CHECK(octet_length(content) BETWEEN 1 AND 4194304),
    sha256 text GENERATED ALWAYS AS (encode(sha256(content),'hex')) STORED,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(proposal_id,kind)
);
CREATE TABLE rumo.method_revisions (
    proposal_id uuid NOT NULL REFERENCES rumo.method_proposals(id),
    revision integer NOT NULL CHECK(revision>0),
    state text NOT NULL CHECK(state IN ('draft','reviewed','published')),
    definition jsonb NOT NULL CHECK(jsonb_typeof(definition)='object'),
    rights text NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    published_version uuid UNIQUE REFERENCES rumo.instrument_versions(id),
    PRIMARY KEY(proposal_id,revision),
    CHECK((state='published')=(published_version IS NOT NULL))
);

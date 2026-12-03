CREATE TABLE rumo.native_method_packages (
    digest text PRIMARY KEY,
    archive bytea NOT NULL,
    CHECK(digest=encode(sha256(archive),'hex'))
);

CREATE TABLE rumo.native_method_editions (
    id uuid PRIMARY KEY,
    issuer text NOT NULL,
    package_digest text NOT NULL REFERENCES rumo.native_method_packages(digest),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    rights text NOT NULL CHECK(length(btrim(rights)) BETWEEN 1 AND 2000),
    manual_name text NOT NULL,
    manual bytea NOT NULL CHECK(octet_length(manual) BETWEEN 1 AND 4194304),
    submitted_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    reviewer_id uuid REFERENCES rumo.accounts(id),
    reviewed_at timestamptz,
    review_note text,
    evidence_name text,
    evidence bytea CHECK(octet_length(evidence) BETWEEN 1 AND 4194304),
    published_by uuid REFERENCES rumo.accounts(id),
    published_at timestamptz,
    published_version uuid UNIQUE REFERENCES rumo.instrument_versions(id),
    CHECK(reviewer_id IS DISTINCT FROM author_id),
    CHECK((reviewer_id IS NULL AND reviewed_at IS NULL AND review_note IS NULL AND evidence_name IS NULL AND evidence IS NULL)
       OR (reviewer_id IS NOT NULL AND reviewed_at IS NOT NULL AND review_note IS NOT NULL AND length(btrim(review_note)) BETWEEN 1 AND 2000 AND evidence_name IS NOT NULL AND evidence IS NOT NULL)),
    CHECK((published_version IS NULL AND published_by IS NULL AND published_at IS NULL)
       OR (published_version IS NOT NULL AND published_by IS NOT NULL AND published_at IS NOT NULL AND reviewer_id IS NOT NULL))
);
CREATE INDEX native_method_editions_issuer ON rumo.native_method_editions(issuer,submitted_at);

-- Each original belongs to one reviewed pair and one set of released source versions.
CREATE TABLE rumo.comparison_reports (
    organization_id uuid NOT NULL,
    baseline_id uuid NOT NULL,
    followup_id uuid NOT NULL,
    review_revision integer NOT NULL,
    id uuid NOT NULL,
    version integer NOT NULL CHECK(version>0),
    source_digest text NOT NULL CHECK(length(source_digest)=64),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    generated_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    edit jsonb NOT NULL CHECK(jsonb_typeof(edit)='object'),
    snapshot jsonb NOT NULL CHECK(jsonb_typeof(snapshot)='object'),
    docx bytea NOT NULL CHECK(octet_length(docx)>0),
    pdf bytea NOT NULL CHECK(octet_length(pdf)>0),
    pptx bytea NOT NULL CHECK(octet_length(pptx)>0),
    PRIMARY KEY(organization_id,baseline_id,followup_id,id),
    UNIQUE(organization_id,baseline_id,followup_id,version),
    FOREIGN KEY(organization_id,baseline_id,followup_id,review_revision)
        REFERENCES rumo.comparison_reviews(organization_id,baseline_id,followup_id,revision)
);

-- Reports have their own editorial workflow and can precede a PGR decision.
ALTER TABLE rumo.cycle_documents ALTER COLUMN pathway_revision DROP NOT NULL;
ALTER TABLE rumo.cycle_documents ADD CHECK (
    pathway_revision IS NOT NULL OR kind IN ('executive_report','technical_report','feedback')
);

CREATE TABLE rumo.report_credentials (
    id uuid PRIMARY KEY,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    label text NOT NULL CHECK (length(btrim(label)) > 0),
    valid_from timestamptz NOT NULL,
    expires_at timestamptz CHECK (expires_at > valid_from),
    revoked_at timestamptz,
    UNIQUE (organization_id,account_id,id)
);

CREATE TABLE rumo.report_revisions (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    kind text NOT NULL CHECK (kind IN ('executive_report','technical_report')),
    revision integer NOT NULL CHECK (revision > 0),
    version integer NOT NULL CHECK (version > 0),
    state text NOT NULL CHECK (state IN ('draft','review','approved','signed')),
    narrative jsonb NOT NULL CHECK (jsonb_typeof(narrative)='object'),
    snapshot jsonb NOT NULL CHECK (jsonb_typeof(snapshot)='object'),
    release_ids uuid[] NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    credential_id uuid,
    document_id uuid,
    PRIMARY KEY(cycle_id,kind,revision),
    FOREIGN KEY(organization_id, cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY(organization_id,author_id,credential_id) REFERENCES rumo.report_credentials(organization_id,account_id,id),
    FOREIGN KEY(cycle_id,document_id) REFERENCES rumo.cycle_documents(cycle_id,id),
    CHECK ((state='signed')=(credential_id IS NOT NULL)),
    CHECK ((state='signed')=(document_id IS NOT NULL))
);
CREATE UNIQUE INDEX signed_report_versions ON rumo.report_revisions (cycle_id,kind,version) WHERE state='signed';

CREATE TABLE rumo.report_publications (
    cycle_id uuid NOT NULL,
    document_id uuid NOT NULL,
    revision integer NOT NULL CHECK (revision > 0),
    published boolean NOT NULL,
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(cycle_id,document_id,revision),
    FOREIGN KEY(cycle_id,document_id) REFERENCES rumo.cycle_documents(cycle_id,id)
);

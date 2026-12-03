CREATE TABLE rumo.portability_previews (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    manifest_sha256 text NOT NULL CHECK (manifest_sha256 ~ '^[a-f0-9]{64}$'),
    expires_at timestamptz NOT NULL DEFAULT statement_timestamp() + interval '15 minutes',
    committed_at timestamptz,
    inserted integer CHECK(inserted>=0),
    skipped integer CHECK(skipped>=0),
    CHECK ((committed_at IS NULL)=(inserted IS NULL) AND (inserted IS NULL)=(skipped IS NULL)),
    UNIQUE(organization_id,id)
);

CREATE TABLE rumo.restored_cycles (
    organization_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    source_cycle_id uuid NOT NULL,
    preview_id uuid NOT NULL,
    snapshot jsonb NOT NULL CHECK(jsonb_typeof(snapshot)='object'),
    UNIQUE(organization_id,source_cycle_id),
    UNIQUE(organization_id,id),
    FOREIGN KEY(organization_id,preview_id) REFERENCES rumo.portability_previews(organization_id,id)
);

CREATE TABLE rumo.restored_originals (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL,
    restored_cycle_id uuid NOT NULL,
    entry text NOT NULL,
    name text NOT NULL,
    sha256 text NOT NULL,
    content bytea NOT NULL,
    UNIQUE(restored_cycle_id,entry),
    FOREIGN KEY(organization_id,restored_cycle_id) REFERENCES rumo.restored_cycles(organization_id,id),
    CHECK(sha256=encode(sha256(content),'hex'))
);

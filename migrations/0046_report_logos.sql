CREATE TABLE rumo.report_logos (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    revision integer NOT NULL CHECK (revision > 0),
    png bytea CHECK (octet_length(png) BETWEEN 1 AND 524288),
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    UNIQUE (organization_id,revision)
);

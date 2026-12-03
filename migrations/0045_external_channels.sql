CREATE TABLE rumo.channel_entitlements (
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    revision integer NOT NULL CHECK(revision>0),
    assignment_id uuid REFERENCES rumo.portfolio_assignments(id),
    enabled boolean NOT NULL,
    starts_on date NOT NULL,
    ends_on date NOT NULL CHECK(ends_on>=starts_on),
    reference text NOT NULL CHECK(length(btrim(reference)) BETWEEN 1 AND 200),
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(organization_id,revision)
);
CREATE TABLE rumo.external_channels (
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    revision integer NOT NULL CHECK(revision>0),
    entitlement_revision integer NOT NULL,
    enabled boolean NOT NULL,
    label text NOT NULL,
    service text NOT NULL CHECK(service IN ('company','provider')),
    url text NOT NULL CHECK(length(url)<=2000),
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(organization_id,revision),
    FOREIGN KEY(organization_id,entitlement_revision) REFERENCES rumo.channel_entitlements(organization_id,revision)
);
CREATE VIEW rumo.current_channel_entitlements AS
SELECT e.*, (enabled AND (statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date BETWEEN starts_on AND ends_on AND
    CASE WHEN assignment_id IS NULL THEN NOT EXISTS(SELECT FROM rumo.portfolio_assignments a WHERE a.client_id=e.organization_id AND a.revoked_at IS NULL)
    ELSE EXISTS(SELECT FROM rumo.portfolio_assignments a WHERE a.id=e.assignment_id AND a.client_id=e.organization_id AND a.revoked_at IS NULL) END) AS available
FROM (SELECT DISTINCT ON(organization_id) * FROM rumo.channel_entitlements ORDER BY organization_id,revision DESC) e;

CREATE FUNCTION rumo.external_channel(company uuid) RETURNS jsonb LANGUAGE sql STABLE AS $$
    SELECT jsonb_build_object('label',v.label,'url',v.url,'service',v.service)
    FROM rumo.current_channel_entitlements e JOIN LATERAL (
        SELECT c.* FROM rumo.external_channels c WHERE c.organization_id=e.organization_id ORDER BY c.revision DESC LIMIT 1
    ) v ON v.entitlement_revision=e.revision
    WHERE e.organization_id=company AND e.available AND v.enabled;
$$;

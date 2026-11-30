CREATE SCHEMA rumo;
CREATE SCHEMA rumo_survey;
REVOKE ALL ON SCHEMA rumo, rumo_survey FROM PUBLIC;
REVOKE ALL ON SCHEMA rumo_meta FROM PUBLIC;

CREATE TABLE rumo.organizations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    kind text NOT NULL CHECK (kind IN ('rumo', 'partner', 'client')),
    name text NOT NULL CHECK (btrim(name) <> ''),
    document_number text,
    archived_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE rumo.portfolio_assignments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    partner_id uuid NOT NULL REFERENCES rumo.organizations(id),
    client_id uuid NOT NULL REFERENCES rumo.organizations(id),
    white_label boolean NOT NULL DEFAULT false,
    granted_at timestamptz NOT NULL DEFAULT now(),
    revoked_at timestamptz,
    CHECK (partner_id <> client_id),
    CHECK (revoked_at >= granted_at)
);

CREATE UNIQUE INDEX portfolio_assignments_active_pair
    ON rumo.portfolio_assignments (partner_id, client_id) WHERE revoked_at IS NULL;

CREATE TABLE rumo.people (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    name text NOT NULL CHECK (btrim(name) <> ''),
    email text CHECK (btrim(email) <> ''),
    archived_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX people_organization_email
    ON rumo.people (organization_id, lower(btrim(email))) WHERE email IS NOT NULL;

CREATE TABLE rumo.accounts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    person_id uuid NOT NULL UNIQUE REFERENCES rumo.people(id),
    identity_issuer text NOT NULL CHECK (btrim(identity_issuer) <> ''),
    identity_subject text NOT NULL CHECK (btrim(identity_subject) <> ''),
    disabled_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (identity_issuer, identity_subject)
);

CREATE TABLE rumo.access_grants (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    role_code text NOT NULL CHECK (btrim(role_code) <> ''),
    granted_by uuid REFERENCES rumo.accounts(id),
    justification text,
    granted_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz,
    revoked_at timestamptz,
    CHECK (expires_at > granted_at),
    CHECK (revoked_at >= granted_at)
);

CREATE INDEX access_grants_active_account
    ON rumo.access_grants (account_id, organization_id) WHERE revoked_at IS NULL;

CREATE TABLE rumo.units (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    name text NOT NULL CHECK (btrim(name) <> ''),
    archived_at timestamptz,
    UNIQUE (organization_id, id)
);

CREATE TABLE rumo.sectors (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    unit_id uuid,
    name text NOT NULL CHECK (btrim(name) <> ''),
    archived_at timestamptz,
    UNIQUE (organization_id, id),
    FOREIGN KEY (organization_id, unit_id) REFERENCES rumo.units(organization_id, id)
);

CREATE TABLE rumo.job_functions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    name text NOT NULL CHECK (btrim(name) <> ''),
    archived_at timestamptz
);

CREATE INDEX job_functions_organization ON rumo.job_functions (organization_id);

CREATE TABLE rumo.instruments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    code text NOT NULL UNIQUE CHECK (btrim(code) <> ''),
    name text NOT NULL CHECK (btrim(name) <> '')
);

CREATE TABLE rumo.instrument_versions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    instrument_id uuid NOT NULL REFERENCES rumo.instruments(id),
    version text NOT NULL CHECK (btrim(version) <> ''),
    definition jsonb NOT NULL CHECK (jsonb_typeof(definition) = 'object'),
    published_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (instrument_id, version)
);

CREATE TABLE rumo.cycles (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    instrument_version_id uuid NOT NULL REFERENCES rumo.instrument_versions(id),
    name text NOT NULL CHECK (btrim(name) <> ''),
    purpose text,
    mode text NOT NULL DEFAULT 'official' CHECK (mode IN ('official', 'test')),
    status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'scheduled', 'open', 'suspended', 'closed')),
    matrix_size smallint NOT NULL CHECK (matrix_size IN (4, 5)),
    eligible_count integer CHECK (eligible_count >= 0),
    settings jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(settings) = 'object'),
    scope_snapshot jsonb CHECK (jsonb_typeof(scope_snapshot) = 'object'),
    scheduled_start_at timestamptz,
    response_deadline_at timestamptz,
    opened_at timestamptz,
    closed_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (organization_id, id),
    CHECK (response_deadline_at > scheduled_start_at),
    CHECK (closed_at IS NULL OR (opened_at IS NOT NULL AND closed_at >= opened_at)),
    CHECK ((status = 'closed') = (closed_at IS NOT NULL))
);

CREATE TABLE rumo.cycle_sectors (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    sector_id uuid NOT NULL,
    eligible_count integer CHECK (eligible_count >= 0),
    PRIMARY KEY (organization_id, cycle_id, sector_id),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id),
    FOREIGN KEY (organization_id, sector_id) REFERENCES rumo.sectors(organization_id, id)
);

CREATE TABLE rumo.cycle_events (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    event_type text NOT NULL CHECK (btrim(event_type) <> ''),
    actor_id uuid REFERENCES rumo.accounts(id),
    occurred_at timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id)
);

CREATE INDEX cycle_events_timeline ON rumo.cycle_events (organization_id, cycle_id, occurred_at);

CREATE TABLE rumo.cycle_releases (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    kind text NOT NULL CHECK (kind IN ('survey_results', 'risk_matrix')),
    released_by uuid NOT NULL REFERENCES rumo.accounts(id),
    released_at timestamptz NOT NULL DEFAULT now(),
    revoked_at timestamptz,
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id),
    CHECK (revoked_at >= released_at)
);

CREATE UNIQUE INDEX cycle_releases_active_kind
    ON rumo.cycle_releases (organization_id, cycle_id, kind) WHERE revoked_at IS NULL;

CREATE TABLE rumo_survey.invites (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    sector_id uuid,
    token_digest bytea NOT NULL UNIQUE CHECK (octet_length(token_digest) = 32),
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id),
    FOREIGN KEY (organization_id, cycle_id, sector_id)
        REFERENCES rumo.cycle_sectors(organization_id, cycle_id, sector_id),
    CHECK (expires_at > created_at),
    CHECK (revoked_at >= created_at)
);

CREATE INDEX invites_cycle ON rumo_survey.invites (organization_id, cycle_id);

-- A submission is independent of an invite token, person or administrative account.
-- Closed answers retain option positions for the scoring exclusion check.
CREATE TABLE rumo_survey.submissions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    sector_id uuid,
    submission_key uuid NOT NULL,
    closed_answers jsonb NOT NULL CHECK (jsonb_typeof(closed_answers) = 'object'),
    optional_answers jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(optional_answers) = 'object'),
    scoring_eligible boolean NOT NULL,
    submitted_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (organization_id, cycle_id, submission_key),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id),
    FOREIGN KEY (organization_id, cycle_id, sector_id)
        REFERENCES rumo.cycle_sectors(organization_id, cycle_id, sector_id)
);

CREATE INDEX submissions_cycle_sector ON rumo_survey.submissions (organization_id, cycle_id, sector_id);

CREATE TABLE rumo.audit_events (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    actor_id uuid REFERENCES rumo.accounts(id),
    action text NOT NULL CHECK (btrim(action) <> ''),
    resource_type text NOT NULL CHECK (btrim(resource_type) <> ''),
    resource_id uuid,
    details jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(details) = 'object'),
    occurred_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX audit_events_timeline ON rumo.audit_events (organization_id, occurred_at DESC);

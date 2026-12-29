-- O cadastro publicado é versionado. Cada administradora guarda seu próprio rascunho.
CREATE TABLE rumo.company_profiles (
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    revision integer NOT NULL CHECK (revision>0),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    record jsonb NOT NULL CHECK (jsonb_typeof(record)='object'),
    PRIMARY KEY (organization_id,revision)
);

CREATE TABLE rumo.company_profile_drafts (
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    base_revision integer NOT NULL CHECK (base_revision>=0),
    revision integer NOT NULL CHECK (revision>0),
    record jsonb CHECK (jsonb_typeof(record)='object'),
    PRIMARY KEY (organization_id,author_id)
);

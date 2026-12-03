CREATE TABLE rumo.portfolio_transfers (
    id uuid PRIMARY KEY,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    previous_assignments uuid[] NOT NULL,
    destination uuid REFERENCES rumo.organizations(id),
    white_label boolean NOT NULL,
    basis text NOT NULL CHECK(length(btrim(basis)) BETWEEN 1 AND 2000),
    file_name text NOT NULL,
    authorization_file bytea NOT NULL CHECK(octet_length(authorization_file) BETWEEN 1 AND 4194304),
    sha256 text GENERATED ALWAYS AS (encode(sha256(authorization_file),'hex')) STORED,
    requested_by uuid NOT NULL REFERENCES rumo.accounts(id),
    requested_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','cancelled','declined','completed')),
    decided_by uuid REFERENCES rumo.accounts(id),
    decided_at timestamptz,
    decision_reason text,
    new_assignment uuid REFERENCES rumo.portfolio_assignments(id),
    CHECK (destination IS NOT NULL OR NOT white_label),
    CHECK ((status='pending')=(decided_by IS NULL) AND (decided_by IS NULL)=(decided_at IS NULL)),
    CHECK ((decided_at IS NULL)=(decision_reason IS NULL)),
    CHECK (status<>'completed' OR requested_by<>decided_by),
    CHECK ((status='completed' AND destination IS NOT NULL)=(new_assignment IS NOT NULL))
);
CREATE UNIQUE INDEX one_pending_portfolio_transfer ON rumo.portfolio_transfers(organization_id) WHERE status='pending';
CREATE INDEX transfers_for_destination ON rumo.portfolio_transfers(destination,requested_at);

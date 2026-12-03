CREATE TABLE rumo.document_invitations (
    id uuid PRIMARY KEY,
    cycle_id uuid NOT NULL,
    revision integer NOT NULL,
    recipient text NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    expires_at timestamptz NOT NULL CHECK (expires_at > created_at),
    revoked_at timestamptz,
    code_hash bytea,
    code_sent_at timestamptz,
    attempts integer NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    FOREIGN KEY (cycle_id, revision) REFERENCES rumo.document_selections(cycle_id, revision)
);
CREATE INDEX document_invitations_cycle ON rumo.document_invitations(cycle_id,created_at);
CREATE TABLE rumo.document_guest_sessions (
    token_hash bytea PRIMARY KEY,
    invite_id uuid NOT NULL REFERENCES rumo.document_invitations(id),
    expires_at timestamptz NOT NULL
);
CREATE INDEX document_guest_sessions_invite ON rumo.document_guest_sessions(invite_id);

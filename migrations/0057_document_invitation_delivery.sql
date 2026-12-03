ALTER TABLE rumo.document_invitations
    ADD COLUMN issuer text,
    ADD COLUMN mail_state text CHECK (mail_state IN ('queued','delivered','cancelled')),
    ADD COLUMN delivery_attempts integer NOT NULL DEFAULT 0 CHECK (delivery_attempts >= 0),
    ADD COLUMN retry_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    ADD CHECK ((issuer IS NULL) = (mail_state IS NULL));

CREATE INDEX document_invitations_pending_mail ON rumo.document_invitations(issuer,retry_at,id)
    WHERE mail_state='queued';

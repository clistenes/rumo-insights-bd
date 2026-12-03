CREATE TABLE rumo.login_challenges (
    state_hash bytea PRIMARY KEY CHECK(octet_length(state_hash)=32),
    browser_hash bytea NOT NULL CHECK(octet_length(browser_hash)=32),
    nonce text NOT NULL,
    verifier text NOT NULL,
    expires_at timestamptz NOT NULL DEFAULT (statement_timestamp()+interval '5 minutes')
);
CREATE INDEX login_challenges_expire ON rumo.login_challenges(expires_at);
CREATE TABLE rumo.individual_sessions (
    token_hash bytea PRIMARY KEY CHECK(octet_length(token_hash)=32),
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    issuer text NOT NULL,
    subject text NOT NULL,
    mfa boolean NOT NULL,
    created_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    last_seen timestamptz NOT NULL DEFAULT statement_timestamp(),
    expires_at timestamptz NOT NULL DEFAULT (statement_timestamp()+interval '8 hours')
);
CREATE INDEX individual_sessions_account ON rumo.individual_sessions(account_id);
CREATE INDEX individual_sessions_expiration ON rumo.individual_sessions(expires_at);

CREATE FUNCTION rumo.invalidate_account_sessions() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.identity_issuer,NEW.identity_subject,NEW.disabled_at) IS DISTINCT FROM (OLD.identity_issuer,OLD.identity_subject,OLD.disabled_at) THEN
        DELETE FROM rumo.individual_sessions WHERE account_id=NEW.id;
    END IF;
    RETURN NEW;
END
$$;
CREATE TRIGGER account_session_invalidation AFTER UPDATE OF identity_issuer,identity_subject,disabled_at ON rumo.accounts
    FOR EACH ROW EXECUTE FUNCTION rumo.invalidate_account_sessions();

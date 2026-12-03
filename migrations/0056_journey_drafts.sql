CREATE TABLE rumo.journey_activity_drafts (
    cycle_id uuid NOT NULL REFERENCES rumo.journeys(cycle_id),
    activity text NOT NULL,
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    revision integer NOT NULL CHECK(revision > 0),
    last_action text NOT NULL CHECK(last_action IN ('save','discard','publish')),
    request_hash bytea NOT NULL CHECK(octet_length(request_hash)=32),
    fields jsonb,
    modified_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(cycle_id,activity,account_id),
    CHECK ((last_action='save')=(fields IS NOT NULL)),
    CHECK (fields IS NULL OR jsonb_typeof(fields)='object')
);

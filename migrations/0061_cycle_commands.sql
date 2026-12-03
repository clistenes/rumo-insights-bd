CREATE TABLE rumo.cycle_commands (
    cycle_id uuid NOT NULL REFERENCES rumo.cycles(id),
    id uuid NOT NULL,
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    request_hash bytea NOT NULL CHECK(octet_length(request_hash)=32),
    result_cycle uuid NOT NULL REFERENCES rumo.cycles(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(cycle_id,id)
);

CREATE TABLE rumo.individual_journey_visits (
    session_hash bytea NOT NULL REFERENCES rumo.individual_sessions(token_hash) ON DELETE CASCADE,
    cycle_id uuid NOT NULL REFERENCES rumo.cycles(id),
    event_ids bigint[] NOT NULL CHECK (cardinality(event_ids) <= 3),
    PRIMARY KEY (session_hash,cycle_id)
);

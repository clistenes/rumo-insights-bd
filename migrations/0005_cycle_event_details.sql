ALTER TABLE rumo.cycle_events ADD COLUMN details jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(details) = 'object');

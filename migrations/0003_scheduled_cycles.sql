CREATE INDEX cycles_scheduled_start ON rumo.cycles (scheduled_start_at, id)
    WHERE status = 'scheduled' AND mode = 'official';

-- A company may describe an experience before linking it to a measure in its Plan.
ALTER TABLE rumo.library_contributions ALTER COLUMN measure_id DROP NOT NULL;

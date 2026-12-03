ALTER TABLE rumo.listening_reviews
    ADD COLUMN basis text NOT NULL DEFAULT 'survey' CHECK (basis IN ('survey','fieldwork')),
    ADD COLUMN fieldwork_version bigint,
    ADD CHECK ((basis='fieldwork')=(fieldwork_version IS NOT NULL)),
    ADD CHECK (fieldwork_version IS NULL OR (fieldwork_version>0 AND sector_id IS NULL)),
    DROP CONSTRAINT listening_reviews_cycle_id_sector_id_theme_revision_key,
    ADD UNIQUE NULLS NOT DISTINCT (cycle_id,basis,sector_id,theme,revision);

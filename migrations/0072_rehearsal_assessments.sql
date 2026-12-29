-- Rehearsals cannot be released, signed or attached to the official dossier.
CREATE TABLE rumo.rehearsal_assessments (
    organization_id uuid NOT NULL,
    cycle_id uuid PRIMARY KEY,
    result jsonb NOT NULL CHECK (jsonb_typeof(result)='object'),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id)
);

-- Discard only the previous native rehearsals linked to this preparation.
-- Keep their cycle/event history. The application does not need DELETE on
-- survey submissions. A failed opening rolls back the cleanup as well.
CREATE FUNCTION rumo.discard_previous_rehearsals() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    previous_id uuid;
BEGIN
    IF NOT EXISTS (SELECT FROM rumo.native_method_editions e WHERE e.published_version=NEW.instrument_version_id) THEN
        RETURN NEW;
    END IF;
    FOR previous_id IN
        SELECT t.id FROM rumo.cycles t
        WHERE t.organization_id=NEW.organization_id AND t.mode='test' AND t.id<>NEW.id
          AND t.test_for_cycle_id=CASE WHEN NEW.mode='official' THEN NEW.id ELSE NEW.test_for_cycle_id END
        ORDER BY t.id FOR UPDATE
    LOOP
        DELETE FROM rumo_survey.submissions WHERE organization_id=NEW.organization_id AND cycle_id=previous_id;
        DELETE FROM rumo.rehearsal_assessments WHERE organization_id=NEW.organization_id AND cycle_id=previous_id;
    END LOOP;
    RETURN NEW;
END $$;

REVOKE ALL ON FUNCTION rumo.discard_previous_rehearsals() FROM PUBLIC;
CREATE TRIGGER discard_previous_rehearsals AFTER UPDATE OF status ON rumo.cycles
    FOR EACH ROW WHEN (NEW.status='open' AND OLD.status IN ('draft','scheduled'))
    EXECUTE FUNCTION rumo.discard_previous_rehearsals();

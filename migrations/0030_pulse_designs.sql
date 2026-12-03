CREATE TABLE rumo.pulse_question_versions (
    question_id uuid NOT NULL,
    revision integer NOT NULL CHECK(revision>0),
    owner_id uuid REFERENCES rumo.organizations(id),
    source text NOT NULL CHECK(source IN ('official','company')),
    prompt text NOT NULL CHECK(length(btrim(prompt))>0),
    options jsonb NOT NULL CHECK(jsonb_typeof(options)='array'),
    reference text NOT NULL CHECK(length(btrim(reference))>0),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    reviewed_by uuid REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(question_id,revision),
    CHECK ((source='official')=(owner_id IS NULL))
);
CREATE TABLE rumo.pulse_designs (
    id uuid NOT NULL,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    revision integer NOT NULL CHECK(revision>0),
    title text NOT NULL,
    scope_type text NOT NULL CHECK(scope_type IN ('company','units','sectors','exposed_groups','intervention_groups')),
    scope_snapshot jsonb NOT NULL CHECK(jsonb_typeof(scope_snapshot)='object'),
    frequency text NOT NULL CHECK(frequency IN ('once','recurring')),
    interval_days integer CHECK(interval_days>0),
    measure_id uuid,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(organization_id,id,revision),
    FOREIGN KEY(organization_id,measure_id) REFERENCES rumo.prevention_measures(organization_id,id),
    CHECK ((frequency='once')=(interval_days IS NULL))
);
CREATE TABLE rumo.pulse_design_questions (
    organization_id uuid NOT NULL,
    design_id uuid NOT NULL,
    design_revision integer NOT NULL,
    position integer NOT NULL CHECK(position>0),
    question_id uuid NOT NULL,
    question_revision integer NOT NULL,
    PRIMARY KEY(organization_id,design_id,design_revision,position),
    UNIQUE(organization_id,design_id,design_revision,question_id),
    FOREIGN KEY(organization_id,design_id,design_revision) REFERENCES rumo.pulse_designs(organization_id,id,revision),
    FOREIGN KEY(question_id,question_revision) REFERENCES rumo.pulse_question_versions(question_id,revision)
);
CREATE FUNCTION rumo.check_pulse_question_scope() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS(SELECT FROM rumo.pulse_question_versions q WHERE q.question_id=NEW.question_id AND q.revision=NEW.question_revision
        AND q.reviewed_by IS NOT NULL AND (q.source='official' OR q.owner_id=NEW.organization_id)) THEN
        RAISE EXCEPTION 'A pergunta precisa de revisão e disponibilidade para a empresa.' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER pulse_question_scope BEFORE INSERT OR UPDATE ON rumo.pulse_design_questions
    FOR EACH ROW EXECUTE FUNCTION rumo.check_pulse_question_scope();

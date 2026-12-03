CREATE TABLE rumo.cycle_assessments (
    organization_id uuid NOT NULL,
    cycle_id uuid PRIMARY KEY,
    method_version text NOT NULL,
    calculated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    -- Only aggregates already checked for disclosure go into this snapshot.
    result jsonb NOT NULL CHECK (jsonb_typeof(result) = 'object'),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id)
);

CREATE TABLE rumo.report_actions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL REFERENCES rumo.cycle_assessments(cycle_id),
    report_type text NOT NULL CHECK (report_type IN ('D20','D21','D22','D23')),
    sector_id uuid,
    scope_name text NOT NULL,
    generated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    due_at timestamptz NOT NULL,
    responsible text,
    measure text,
    completed_at timestamptz,
    completed_by uuid REFERENCES rumo.accounts(id),
    evidence_name text,
    evidence bytea,
    CHECK ((completed_at IS NULL) = (completed_by IS NULL)),
    CHECK ((completed_at IS NULL) = (evidence IS NULL)),
    CHECK (completed_at IS NULL OR (responsible IS NOT NULL AND measure IS NOT NULL AND
        evidence_name IS NOT NULL AND octet_length(evidence)>0)),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id),
    FOREIGN KEY (organization_id,cycle_id,sector_id) REFERENCES rumo.cycle_sectors(organization_id,cycle_id,sector_id),
    UNIQUE NULLS NOT DISTINCT (cycle_id, report_type, sector_id)
);

ALTER TABLE rumo.report_actions ADD COLUMN revision integer NOT NULL DEFAULT 1 CHECK (revision>0);

CREATE TABLE rumo.risk_reviews (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cycle_id uuid NOT NULL REFERENCES rumo.cycle_assessments(cycle_id),
    sector_id uuid,
    hazard text NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    level text NOT NULL CHECK (level IN ('Baixo','Moderado','Alto','Crítico')),
    source text NOT NULL,
    justification text NOT NULL,
    evidence_ref text NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE NULLS NOT DISTINCT (cycle_id,sector_id,hazard,revision)
);

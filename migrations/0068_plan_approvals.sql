-- Suspensão e cancelamento podem ocorrer antes do início. Não modificar versões anteriores.
ALTER TABLE rumo.execution_updates DROP CONSTRAINT execution_updates_status_check,
    ADD CONSTRAINT execution_updates_status_check CHECK (status IN ('planned','underway','completed','suspended','cancelled')),
    ADD COLUMN reason text NOT NULL DEFAULT '' CHECK (length(reason)<=2000),
    ADD COLUMN resources text NOT NULL DEFAULT '' CHECK (length(resources)<=2000);
DO $$
DECLARE old_rule name;
BEGIN
    SELECT conname INTO STRICT old_rule FROM pg_constraint
      WHERE conrelid='rumo.execution_updates'::regclass AND contype='c'
      AND pg_get_constraintdef(oid) LIKE '%actual_start IS NOT NULL%';
    EXECUTE format('ALTER TABLE rumo.execution_updates DROP CONSTRAINT %I',old_rule);
END $$;
ALTER TABLE rumo.execution_updates ADD CONSTRAINT execution_updates_started
    CHECK (status NOT IN ('underway','completed') OR actual_start IS NOT NULL);

-- O mesmo critério de atraso alimenta os totais e os detalhes das execuções.
CREATE OR REPLACE VIEW rumo.current_executions AS
SELECT DISTINCT ON (organization_id,measure_id,execution_id)
    organization_id,measure_id,execution_id,revision,status,planned_start,due_date,actual_start,actual_finish,
    responsible_ids,proof_name,author_id,updated_at,reason,resources,
    status IN ('planned','underway') AND due_date<(statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date AS overdue
FROM rumo.execution_updates ORDER BY organization_id,measure_id,execution_id,revision DESC;

CREATE OR REPLACE VIEW rumo.plan_summaries AS
SELECT c.organization_id,c.id AS cycle_id,
    m.count+r.count AS measures,e.count+r.count AS executions,e.done+r.done AS completed,
    e.late+r.late AS overdue,e.missing+r.count-r.done AS pending_proof
FROM rumo.cycles c
CROSS JOIN LATERAL (SELECT count(*) FROM rumo.prevention_cycle_measures m
    WHERE m.organization_id=c.organization_id AND m.cycle_id=c.id) m
CROSS JOIN LATERAL (SELECT count(*),count(*) FILTER(WHERE u.status='completed') AS done,
    count(*) FILTER(WHERE u.overdue) AS late,
    count(*) FILTER(WHERE u.status='completed' AND u.proof_name IS NULL) AS missing
    FROM rumo.prevention_cycle_executions l JOIN rumo.current_executions u USING(organization_id,measure_id,execution_id)
    WHERE l.organization_id=c.organization_id AND l.cycle_id=c.id) e
CROSS JOIN LATERAL (SELECT count(*),count(completed_at) AS done,
    count(*) FILTER(WHERE completed_at IS NULL AND due_at<statement_timestamp()) AS late
    FROM rumo.report_actions WHERE organization_id=c.organization_id AND cycle_id=c.id) r
WHERE c.mode='official';

-- Cada vínculo registra a decisão que o criou. O levantamento original permanece preservado.
CREATE TABLE rumo.prevention_hazard_links (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    preliminary_id uuid NOT NULL,
    decision_revision integer NOT NULL,
    PRIMARY KEY (organization_id,cycle_id,measure_id,preliminary_id),
    FOREIGN KEY (organization_id,cycle_id,measure_id) REFERENCES rumo.prevention_cycle_measures(organization_id,cycle_id,measure_id),
    FOREIGN KEY (cycle_id,preliminary_id) REFERENCES rumo.preliminary_hazards(cycle_id,id),
    FOREIGN KEY (organization_id,measure_id,decision_revision) REFERENCES rumo.prevention_decisions(organization_id,measure_id,revision)
);
INSERT INTO rumo.prevention_hazard_links(organization_id,cycle_id,measure_id,preliminary_id,decision_revision)
    SELECT m.organization_id,m.origin_cycle_id,m.id,m.preliminary_id,d.revision
    FROM rumo.prevention_measures m JOIN rumo.prevention_decisions d
    ON d.organization_id=m.organization_id AND d.measure_id=m.id AND d.revision=1
    WHERE m.preliminary_id IS NOT NULL;

-- Uma proposta em revisão só passa a representar uma decisão efetiva após o aceite da empresa.
CREATE TABLE rumo.plan_opinions (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    reviewer_kind text NOT NULL CHECK (reviewer_kind IN ('partner','technical')),
    stage text NOT NULL CHECK (stage IN ('recommend','submit','support','oppose','approve','reject')),
    title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 1000),
    rationale text NOT NULL CHECK (length(btrim(rationale)) BETWEEN 1 AND 2000),
    hazards uuid[] NOT NULL DEFAULT '{}',
    decision_revision integer,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (organization_id,measure_id,revision),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY (organization_id,measure_id,decision_revision) REFERENCES rumo.prevention_decisions(organization_id,measure_id,revision),
    CHECK ((stage='approve')=(decision_revision IS NOT NULL))
);
CREATE INDEX plan_opinions_cycle_idx ON rumo.plan_opinions (organization_id,cycle_id,measure_id,revision DESC);

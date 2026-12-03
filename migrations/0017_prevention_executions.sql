CREATE TABLE rumo.plan_settings (
    organization_id uuid NOT NULL,
    cycle_id uuid PRIMARY KEY,
    mode text NOT NULL CHECK (mode IN ('restricted','general')),
    revision integer NOT NULL CHECK (revision>0),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);
CREATE TABLE rumo.prevention_executions (
    organization_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    id uuid NOT NULL,
    origin_cycle_id uuid NOT NULL,
    sector_id uuid,
    scope_name text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (organization_id,measure_id,id),
    FOREIGN KEY (organization_id,origin_cycle_id,measure_id) REFERENCES rumo.prevention_cycle_measures(organization_id,cycle_id,measure_id),
    FOREIGN KEY (organization_id,sector_id) REFERENCES rumo.sectors(organization_id,id)
);
CREATE TABLE rumo.prevention_cycle_executions (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    execution_id uuid NOT NULL,
    PRIMARY KEY (organization_id,cycle_id,measure_id,execution_id),
    FOREIGN KEY (organization_id,cycle_id,measure_id) REFERENCES rumo.prevention_cycle_measures(organization_id,cycle_id,measure_id),
    FOREIGN KEY (organization_id,measure_id,execution_id) REFERENCES rumo.prevention_executions(organization_id,measure_id,id)
);
CREATE TABLE rumo.execution_updates (
    organization_id uuid NOT NULL,
    measure_id uuid NOT NULL,
    execution_id uuid NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    cycle_id uuid NOT NULL,
    status text NOT NULL CHECK (status IN ('planned','underway','completed')),
    planned_start date,
    due_date date NOT NULL,
    actual_start date,
    actual_finish date,
    responsible_ids uuid[] NOT NULL,
    proof_name text,
    proof bytea CHECK (octet_length(proof) BETWEEN 1 AND 4194304),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    updated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    CHECK ((proof_name IS NULL)=(proof IS NULL)),
    CHECK (planned_start IS NULL OR planned_start<=due_date),
    CHECK ((status='completed')=(actual_finish IS NOT NULL)),
    CHECK (status='planned' OR actual_start IS NOT NULL),
    CHECK (actual_finish IS NULL OR actual_finish>=actual_start),
    PRIMARY KEY (organization_id,measure_id,execution_id,revision),
    FOREIGN KEY (organization_id,cycle_id,measure_id,execution_id) REFERENCES rumo.prevention_cycle_executions(organization_id,cycle_id,measure_id,execution_id)
);
CREATE VIEW rumo.current_executions AS
SELECT DISTINCT ON (organization_id,measure_id,execution_id)
    organization_id,measure_id,execution_id,revision,status,planned_start,due_date,actual_start,actual_finish,
    responsible_ids,proof_name,author_id,updated_at
FROM rumo.execution_updates ORDER BY organization_id,measure_id,execution_id,revision DESC;

CREATE VIEW rumo.plan_summaries AS
SELECT c.organization_id,c.id AS cycle_id,
    m.count+r.count AS measures,e.count+r.count AS executions,e.done+r.done AS completed,
    e.late+r.late AS overdue,e.missing+r.count-r.done AS pending_proof
FROM rumo.cycles c
CROSS JOIN LATERAL (SELECT count(*) FROM rumo.prevention_cycle_measures m
    WHERE m.organization_id=c.organization_id AND m.cycle_id=c.id) m
CROSS JOIN LATERAL (SELECT count(*),count(*) FILTER(WHERE u.status='completed') AS done,
    count(*) FILTER(WHERE u.status<>'completed' AND u.due_date<(statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date) AS late,
    count(*) FILTER(WHERE u.status='completed' AND u.proof_name IS NULL) AS missing
    FROM rumo.prevention_cycle_executions l JOIN rumo.current_executions u USING(organization_id,measure_id,execution_id)
    WHERE l.organization_id=c.organization_id AND l.cycle_id=c.id) e
CROSS JOIN LATERAL (SELECT count(*),count(completed_at) AS done,
    count(*) FILTER(WHERE completed_at IS NULL AND due_at<statement_timestamp()) AS late
    FROM rumo.report_actions WHERE organization_id=c.organization_id AND cycle_id=c.id) r
WHERE c.mode='official';

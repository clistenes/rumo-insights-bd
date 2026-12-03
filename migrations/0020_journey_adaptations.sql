ALTER TABLE rumo.journeys ADD COLUMN custom_stages jsonb CHECK (jsonb_typeof(custom_stages)='array'),
    ADD COLUMN structure_revision integer NOT NULL DEFAULT 0 CHECK (structure_revision>=0);

CREATE TABLE rumo.journey_preferences (
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    receive_updates boolean NOT NULL DEFAULT false,
    last_event_id bigint NOT NULL DEFAULT 0,
    last_visit_id uuid,
    last_updates jsonb NOT NULL DEFAULT '[]' CHECK (jsonb_typeof(last_updates)='array'),
    PRIMARY KEY (cycle_id,account_id),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);

CREATE OR REPLACE VIEW rumo.journey_summaries AS
WITH tasks AS (
    SELECT j.cycle_id,a.task->>'id' AS id,a.task->>'name' AS name,
        COALESCE(u.status,'pending') AS status,u.due_date,u.responsible,s.ord AS stage_order,a.ord AS activity_order
    FROM rumo.journeys j CROSS JOIN LATERAL jsonb_array_elements(COALESCE(j.custom_stages,j.stages)) WITH ORDINALITY s(stage,ord)
    CROSS JOIN LATERAL jsonb_array_elements(s.stage->'activities') WITH ORDINALITY a(task,ord)
    LEFT JOIN LATERAL (
        SELECT status,due_date,responsible FROM rumo.journey_updates
        WHERE cycle_id=j.cycle_id AND activity=a.task->>'id' ORDER BY revision DESC LIMIT 1
    ) u ON true
)
SELECT cycle_id,count(*) AS total,count(*) FILTER (WHERE status IN ('completed','inapplicable')) AS done,
    (jsonb_agg(jsonb_build_object('id',id,'name',name,'due',due_date,'responsible',responsible)
        ORDER BY stage_order,activity_order) FILTER (WHERE status NOT IN ('completed','inapplicable')))->0 AS next
FROM tasks GROUP BY cycle_id;

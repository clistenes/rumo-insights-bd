-- Both cycle dashboard and activity workspace read the same ordered next task.
CREATE VIEW rumo.journey_summaries AS
WITH tasks AS (
    SELECT j.cycle_id,a.task->>'id' AS id,a.task->>'name' AS name,
        COALESCE(u.status,'pending') AS status,u.due_date,u.responsible,s.ord AS stage_order,a.ord AS activity_order
    FROM rumo.journeys j CROSS JOIN LATERAL jsonb_array_elements(j.stages) WITH ORDINALITY s(stage,ord)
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

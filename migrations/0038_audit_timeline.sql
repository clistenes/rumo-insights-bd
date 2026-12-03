-- Historical audit values include only recorded changes and immutable adjacent revisions.
CREATE VIEW rumo.audit_timeline AS
SELECT a.organization_id,'account-'||a.id AS event_key,a.occurred_at,a.actor_id,a.action,
       a.resource_type,a.resource_id::text AS resource,
       CASE WHEN a.details ? 'previous' THEN a.details->'previous'
            WHEN a.action='portfolio.revoked' THEN to_jsonb('active'::text) END AS previous_value,
       CASE WHEN a.details ? 'current' THEN a.details->'current'
            WHEN a.action='portfolio.assigned' THEN to_jsonb('active'::text)
            WHEN a.action='portfolio.revoked' THEN to_jsonb('revoked'::text) END AS current_value,
       a.details->>'reason' AS reason
FROM rumo.audit_events a
UNION ALL
SELECT e.organization_id,'cycle-'||e.id,e.occurred_at,e.actor_id,e.event_type,'cycle',e.cycle_id::text,
       CASE WHEN e.details ? 'previousMode' THEN jsonb_build_object('mode',e.details->'previousMode','accounts',e.details->'previousAccounts')
            ELSE COALESCE(e.details->'previous',e.details->'before',e.details->'previousDeadline',e.details->'from') END,
       CASE WHEN e.details ? 'previousMode' THEN jsonb_build_object('mode',e.details->'mode','accounts',e.details->'accounts')
            ELSE COALESCE(e.details->'current',e.details->'after',e.details->'deadline',e.details->'to',e.details->'mode',
                          e.details->'status',e.details->'published',e.details->'revision') END,
       e.details->>'reason'
FROM rumo.cycle_events e
UNION ALL
SELECT c.organization_id,'capacity-'||v.contract_id||'-'||v.revision,v.recorded_at,v.author_id,'capacity.terms_recorded','contract',
       c.reference,
       CASE WHEN old.revision IS NOT NULL THEN jsonb_build_object('revision',old.revision,'eligibleLimit',old.eligible_limit,
           'registered',old.registered,'overage',old.overage,'start',old.starts_on,'end',old.ends_on,'plan',p0.label) END,
       jsonb_build_object('revision',v.revision,'eligibleLimit',v.eligible_limit,'registered',v.registered,
           'overage',v.overage,'start',v.starts_on,'end',v.ends_on,'plan',p1.label),
       v.reason
FROM rumo.capacity_terms v JOIN rumo.capacity_contracts c ON c.id=v.contract_id
JOIN rumo.commercial_plans p1 ON p1.id=v.plan_id
LEFT JOIN rumo.capacity_terms old ON old.contract_id=v.contract_id AND old.revision=v.revision-1
LEFT JOIN rumo.commercial_plans p0 ON p0.id=old.plan_id;
CREATE INDEX audit_actor_date ON rumo.audit_events(organization_id,actor_id,occurred_at DESC);
CREATE INDEX cycle_event_actor_date ON rumo.cycle_events(organization_id,actor_id,occurred_at DESC);

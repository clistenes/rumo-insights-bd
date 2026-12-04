-- Use the recorded source to route operational mail, including old queued deliveries.
CREATE FUNCTION rumo.notice_source_issuer(company uuid, category text, source text)
RETURNS text LANGUAGE sql STABLE AS $$
    SELECT CASE
        WHEN $2='contract' THEN (SELECT a.identity_issuer FROM rumo.contract_access_changes t JOIN rumo.accounts a ON a.id=t.author_id
            WHERE t.organization_id=$1 AND t.revision::text=split_part($3,':',1))
        WHEN $2='novociclo' THEN (SELECT a.identity_issuer FROM rumo.cycle_requests r JOIN rumo.accounts a ON a.id=r.requested_by WHERE r.id::text=$3)
        WHEN $2='ciclo90' THEN (SELECT a.identity_issuer FROM rumo.current_reevaluations r JOIN rumo.accounts a ON a.id=r.actor_id
            WHERE r.cycle_id::text=split_part($3,':',1))
        WHEN $2 IN ('prazo0','prazo15','atraso') THEN (SELECT a.identity_issuer FROM rumo.current_executions u JOIN rumo.accounts a ON a.id=u.author_id
            WHERE u.organization_id=$1 AND u.measure_id::text=split_part($3,':',1) AND u.execution_id::text=split_part($3,':',2))
        WHEN $2='relatorio' THEN (SELECT a.identity_issuer FROM rumo.report_publications r JOIN rumo.accounts a ON a.id=r.actor_id
            JOIN rumo.cycle_documents d ON d.cycle_id=r.cycle_id AND d.id=r.document_id WHERE d.organization_id=$1 AND d.id::text=$3 AND r.published ORDER BY r.revision LIMIT 1)
        WHEN $2 IN ('coleta','critico') THEN (SELECT COALESCE(e.issuer,a.identity_issuer) FROM rumo.cycles c
            LEFT JOIN rumo.native_method_editions e ON e.published_version=c.instrument_version_id
            LEFT JOIN LATERAL (SELECT actor_id FROM rumo.cycle_events ce WHERE ce.cycle_id=c.id AND ce.actor_id IS NOT NULL
                ORDER BY ce.occurred_at,ce.id LIMIT 1) initial ON true
            LEFT JOIN rumo.accounts a ON a.id=initial.actor_id WHERE c.organization_id=$1 AND c.id::text=$3)
    END
$$;

ALTER TABLE rumo.notice_events ADD COLUMN issuer text;
UPDATE rumo.notice_events SET issuer=COALESCE(rumo.notice_source_issuer(organization_id,category,source),'rumo-local-demo');
CREATE INDEX notice_events_issuer ON rumo.notice_events(issuer,id);

-- Older application versions also populate issuer while both versions are in service.
CREATE FUNCTION rumo.notice_event_issuer() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.issuer:=COALESCE(NEW.issuer,rumo.notice_source_issuer(NEW.organization_id,NEW.category,NEW.source),'rumo-local-demo');
    RETURN NEW;
END
$$;
CREATE TRIGGER notice_event_issuer BEFORE INSERT ON rumo.notice_events FOR EACH ROW EXECUTE FUNCTION rumo.notice_event_issuer();
ALTER TABLE rumo.notice_events ALTER COLUMN issuer SET NOT NULL;

-- The commercial directory can precede a customer's first login or first cycle.
-- Keep the original registration visible after people leave or a portfolio moves.
CREATE FUNCTION rumo.organization_in_issuer(company uuid, provider text)
RETURNS boolean LANGUAGE sql STABLE AS $$
    SELECT EXISTS (
        SELECT FROM rumo.accounts a JOIN rumo.people p ON p.id=a.person_id
        WHERE p.organization_id=company AND a.identity_issuer=provider
    ) OR EXISTS (
        SELECT FROM rumo.access_grants g JOIN rumo.accounts a ON a.id=g.account_id
        WHERE g.organization_id=company AND a.identity_issuer=provider
    ) OR EXISTS (
        SELECT FROM rumo.audit_events e JOIN rumo.accounts a ON a.id=e.actor_id
        WHERE e.action='organization.created' AND e.resource_type='organization' AND e.resource_id=company AND a.identity_issuer=provider
    ) OR EXISTS (
        SELECT FROM rumo.portfolio_assignments p JOIN rumo.audit_events e ON e.resource_id=p.id
        JOIN rumo.accounts a ON a.id=e.actor_id
        WHERE p.client_id=company AND e.action='portfolio.client_created' AND e.resource_type='portfolio_assignment'
            AND a.identity_issuer=provider
    ) OR EXISTS (
        SELECT FROM rumo.cycles c JOIN rumo.native_method_editions e ON e.published_version=c.instrument_version_id
        WHERE c.organization_id=company AND e.issuer=provider
    )
$$;

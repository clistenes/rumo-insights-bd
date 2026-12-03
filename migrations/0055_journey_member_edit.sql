-- Evaluate the assignment against the latest access settings for this cycle.
CREATE FUNCTION rumo.journey_member_can_edit(target_cycle uuid, actor uuid, task text)
RETURNS boolean LANGUAGE sql STABLE AS $$
    SELECT EXISTS (
        SELECT FROM rumo.journeys j
        JOIN rumo.access_grants g ON g.organization_id=j.organization_id AND g.account_id=actor AND g.role_code='journey_member'
        JOIN rumo.accounts a ON a.id=g.account_id JOIN rumo.people p ON p.id=a.person_id
        JOIN rumo.organizations home ON home.id=p.organization_id JOIN rumo.organizations client ON client.id=j.organization_id
        WHERE j.cycle_id=target_cycle AND g.revoked_at IS NULL AND (g.expires_at IS NULL OR g.expires_at>statement_timestamp())
            AND a.disabled_at IS NULL AND p.archived_at IS NULL AND home.archived_at IS NULL AND client.archived_at IS NULL
            AND (j.edit_mode='all' OR (j.edit_mode='assigned' AND EXISTS (
                SELECT FROM rumo.journey_assignments d WHERE d.cycle_id=j.cycle_id AND d.account_id=actor AND d.activity=task)))
    )
$$;

CREATE TABLE rumo.contract_access_changes (
    organization_id uuid NOT NULL,
    revision integer NOT NULL CHECK (revision>0),
    contract_id uuid NOT NULL,
    state text NOT NULL CHECK(state IN ('active','arrears','ended')),
    effective_on date NOT NULL,
    export_through date,
    reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(organization_id,revision),
    FOREIGN KEY(organization_id,contract_id) REFERENCES rumo.capacity_contracts(organization_id,id),
    CHECK((state='ended')=(export_through IS NOT NULL)),
    CHECK(export_through>=effective_on+14)
);

CREATE FUNCTION rumo.contract_access_at(company uuid,day date)
RETURNS text LANGUAGE sql STABLE AS $$
    SELECT COALESCE((SELECT CASE
        WHEN state='ended' AND day>export_through THEN 'expired'
        WHEN state='ended' THEN 'export'
        WHEN state='arrears' AND day>=effective_on+15 THEN 'signed_only'
        WHEN state='arrears' AND day>=effective_on+5 THEN 'read_only'
        WHEN state='arrears' THEN 'warning'
        ELSE 'active' END
        FROM rumo.contract_access_changes WHERE organization_id=company AND effective_on<=day
        ORDER BY revision DESC LIMIT 1),'active');
$$;

CREATE FUNCTION rumo.contract_access(company uuid)
RETURNS text LANGUAGE sql STABLE AS $$
    SELECT rumo.contract_access_at(company,(statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date);
$$;

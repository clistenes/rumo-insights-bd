CREATE TABLE rumo.method_brand_terms (
    contracting_party uuid NOT NULL REFERENCES rumo.organizations(id),
    revision integer NOT NULL CHECK(revision>0),
    reference text NOT NULL CHECK(length(btrim(reference)) BETWEEN 1 AND 150),
    starts_on date NOT NULL,
    ends_on date NOT NULL CHECK(ends_on>=starts_on),
    show_rumo boolean NOT NULL,
    show_private boolean NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(contracting_party,revision)
);
CREATE FUNCTION rumo.show_farol(company uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
    WITH today AS (SELECT (statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date AS day),
    parties AS (
        SELECT a.partner_id AS id,a.white_label AS private FROM rumo.portfolio_assignments a WHERE a.client_id=company AND a.revoked_at IS NULL
        UNION ALL SELECT company,false WHERE NOT EXISTS(SELECT FROM rumo.portfolio_assignments a WHERE a.client_id=company AND a.revoked_at IS NULL)
    ) SELECT COALESCE(bool_and(COALESCE(o.archived_at IS NULL AND t.ends_on>=today.day AND
        CASE WHEN p.private THEN t.show_private ELSE t.show_rumo END,false)),false)
        FROM parties p CROSS JOIN today JOIN rumo.organizations o ON o.id=p.id
        LEFT JOIN LATERAL (SELECT * FROM rumo.method_brand_terms t WHERE t.contracting_party=p.id AND t.starts_on<=today.day
            ORDER BY revision DESC LIMIT 1) t ON true
$$;

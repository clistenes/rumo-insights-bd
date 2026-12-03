CREATE FUNCTION rumo.directory_search_key(value text)
RETURNS text LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
    SELECT translate(lower(normalize(btrim(value), NFC)),
        'áàâãäéèêëíìîïóòôõöúùûüçñ','aaaaaeeeeiiiiooooouuuucn')
$$;
CREATE INDEX portfolio_active_clients ON rumo.portfolio_assignments(client_id,partner_id) WHERE revoked_at IS NULL;
CREATE INDEX official_cycle_directory ON rumo.cycles(organization_id,created_at DESC,id DESC) WHERE mode='official';

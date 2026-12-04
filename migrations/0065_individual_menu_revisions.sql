CREATE TABLE rumo.individual_menu_revisions (
    issuer text NOT NULL CHECK (btrim(issuer)<>''),
    revision integer NOT NULL CHECK (revision>0),
    state text NOT NULL CHECK (state IN ('draft','published')),
    rules jsonb NOT NULL CHECK (jsonb_typeof(rules)='object'),
    restored_from integer,
    author_id uuid REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (issuer,revision),
    FOREIGN KEY (issuer,restored_from) REFERENCES rumo.individual_menu_revisions(issuer,revision)
);

-- Preserve the publication that governed an existing installation at upgrade.
INSERT INTO rumo.individual_menu_revisions(issuer,revision,state,rules)
SELECT issuers.identity_issuer,1,'published',publication.rules
FROM (SELECT DISTINCT identity_issuer FROM rumo.accounts WHERE identity_issuer<>'rumo-local-demo') issuers
CROSS JOIN LATERAL (SELECT rules FROM rumo.menu_revisions WHERE state='published' ORDER BY revision DESC LIMIT 1) publication;

-- The individual API binds this session parameter when opening its database connections.
CREATE VIEW rumo.active_menu_revisions AS
SELECT revision,state,rules,restored_from,author_id,recorded_at FROM rumo.menu_revisions
WHERE NULLIF(current_setting('rumo.identity_issuer',true),'') IS NULL
UNION ALL
SELECT revision,state,rules,restored_from,author_id,recorded_at FROM rumo.individual_menu_revisions
WHERE issuer=NULLIF(current_setting('rumo.identity_issuer',true),'');

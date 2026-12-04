-- Keep the immutable edition referenced by cycles and reviews. Number publications
-- independently in each installation, including when two installations publish together.
CREATE TABLE rumo.journey_edition_channels (
    issuer text NOT NULL CHECK(btrim(issuer)<>''),
    revision integer NOT NULL CHECK(revision>1),
    edition_id integer NOT NULL REFERENCES rumo.journey_editions(revision),
    PRIMARY KEY(issuer,revision),
    UNIQUE(issuer,edition_id)
);

-- Before this migration all installations followed one editorial history.
INSERT INTO rumo.journey_edition_channels(issuer,revision,edition_id)
SELECT i.issuer,e.revision,e.revision FROM rumo.journey_editions e
CROSS JOIN (SELECT 'rumo-local-demo' AS issuer UNION SELECT DISTINCT identity_issuer FROM rumo.accounts) i
WHERE e.revision>1;

CREATE VIEW rumo.active_journey_editions AS
WITH installation AS (SELECT COALESCE(NULLIF(current_setting('rumo.identity_issuer',true),''),'rumo-local-demo') AS issuer),
visible AS (
    SELECT 1 AS revision,1 AS edition_id
    UNION ALL SELECT c.revision,c.edition_id FROM rumo.journey_edition_channels c JOIN installation i USING(issuer)
)
SELECT v.revision,v.edition_id,e.kind,e.stage,e.effective_on,
    CASE WHEN a.id IS NULL OR a.identity_issuer=i.issuer THEN e.reference ELSE 'Publicação anterior da instalação' END AS reference,
    CASE WHEN a.id IS NULL OR a.identity_issuer=i.issuer THEN e.reason ELSE 'Orientações vigentes antes da separação das edições.' END AS reason,
    e.overrides,CASE WHEN a.identity_issuer=i.issuer THEN e.author_id END AS author_id,e.published_at
FROM visible v JOIN rumo.journey_editions e ON e.revision=v.edition_id CROSS JOIN installation i LEFT JOIN rumo.accounts a ON a.id=e.author_id;

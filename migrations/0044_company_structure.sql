CREATE TABLE rumo.exposure_groups (
    id uuid PRIMARY KEY,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    name text NOT NULL,
    conditions text NOT NULL CHECK(btrim(conditions)<>''),
    archived_at timestamptz,
    UNIQUE(organization_id,id)
);
CREATE TABLE rumo.exposure_group_sectors (
    organization_id uuid NOT NULL,
    group_id uuid NOT NULL,
    sector_id uuid NOT NULL,
    PRIMARY KEY(group_id,sector_id),
    FOREIGN KEY(organization_id,group_id) REFERENCES rumo.exposure_groups(organization_id,id),
    FOREIGN KEY(organization_id,sector_id) REFERENCES rumo.sectors(organization_id,id)
);
CREATE TABLE rumo.structure_changes (
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    kind text NOT NULL CHECK(kind IN ('unit','sector','job','group')),
    entity_id uuid NOT NULL,
    revision integer NOT NULL CHECK(revision>0),
    record jsonb NOT NULL CHECK(jsonb_typeof(record)='object'),
    actor_id uuid REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(organization_id,kind,entity_id,revision)
);
CREATE VIEW rumo.structure_catalog AS
SELECT x.*,COALESCE(v.revision,0) AS revision,(v.record->>'eligible')::integer AS eligible,
    v.record->>'responsible' AS responsible
FROM (
    SELECT organization_id,id,'unit'::text AS kind,name,archived_at IS NOT NULL AS archived,NULL::uuid AS unit,
        NULL::text AS conditions,ARRAY[]::uuid[] AS sectors FROM rumo.units
    UNION ALL SELECT organization_id,id,'sector',name,archived_at IS NOT NULL,unit_id,NULL,'{}'::uuid[] FROM rumo.sectors
    UNION ALL SELECT organization_id,id,'job',name,archived_at IS NOT NULL,NULL,NULL,'{}'::uuid[] FROM rumo.job_functions
    UNION ALL SELECT organization_id,id,'group',name,archived_at IS NOT NULL,NULL,conditions,
        ARRAY(SELECT sector_id FROM rumo.exposure_group_sectors s WHERE s.group_id=g.id ORDER BY sector_id) FROM rumo.exposure_groups g
) x LEFT JOIN LATERAL (
    SELECT revision,record FROM rumo.structure_changes h WHERE (h.organization_id,h.kind,h.entity_id)=(x.organization_id,x.kind,x.id)
    ORDER BY revision DESC LIMIT 1
) v ON true;

-- Backfill the labels available at deployment, retaining IDs from earlier seeds.
INSERT INTO rumo.structure_changes(organization_id,kind,entity_id,revision,record)
SELECT organization_id,kind,id,1,to_jsonb(s)-'organization_id'-'revision' FROM rumo.structure_catalog s;

CREATE FUNCTION rumo.cycle_structure(target uuid) RETURNS jsonb LANGUAGE sql STABLE AS $$
    SELECT COALESCE(jsonb_agg(to_jsonb(s)-'organization_id'-'responsible' ORDER BY s.kind,s.id),'[]')
    FROM rumo.cycles c JOIN rumo.structure_catalog s ON s.organization_id=c.organization_id
    WHERE c.id=target AND NOT s.archived AND
        (NOT EXISTS(SELECT FROM rumo.cycle_sectors cs WHERE cs.cycle_id=target)
        OR s.kind='job'
        OR s.kind='sector' AND EXISTS(SELECT FROM rumo.cycle_sectors cs WHERE cs.cycle_id=target AND cs.sector_id=s.id)
        OR s.kind='unit' AND EXISTS(SELECT FROM rumo.cycle_sectors cs JOIN rumo.sectors sec ON sec.id=cs.sector_id WHERE cs.cycle_id=target AND sec.unit_id=s.id)
        OR s.kind='group' AND EXISTS(SELECT FROM rumo.cycle_sectors cs WHERE cs.cycle_id=target AND cs.sector_id=ANY(s.sectors)));
$$;

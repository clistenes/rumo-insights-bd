CREATE TABLE rumo.menu_modules (
    code text PRIMARY KEY,
    section text NOT NULL,
    section_order smallint NOT NULL,
    position smallint NOT NULL,
    label text NOT NULL,
    essential boolean NOT NULL,
    parent_code text REFERENCES rumo.menu_modules(code),
    UNIQUE(section_order,position)
);

INSERT INTO rumo.menu_modules(code,section,section_order,position,label,essential,parent_code) VALUES
 ('home','Visão geral',1,1,'Empresas',true,NULL),
 ('v8dashboard','Visão geral',1,2,'Painel executivo',false,'home'),
 ('v7journey','Visão geral',1,3,'Jornada de gestão',false,'ciclo'),
 ('ciclo','Avaliação',2,1,'Ciclos e links',true,NULL),
 ('resultados','Avaliação',2,2,'Resultados',true,NULL),
 ('escuta','Avaliação',2,3,'Escuta qualitativa',false,'resultados'),
 ('instrumento','Avaliação',2,4,'Instrumento',true,NULL),
 ('inventario','Gestão de riscos',3,1,'Inventário',true,NULL),
 ('plano','Gestão de riscos',3,2,'Plano de ação',true,NULL),
 ('v7monitor','Gestão de riscos',3,3,'Monitoramento e eficácia',false,'plano'),
 ('v8comparar','Gestão de riscos',3,4,'Comparativos',false,'resultados'),
 ('v8pulso','Gestão de riscos',3,5,'Pesquisa pulso · previsto',false,'v7monitor'),
 ('v8library','Gestão de riscos',3,6,'Biblioteca colaborativa',false,NULL),
 ('fiscal','Documentação',4,1,'Documentos NR-1',true,NULL),
 ('relatorio','Documentação',4,2,'Relatórios',false,'fiscal'),
 ('evidencias','Documentação',4,3,'Evidências',false,'plano'),
 ('empresa','Configurações',5,1,'Empresa',false,'home'),
 ('acessos','Configurações',5,2,'Permissões',true,NULL),
 ('autorizacoes','Configurações',5,3,'Autorizações',false,'acessos'),
 ('notif','Configurações',5,4,'Notificações',false,NULL),
 ('auditoria','Configurações',5,5,'Auditoria',false,NULL),
 ('v7config','Configurações',5,6,'Configurações do ciclo',false,'ciclo'),
 ('v7method','Configurações',5,7,'Governança',false,'instrumento'),
 ('notas','Configurações',5,8,'Notas',false,NULL),
 ('metodo','Apoio técnico',6,1,'Metodologia',true,NULL),
 ('v7help','Apoio técnico',6,2,'Ajuda',false,NULL);

CREATE TABLE rumo.menu_revisions (
    revision integer PRIMARY KEY CHECK(revision>0),
    state text NOT NULL CHECK (state IN ('draft','published')),
    rules jsonb NOT NULL CHECK(jsonb_typeof(rules)='object'),
    restored_from integer REFERENCES rumo.menu_revisions(revision),
    author_id uuid REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
INSERT INTO rumo.menu_revisions(revision,state,rules) VALUES(1,'published','{}');

CREATE FUNCTION rumo.company_menu(company uuid, config jsonb)
RETURNS TABLE(code text, section text, label text, sort_order integer, essential boolean, parent_code text, available boolean)
LANGUAGE sql STABLE AS $$
    WITH RECURSIVE contract AS (
        SELECT v.plan_id FROM rumo.capacity_contracts c JOIN rumo.current_capacity_terms v ON v.contract_id=c.id
        WHERE c.organization_id=company AND (statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date BETWEEN v.starts_on AND v.ends_on
    ), settings AS (
        SELECT m.*,config->m.code AS rule FROM rumo.menu_modules m
    ), applicable AS (
        SELECT s.*, s.essential OR (
            NOT COALESCE((rule->>'hidden')::boolean,false)
            AND (NULLIF(rule->>'company','') IS NULL OR rule->>'company'=company::text)
            AND (NULLIF(rule->>'plan','') IS NULL OR EXISTS(SELECT FROM contract c WHERE c.plan_id::text=rule->>'plan'))
        ) AS matches FROM settings s
    ), tree AS (
        SELECT a.code,a.matches AS visible FROM applicable a WHERE a.parent_code IS NULL
        UNION ALL
        SELECT a.code,a.matches AND t.visible FROM applicable a JOIN tree t ON t.code=a.parent_code
    )
    SELECT a.code,a.section,COALESCE(NULLIF(a.rule->>'label',''),a.label),
           COALESCE((a.rule->>'position')::integer,a.position),a.essential,a.parent_code,t.visible
    FROM applicable a JOIN tree t ON t.code=a.code ORDER BY a.section_order,4,a.position
$$;

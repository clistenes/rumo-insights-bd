CREATE TABLE rumo.help_articles (
    id uuid PRIMARY KEY,
    created_by uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TABLE rumo.help_revisions (
    article_id uuid NOT NULL REFERENCES rumo.help_articles(id),
    revision integer NOT NULL CHECK (revision>0),
    state text NOT NULL CHECK (state IN ('draft','published','retired')),
    category text NOT NULL CHECK (category IN ('operational','technical')),
    plan_id uuid REFERENCES rumo.commercial_plans(id),
    module_code text NOT NULL REFERENCES rumo.menu_modules(code),
    stage smallint CHECK(stage BETWEEN 1 AND 8),
    audience text NOT NULL CHECK(audience IN ('all','client_admin','client_monitor','cycle_reviewer','journey_member','partner_consultant')),
    partner_id uuid REFERENCES rumo.organizations(id),
    content jsonb NOT NULL CHECK (jsonb_typeof(content)='object'),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(article_id,revision),
    CHECK ((category='operational' AND plan_id IS NULL) OR (category='technical' AND plan_id IS NOT NULL))
);
CREATE VIEW rumo.published_help AS
SELECT * FROM (SELECT DISTINCT ON(article_id) * FROM rumo.help_revisions
               WHERE state IN ('published','retired') ORDER BY article_id,revision DESC) active
WHERE state='published';

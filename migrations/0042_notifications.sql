CREATE TABLE rumo.notice_categories (
    code text PRIMARY KEY,
    label text NOT NULL,
    essential boolean NOT NULL,
    default_cadence text NOT NULL CHECK(default_cadence IN ('event','daily','weekly','monthly'))
);
INSERT INTO rumo.notice_categories VALUES
    ('contract','Situação e prazos do contrato',true,'event'),
    ('critico','Alerta prioritário de risco crítico',true,'event'),
    ('prazo15','Prazo de medida chegando (15 dias antes)',false,'event'),
    ('prazo0','Prazo de medida vencendo hoje',false,'event'),
    ('atraso','Medida atrasada',false,'weekly'),
    ('coleta','Coleta encerrada',false,'event'),
    ('relatorio','Relatório assinado',false,'event'),
    ('ciclo90','Ciclo vencendo em 90 dias',false,'event'),
    ('novociclo','Pedido de novo ciclo',false,'event');

CREATE TABLE rumo.notice_preferences (
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    category text NOT NULL REFERENCES rumo.notice_categories(code),
    revision integer NOT NULL CHECK(revision>0),
    internal boolean NOT NULL,
    email boolean NOT NULL,
    cadence text NOT NULL CHECK(cadence IN ('event','daily','weekly','monthly')),
    recipients uuid[] NOT NULL,
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    saved_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(organization_id,category,revision),
    CHECK (category NOT IN ('critico','contract') OR (internal AND cadence='event'))
);
CREATE VIEW rumo.current_notice_preferences AS
    SELECT DISTINCT ON(organization_id,category) * FROM rumo.notice_preferences ORDER BY organization_id,category,revision DESC;

CREATE TABLE rumo.notice_events (
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category text NOT NULL REFERENCES rumo.notice_categories(code),
    source text NOT NULL,
    message text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    UNIQUE(organization_id,category,source),
    UNIQUE(organization_id,id)
);

CREATE TABLE rumo.notice_deliveries (
    organization_id uuid NOT NULL,
    event_id uuid NOT NULL,
    person_id uuid NOT NULL REFERENCES rumo.people(id),
    channel text NOT NULL CHECK(channel IN ('internal','email')),
    due_at timestamptz NOT NULL,
    delivered_at timestamptz,
    cancelled_at timestamptz,
    attempts integer NOT NULL DEFAULT 0,
    retry_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(event_id,person_id,channel),
    FOREIGN KEY(organization_id,event_id) REFERENCES rumo.notice_events(organization_id,id),
    CHECK(delivered_at IS NULL OR cancelled_at IS NULL)
);
CREATE INDEX due_notice_deliveries ON rumo.notice_deliveries(due_at,retry_at)
    WHERE delivered_at IS NULL AND cancelled_at IS NULL AND channel='email';

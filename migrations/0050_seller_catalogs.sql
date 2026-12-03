CREATE TABLE rumo.commercial_offers (
    seller_id uuid NOT NULL REFERENCES rumo.organizations(id),
    id uuid PRIMARY KEY,
    UNIQUE(seller_id,id)
);
CREATE TABLE rumo.commercial_offer_revisions (
    seller_id uuid NOT NULL,
    offer_id uuid NOT NULL,
    revision integer NOT NULL CHECK(revision>0),
    label text NOT NULL CHECK(length(btrim(label)) BETWEEN 1 AND 150),
    description text NOT NULL CHECK(length(btrim(description)) BETWEEN 1 AND 2000),
    kind text NOT NULL CHECK(kind IN ('evaluation','subscription','addon','service')),
    unit text NOT NULL CHECK(unit IN ('evaluation','month','eligible','organization','service','unit')),
    plan_id uuid REFERENCES rumo.commercial_plans(id),
    amount_cents bigint CHECK(amount_cents BETWEEN 0 AND 999999999999),
    starts_on date NOT NULL,
    ends_on date CHECK(ends_on>=starts_on),
    available boolean NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    recorded_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(offer_id,revision),
    FOREIGN KEY(seller_id,offer_id) REFERENCES rumo.commercial_offers(seller_id,id)
);
CREATE INDEX seller_offer_history ON rumo.commercial_offer_revisions(seller_id,offer_id,revision DESC);

-- A later effective revision supersedes earlier terms even after its end date.
CREATE VIEW rumo.available_offers AS
SELECT v.* FROM (SELECT DISTINCT ON(offer_id) r.* FROM rumo.commercial_offer_revisions r
    WHERE starts_on<=(statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date ORDER BY offer_id,revision DESC) v
WHERE v.available AND (v.ends_on IS NULL OR v.ends_on>=(statement_timestamp() AT TIME ZONE 'America/Fortaleza')::date);

CREATE TABLE rumo.assisted_quotes (
    id uuid PRIMARY KEY,
    client_id uuid NOT NULL REFERENCES rumo.organizations(id),
    seller_id uuid NOT NULL REFERENCES rumo.organizations(id),
    assignment_id uuid,
    reference text NOT NULL CHECK(length(btrim(reference)) BETWEEN 1 AND 150),
    valid_through date NOT NULL,
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    state text NOT NULL DEFAULT 'offered' CHECK(state IN ('offered','accepted','declined','withdrawn')),
    decided_by uuid REFERENCES rumo.accounts(id),
    decided_at timestamptz,
    CHECK((state='offered')=(decided_by IS NULL) AND (decided_by IS NULL)=(decided_at IS NULL)),
    FOREIGN KEY(client_id,assignment_id) REFERENCES rumo.portfolio_assignments(client_id,id),
    UNIQUE(id,seller_id)
);
CREATE INDEX assisted_quotes_client ON rumo.assisted_quotes(client_id,created_at DESC);
CREATE TABLE rumo.assisted_quote_lines (
    quote_id uuid NOT NULL,
    seller_id uuid NOT NULL,
    position integer NOT NULL CHECK(position BETWEEN 1 AND 50),
    offer_id uuid NOT NULL,
    revision integer NOT NULL,
    quantity integer NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),
    unit_cents bigint NOT NULL CHECK(unit_cents BETWEEN 0 AND 999999999999),
    discount_cents bigint NOT NULL CHECK(discount_cents>=0 AND discount_cents<=quantity*unit_cents),
    PRIMARY KEY(quote_id,position),
    UNIQUE(quote_id,offer_id),
    FOREIGN KEY(quote_id,seller_id) REFERENCES rumo.assisted_quotes(id,seller_id),
    FOREIGN KEY(seller_id,offer_id) REFERENCES rumo.commercial_offers(seller_id,id),
    FOREIGN KEY(offer_id,revision) REFERENCES rumo.commercial_offer_revisions(offer_id,revision)
);

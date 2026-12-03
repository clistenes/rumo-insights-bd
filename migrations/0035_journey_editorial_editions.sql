CREATE TABLE rumo.journey_editions (
    revision integer PRIMARY KEY CHECK(revision>0),
    kind text NOT NULL CHECK(kind IN ('baseline','educational','normative')),
    stage smallint CHECK(stage BETWEEN 1 AND 8),
    effective_on date NOT NULL,
    reference text NOT NULL,
    reason text NOT NULL,
    overrides jsonb NOT NULL CHECK(jsonb_typeof(overrides)='object'),
    author_id uuid REFERENCES rumo.accounts(id),
    published_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
INSERT INTO rumo.journey_editions(revision,kind,effective_on,reference,reason,overrides)
VALUES(1,'baseline','-infinity','V8.1.12','Orientações da referência V8.1.12.','{}');

ALTER TABLE rumo.cycles ADD COLUMN journey_edition integer NOT NULL DEFAULT 1 REFERENCES rumo.journey_editions(revision);
CREATE TABLE rumo.journey_edition_reviews (
    cycle_id uuid NOT NULL REFERENCES rumo.cycles(id),
    from_revision integer NOT NULL REFERENCES rumo.journey_editions(revision),
    to_revision integer NOT NULL REFERENCES rumo.journey_editions(revision),
    decision text NOT NULL CHECK(decision IN ('apply','retain')),
    rationale text NOT NULL CHECK(length(btrim(rationale)) BETWEEN 1 AND 2000),
    reviewer_id uuid NOT NULL REFERENCES rumo.accounts(id),
    reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(cycle_id,from_revision,to_revision),
    CHECK(to_revision>from_revision)
);

CREATE FUNCTION rumo.apply_journey_text(stages jsonb,overrides jsonb)
RETURNS jsonb LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT jsonb_agg(s.value || COALESCE(overrides->s.ordinality::text,'{}'::jsonb) ORDER BY s.ordinality)
    FROM jsonb_array_elements(stages) WITH ORDINALITY AS s(value,ordinality)
$$;

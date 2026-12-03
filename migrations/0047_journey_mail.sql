CREATE TABLE rumo.journey_mail_requests (
    cycle_id uuid NOT NULL,
    id uuid NOT NULL,
    organization_id uuid NOT NULL,
    actor_id uuid NOT NULL REFERENCES rumo.accounts(id),
    activity text,
    activity_revision integer NOT NULL CHECK(activity_revision>=0),
    summary_id uuid,
    recipients uuid[] NOT NULL CHECK(cardinality(recipients) BETWEEN 1 AND 50),
    created_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(cycle_id,id),
    CHECK ((activity IS NULL) <> (summary_id IS NULL)),
    FOREIGN KEY(organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id),
    FOREIGN KEY(cycle_id,summary_id) REFERENCES rumo.program_summaries(cycle_id,id)
);
CREATE TABLE rumo.journey_mail_deliveries (
    cycle_id uuid NOT NULL,
    request_id uuid NOT NULL,
    person_id uuid NOT NULL REFERENCES rumo.people(id),
    address text NOT NULL,
    state text NOT NULL DEFAULT 'queued' CHECK(state IN ('queued','delivered','cancelled')),
    attempts integer NOT NULL DEFAULT 0,
    retry_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    updated_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY(cycle_id,request_id,person_id),
    FOREIGN KEY(cycle_id,request_id) REFERENCES rumo.journey_mail_requests(cycle_id,id)
);
CREATE INDEX journey_mail_due ON rumo.journey_mail_deliveries(retry_at) WHERE state='queued';

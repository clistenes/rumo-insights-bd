CREATE TABLE rumo.portability_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    created_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    expires_at timestamptz NOT NULL DEFAULT statement_timestamp() + interval '15 minutes',
    UNIQUE (organization_id,id),
    CHECK (expires_at > created_at)
);

CREATE TABLE rumo.portability_request_cycles (
    organization_id uuid NOT NULL,
    request_id uuid NOT NULL,
    cycle_id uuid NOT NULL,
    PRIMARY KEY (request_id,cycle_id),
    FOREIGN KEY (organization_id,request_id) REFERENCES rumo.portability_requests(organization_id,id),
    FOREIGN KEY (organization_id,cycle_id) REFERENCES rumo.cycles(organization_id,id)
);

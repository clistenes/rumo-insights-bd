ALTER TABLE rumo.journeys
    ADD COLUMN edit_mode text NOT NULL DEFAULT 'admin' CHECK (edit_mode IN ('admin','assigned','all')),
    ADD COLUMN access_revision integer NOT NULL DEFAULT 0 CHECK (access_revision>=0);
CREATE TABLE rumo.journey_assignments (
    cycle_id uuid NOT NULL REFERENCES rumo.journeys(cycle_id),
    activity text NOT NULL,
    account_id uuid NOT NULL REFERENCES rumo.accounts(id),
    PRIMARY KEY (cycle_id,activity,account_id)
);

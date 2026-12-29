-- An invitation may designate one cycle when accepted by a verified identity.
-- Existing and general-purpose invitations do not grant access to any cycle.
ALTER TABLE rumo.account_invitations
    ADD COLUMN monitor_cycle_id uuid,
    ADD CHECK (monitor_cycle_id IS NULL OR role_code='client_monitor'),
    ADD FOREIGN KEY (organization_id, monitor_cycle_id) REFERENCES rumo.cycles(organization_id, id);

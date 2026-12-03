-- Um ensaio pertence a um ciclo da mesma empresa. Cada reinício preserva o histórico.
ALTER TABLE rumo.cycles
    ADD COLUMN test_for_cycle_id uuid,
    ADD FOREIGN KEY (organization_id, test_for_cycle_id) REFERENCES rumo.cycles (organization_id, id),
    ADD CHECK (test_for_cycle_id IS NULL OR (mode = 'test' AND id <> test_for_cycle_id));

CREATE UNIQUE INDEX cycles_active_test ON rumo.cycles (test_for_cycle_id)
    WHERE test_for_cycle_id IS NOT NULL AND status <> 'closed';

-- Fieldwork has its own pseudonyms. No link to survey submissions or accounts
-- of participating workers. Documents supply context, never a participant.
CREATE TABLE rumo.listening_fieldwork (
    id uuid PRIMARY KEY,
    organization_id uuid NOT NULL,
    cycle_id uuid NOT NULL REFERENCES rumo.cycle_assessments(cycle_id),
    sector_id uuid,
    theme text NOT NULL CHECK (length(btrim(theme)) BETWEEN 1 AND 120),
    source text NOT NULL CHECK (source IN ('Entrevista','Observação','Grupo de discussão','Análise documental')),
    context_note text NOT NULL CHECK (length(btrim(context_note)) BETWEEN 1 AND 1500),
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    registered_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (organization_id, cycle_id) REFERENCES rumo.cycles(organization_id, id),
    FOREIGN KEY (organization_id, cycle_id, sector_id) REFERENCES rumo.cycle_sectors(organization_id, cycle_id, sector_id)
);

CREATE INDEX listening_fieldwork_by_cycle ON rumo.listening_fieldwork (organization_id,cycle_id,registered_at,id);
CREATE TABLE rumo.listening_fieldwork_participants (
    fieldwork_id uuid NOT NULL REFERENCES rumo.listening_fieldwork(id),
    participant_code uuid NOT NULL,
    PRIMARY KEY (fieldwork_id,participant_code)
);

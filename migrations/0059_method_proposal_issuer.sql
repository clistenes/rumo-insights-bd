ALTER TABLE rumo.method_proposals ADD COLUMN issuer text;
CREATE INDEX method_proposals_issuer ON rumo.method_proposals(issuer,created_at);

CREATE TABLE rumo.account_invitations (
    id uuid PRIMARY KEY,
    organization_id uuid NOT NULL REFERENCES rumo.organizations(id),
    person_id uuid NOT NULL REFERENCES rumo.people(id),
    email text NOT NULL,
    role_code text NOT NULL CHECK(role_code IN ('client_admin','client_monitor','journey_member','plan_member')),
    issuer text NOT NULL,
    author_id uuid NOT NULL REFERENCES rumo.accounts(id),
    author_grant uuid NOT NULL REFERENCES rumo.access_grants(id),
    created_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    expires_at timestamptz NOT NULL DEFAULT (statement_timestamp()+interval '7 days'),
    state text NOT NULL DEFAULT 'pending' CHECK(state IN ('pending','accepted','revoked','expired')),
    accepted_by uuid REFERENCES rumo.accounts(id),
    decided_at timestamptz,
    mail_state text NOT NULL DEFAULT 'queued' CHECK(mail_state IN ('queued','delivered','cancelled')),
    attempts integer NOT NULL DEFAULT 0,
    retry_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    CHECK((state='accepted')=(accepted_by IS NOT NULL)),
    CHECK((state='pending')=(decided_at IS NULL))
);
CREATE UNIQUE INDEX current_account_invitation ON rumo.account_invitations(organization_id,person_id,role_code) WHERE state='pending';
CREATE INDEX due_account_invitation_mail ON rumo.account_invitations(retry_at) WHERE state='pending' AND mail_state='queued';
ALTER TABLE rumo.login_challenges ADD COLUMN invitation_id uuid REFERENCES rumo.account_invitations(id);

CREATE VIEW rumo.usable_account_invitations AS SELECT i.* FROM rumo.account_invitations i
    JOIN rumo.people p ON p.id=i.person_id AND p.organization_id=i.organization_id AND p.archived_at IS NULL AND lower(btrim(p.email))=lower(btrim(i.email))
    JOIN rumo.organizations o ON o.id=i.organization_id AND o.kind='client' AND o.archived_at IS NULL
    WHERE i.state='pending' AND i.expires_at>statement_timestamp() AND rumo.contract_access(o.id) IN ('active','warning')
    AND EXISTS(SELECT FROM rumo.access_grants g JOIN rumo.accounts a ON a.id=g.account_id AND a.disabled_at IS NULL
        JOIN rumo.people author ON author.id=a.person_id AND author.archived_at IS NULL JOIN rumo.organizations home ON home.id=author.organization_id AND home.archived_at IS NULL
        WHERE g.id=i.author_grant AND g.account_id=i.author_id AND g.organization_id=o.id AND g.role_code='client_admin' AND g.revoked_at IS NULL
        AND (g.expires_at IS NULL OR g.expires_at>statement_timestamp()));

-- Run as rumo_admin after migrations. The operator provisions the login separately.
BEGIN;
GRANT CONNECT ON DATABASE rumo TO rumo_api;
GRANT USAGE ON SCHEMA rumo, rumo_survey TO rumo_api;
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA rumo, rumo_survey TO rumo_api;
REVOKE UPDATE ON rumo.audit_events, rumo_survey.submissions FROM rumo_api;
GRANT DELETE ON rumo.cycle_sectors, rumo.document_guest_sessions,
    rumo.exposure_group_sectors, rumo.individual_sessions, rumo.journey_assignments,
    rumo.login_challenges, rumo.plan_members TO rumo_api;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA rumo, rumo_survey TO rumo_api;
COMMIT;

-- 008_rate_limits.sql — global rate-limit tier + rule catalogue.
--
-- The rate-limit TIER assignment already lives on developer_clients
-- (rate_limit_tier_id) and is carried in the signed credential bundle. The tier
-- DEFINITIONS (the rules per tier) are global config that every instance must
-- enforce identically — previously seeded per-instance in units-api, where they
-- could silently diverge. They are now registry-authoritative: instances fetch
-- the registrar-signed catalogue (mirroring scope/catalog) and apply it to their
-- LOCAL, in-memory counters (counters stay instance-local by design).
--
-- Greenfield CREATE (verbatim shape from units-api/specs/db/rate_limits.sql).

BEGIN;

CREATE TABLE IF NOT EXISTS rate_limit_tiers (
    id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(50)  NOT NULL UNIQUE,
    description TEXT,
    created_at  TIMESTAMPTZ  DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS rate_limit_rules (
    id             UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    tier_id        UUID         NOT NULL REFERENCES rate_limit_tiers(id) ON DELETE CASCADE,
    scope_pattern  VARCHAR(100) NOT NULL,
    max_requests   INT          NOT NULL,
    window_seconds INT          NOT NULL,
    created_at     TIMESTAMPTZ  DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_rate_limit_rules_unique ON rate_limit_rules(tier_id, scope_pattern);

-- Default tiers + rules (rbac.md §9.2). Fixed tier UUIDs so a client's
-- rate_limit_tier_id resolves identically on every instance.
INSERT INTO rate_limit_tiers (id, name, description) VALUES
  ('00000000-0000-0000-0000-000000000101', 'standard', 'Default tier for external clients'),
  ('00000000-0000-0000-0000-000000000102', 'internal', 'High-throughput tier for internal services')
ON CONFLICT (name) DO NOTHING;

INSERT INTO rate_limit_rules (id, tier_id, scope_pattern, max_requests, window_seconds) VALUES
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*:read',     1000, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*:transact',  100, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*:manage',     50, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*',           500, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*:read',    10000, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*:transact', 1000, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*:manage',    500, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*',          5000, 60)
ON CONFLICT DO NOTHING;

COMMIT;

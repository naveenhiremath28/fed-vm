-- Default rate limit tiers per rbac.md Section 9.2

INSERT INTO rate_limit_tiers (id, name, description)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'standard', 'Default tier for external clients'),
  ('00000000-0000-0000-0000-000000000102', 'internal', 'High-throughput tier for internal services')
ON CONFLICT (name) DO NOTHING;

-- Standard tier rules
INSERT INTO rate_limit_rules (id, tier_id, scope_pattern, max_requests, window_seconds)
VALUES
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*:read', 1000, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*:transact', 100, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*:manage', 50, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000101', '*', 500, 60)
ON CONFLICT DO NOTHING;

-- Internal tier rules (10x standard)
INSERT INTO rate_limit_rules (id, tier_id, scope_pattern, max_requests, window_seconds)
VALUES
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*:read', 10000, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*:transact', 1000, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*:manage', 500, 60),
  (gen_random_uuid(), '00000000-0000-0000-0000-000000000102', '*', 5000, 60)
ON CONFLICT DO NOTHING;

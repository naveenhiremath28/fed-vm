-- 010 — template→token-class mapping (federation refactor).
--
-- The template a transfer uses was previously chosen implicitly by operation
-- type in the Go planner. It now lives on token_class_configs:
--   * default_template_{name,version} — the class's default template.
--   * supported_templates JSONB       — the allowed set [{name,version},...];
--     a non-default template passed on the request must be a member.
-- The planner resolves: request override ?? class default ?? operation-derived
-- fallback, and (when supported_templates is non-empty) validates membership.

ALTER TABLE token_class_configs
    ADD COLUMN IF NOT EXISTS default_template_name    VARCHAR(128),
    ADD COLUMN IF NOT EXISTS default_template_version VARCHAR(32),
    ADD COLUMN IF NOT EXISTS supported_templates      JSONB;

-- Backfill existing rows by program family (no-op in the harness, where configs
-- are seeded AFTER migrations — those carry their own template columns).
UPDATE token_class_configs
SET default_template_name    = 'proxy_record',
    default_template_version = '2.0',
    supported_templates      = '[{"name":"proxy_record","version":"2.0"}]'::jsonb
WHERE default_template_name IS NULL
  AND (program_id ILIKE '%stable%' OR program_id ILIKE '%proxy%');

UPDATE token_class_configs
SET default_template_name    = 'domain_lifecycle',
    default_template_version = '2.0',
    supported_templates      = '[{"name":"domain_lifecycle","version":"2.0"}]'::jsonb
WHERE default_template_name IS NULL
  AND program_id ILIKE '%loan%';

-- Everything else (fungible / NFT / voucher) defaults to the two-party
-- prepare/commit transfer template.
UPDATE token_class_configs
SET default_template_name    = 'two_party_prepare_commit',
    default_template_version = '2.0',
    supported_templates      = '[{"name":"two_party_prepare_commit","version":"2.0"}]'::jsonb
WHERE default_template_name IS NULL;

-- =============================================================================
-- MIGRATION: Backfill flat permissions from legacy hierarchical delegations
-- =============================================================================
-- Part of dropping the manage > transact > view permission hierarchy in the
-- RBAC model. Previously, a single `manage` allow implicitly granted
-- `transact` and `view`; a `transact` allow implicitly granted `view`. The
-- new model is flat: each permission is independent. To preserve existing
-- access for currently-active and pending allow delegations, this migration
-- inserts the previously-implied lower-permission rows as explicit
-- delegation rows.
--
-- Rules:
--   1. For every active/pending allow with permission='manage':
--        INSERT a matching allow with permission='transact'
--        INSERT a matching allow with permission='view'
--   2. For every active/pending allow with permission='transact':
--        INSERT a matching allow with permission='view'
--   3. DENY rows are NOT split. Documented regression at cutover: prior
--      `manage` denies stop blocking `transact`/`view`. This is intentional
--      and locked per Decision #3 of the flat-permissions plan.
--
-- Idempotence:
--   The unique partial index `idx_delegations_unique_active` on
--   (grantor_address, grantee_address, label, permission, rule_type)
--   WHERE status IN ('active','pending') prevents duplicate inserts. Rows
--   that already have explicit lower-permission allows are skipped via
--   ON CONFLICT DO NOTHING. Re-running this migration is a no-op once
--   converged.
--
-- Atomicity:
--   The whole migration runs in a single BEGIN/COMMIT so a partial failure
--   rolls back ALL inserts.
--
-- See also: src/authz/policies/rbac.rego permission_satisfies map (flattened
-- in lockstep with this migration).
-- =============================================================================

BEGIN;

-- Rule 1a: Split active/pending manage allow → transact allow.
INSERT INTO delegations (
    id,
    grantor_address,
    grantee_address,
    label,
    permission,
    rule_type,
    status,
    expires_at,
    requested_by,
    approved_at,
    revoked_at,
    workflow_id,
    allowed_operations,
    created_at,
    updated_at
)
SELECT
    gen_random_uuid(),
    grantor_address,
    grantee_address,
    label,
    'transact',
    'allow',
    status,
    expires_at,
    requested_by,
    approved_at,
    revoked_at,
    workflow_id,
    allowed_operations,
    NOW(),
    NOW()
FROM delegations
WHERE rule_type = 'allow'
  AND status IN ('active', 'pending')
  AND permission = 'manage'
ON CONFLICT (grantor_address, grantee_address, label, permission, rule_type)
WHERE status IN ('active', 'pending') DO NOTHING;

-- Rule 1b: Split active/pending manage allow → view allow.
INSERT INTO delegations (
    id,
    grantor_address,
    grantee_address,
    label,
    permission,
    rule_type,
    status,
    expires_at,
    requested_by,
    approved_at,
    revoked_at,
    workflow_id,
    allowed_operations,
    created_at,
    updated_at
)
SELECT
    gen_random_uuid(),
    grantor_address,
    grantee_address,
    label,
    'view',
    'allow',
    status,
    expires_at,
    requested_by,
    approved_at,
    revoked_at,
    workflow_id,
    allowed_operations,
    NOW(),
    NOW()
FROM delegations
WHERE rule_type = 'allow'
  AND status IN ('active', 'pending')
  AND permission = 'manage'
ON CONFLICT (grantor_address, grantee_address, label, permission, rule_type)
WHERE status IN ('active', 'pending') DO NOTHING;

-- Rule 2: Split active/pending transact allow → view allow.
INSERT INTO delegations (
    id,
    grantor_address,
    grantee_address,
    label,
    permission,
    rule_type,
    status,
    expires_at,
    requested_by,
    approved_at,
    revoked_at,
    workflow_id,
    allowed_operations,
    created_at,
    updated_at
)
SELECT
    gen_random_uuid(),
    grantor_address,
    grantee_address,
    label,
    'view',
    'allow',
    status,
    expires_at,
    requested_by,
    approved_at,
    revoked_at,
    workflow_id,
    allowed_operations,
    NOW(),
    NOW()
FROM delegations
WHERE rule_type = 'allow'
  AND status IN ('active', 'pending')
  AND permission = 'transact'
ON CONFLICT (grantor_address, grantee_address, label, permission, rule_type)
WHERE status IN ('active', 'pending') DO NOTHING;

COMMIT;

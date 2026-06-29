-- =============================================================================
-- MIGRATION: Deduplicate identity entries (preserves original `type`)
-- =============================================================================
-- HISTORICAL CONTEXT:
--   This migration was originally written to collapse every identity entry's
--   `type` field to a single uniform value `'access'`. That intent was at
--   odds with the rest of the codebase: authz/input.go::IsIdentityRole still
--   matches role-specific types (`view`/`viewer`, `transact`/`transacter`,
--   `manage`/`manager`, `owner`), and units-workflows/packages/db/reconcile
--   stamps per-permission types so OPA Rules 3a/3b/3c (rbac.rego) can fire
--   on transact and manage actions. Overwriting all entries to `'access'`
--   would have left only Rule 2b ("any identity → view") functional and
--   silently broken owner access (Rule 1) plus all transact/manage paths.
--
-- CURRENT BEHAVIOUR:
--   Each in-scope `identities` array is rebuilt from itself, preserving
--   every entry's existing `id`, `name`, AND `type`. Duplicates that share
--   the same (id, name, type) collapse via DISTINCT. That is the only
--   effect — original role-specific types are retained.
--
-- IDEMPOTENCE:
--   Re-running this migration is a no-op for already-deduplicated arrays.
--
-- SAFETY ON ALREADY-COLLAPSED DATA:
--   Environments where the prior (destructive) version of this migration
--   already ran will have entries with `type='access'`. Those entries are
--   left as-is by this version (preservation is `e->>'type'`); recovering
--   them requires re-running the workflow reconcile path (revoke + re-grant
--   the relevant delegations) so reconcile stamps the correct per-permission
--   types again. There is no SQL-only path to recover lost role context.
--
-- The whole migration runs in a single transaction so a partial failure
-- (e.g., a single bad JSONB row in any one table) rolls back ALL updates.
--
-- In-scope tables (must match src/delegation/entity_registry.go):
--   tokens, token_classes, token_class_configs, token_programs, chain_registry,
--   wallet_provider_registry, adapter_registry, api_clients, api_keys, workflows
-- =============================================================================

BEGIN;

UPDATE tokens SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE token_classes SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE token_class_configs SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE token_programs SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE chain_registry SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE wallet_provider_registry SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE adapter_registry SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE api_clients SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE api_keys SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

UPDATE workflows SET identities = COALESCE((
    SELECT jsonb_agg(DISTINCT jsonb_build_object(
        'id', e->>'id',
        'name', e->>'name',
        'type', e->>'type'
    ))
    FROM jsonb_array_elements(identities) e
), '[]'::jsonb)
WHERE identities IS NOT NULL AND jsonb_array_length(identities) > 0;

COMMIT;

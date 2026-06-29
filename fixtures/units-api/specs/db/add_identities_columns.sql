-- =============================================================================
-- MIGRATION: Add identities JSONB column to all in-scope tables
-- =============================================================================
-- Part of the RBAC identities column mandate (finternet-io/units-api#68).
-- Adds identity-based access control to: token_class_configs, token_programs,
-- api_clients, chain_registry, wallet_provider_registry, adapter_registry.
--
-- token_classes already has an identities column — no DDL change needed.
--
-- ORDERING IN db-migrate:
--   This file MUST run AFTER all table-creating migrations (so the in-scope
--   tables exist) BUT BEFORE api_clients.sql drops the legacy account_id
--   column. Each ALTER is wrapped in a `to_regclass()` guard so first-time
--   migrations that load this file before the table is created (e.g. when
--   bootstrapping a fresh DB out of order) become no-ops instead of hard
--   failures — the freshly-created tables already declare the identities
--   column, so the no-op is safe.
--
-- BACKFILL FORMAT:
--   The api_clients backfill stores the OWNER identity using the hashed
--   `accounts.address` (NOT the raw `account_id` UUID). This matches what
--   StampOwnerIdentity does at runtime (authz/access.go::62) and what
--   IsIdentityRole expects via canonicalAddress (authz/input.go::262). An
--   earlier version of this file stored `account_id::text`; rows in that
--   buggy form are detected and re-stamped here so re-running the migration
--   converges legacy data on the correct shape.
-- =============================================================================

-- token_class_configs: empty = defer to parent token_class.identities; non-empty = override
DO $$
BEGIN
    IF to_regclass('public.token_class_configs') IS NOT NULL THEN
        ALTER TABLE token_class_configs
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_token_class_configs_identities
            ON token_class_configs USING GIN (identities);
    END IF;
END $$;

-- token_programs: caller becomes owner at Register time
DO $$
BEGIN
    IF to_regclass('public.token_programs') IS NOT NULL THEN
        ALTER TABLE token_programs
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_token_programs_identities
            ON token_programs USING GIN (identities);
    END IF;
END $$;

-- api_clients: identities is the sole authz source. Backfill from the legacy
-- account_id FK if it still exists on this DB, JOINing accounts to recover
-- the hashed `address` (the canonical identity ID at runtime).
DO $$
BEGIN
    IF to_regclass('public.api_clients') IS NOT NULL THEN
        ALTER TABLE api_clients
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_api_clients_identities
            ON api_clients USING GIN (identities);
    END IF;
END $$;

-- Backfill api_clients (only when account_id column survives — the drop in
-- api_clients.sql happens AFTER this file in db-migrate). Two cases:
--   1. identities is empty → stamp from accounts.address.
--   2. identities was previously stamped with the raw account_id UUID by an
--      earlier (buggy) version of this migration → replace with the correct
--      hashed-address form. We detect this by checking whether any element's
--      `id` equals `account_id::text`.
DO $$
BEGIN
    IF to_regclass('public.api_clients') IS NOT NULL
       AND EXISTS (
           SELECT 1 FROM information_schema.columns
           WHERE table_schema = 'public'
             AND table_name = 'api_clients'
             AND column_name = 'account_id'
       )
       AND to_regclass('public.accounts') IS NOT NULL
    THEN
        UPDATE api_clients ac
        SET identities = jsonb_build_array(jsonb_build_object(
            'id',   a.address,
            'type', 'owner',
            'name', COALESCE(a.name, '')
        ))
        FROM accounts a
        WHERE ac.account_id = a.account_id
          AND ac.account_id IS NOT NULL
          AND (
              ac.identities = '[]'::jsonb
              OR EXISTS (
                  SELECT 1
                  FROM jsonb_array_elements(ac.identities) e
                  WHERE e->>'id' = ac.account_id::text
              )
          );
    END IF;
END $$;

-- Verification (for reviewers running locally):
--   SELECT COUNT(*) FROM api_clients WHERE identities = '[]'::jsonb;
--   Expected on upgraded DBs: 0 (every row that had account_id is stamped).
--   Expected on fresh DBs: 0 too (rows are stamped by /v1/api-clients/register
--   at creation time; only legacy rows could have been empty).

-- chain_registry
DO $$
BEGIN
    IF to_regclass('public.chain_registry') IS NOT NULL THEN
        ALTER TABLE chain_registry
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_chain_registry_identities
            ON chain_registry USING GIN (identities);
    END IF;
END $$;

-- wallet_provider_registry
DO $$
BEGIN
    IF to_regclass('public.wallet_provider_registry') IS NOT NULL THEN
        ALTER TABLE wallet_provider_registry
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_wallet_provider_registry_identities
            ON wallet_provider_registry USING GIN (identities);
    END IF;
END $$;

-- adapter_registry
DO $$
BEGIN
    IF to_regclass('public.adapter_registry') IS NOT NULL THEN
        ALTER TABLE adapter_registry
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_adapter_registry_identities
            ON adapter_registry USING GIN (identities);
    END IF;
END $$;

-- workflows: schema prep for future delegation support. Currently system-
-- managed (Restate), so identities stays empty until (a) workflows become
-- delegatable and (b) they are registered in EntityRegistry with
-- HasIdentities=true. Adding the column now avoids a silent-failure class
-- (AccessIdentityService's allowedTables would reject wiring).
DO $$
BEGIN
    IF to_regclass('public.workflows') IS NOT NULL THEN
        ALTER TABLE workflows
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_workflows_identities
            ON workflows USING GIN (identities);
    END IF;
END $$;

-- workflow_registry: same rationale as workflows.
DO $$
BEGIN
    IF to_regclass('public.workflow_registry') IS NOT NULL THEN
        ALTER TABLE workflow_registry
            ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
        CREATE INDEX IF NOT EXISTS idx_workflow_registry_identities
            ON workflow_registry USING GIN (identities);
    END IF;
END $$;

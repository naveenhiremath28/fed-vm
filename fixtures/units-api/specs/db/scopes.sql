-- =============================================================================
-- SCOPES TABLE
-- =============================================================================
-- Canonical scope definitions. Each row is one entity:scope combination.
-- Cached in-memory at server startup for authorization and validation.
--
-- The primary key `id` is a Postgres GENERATED ALWAYS column derived from
-- (entity || ':' || scope), so application code never sets it and the
-- composite key is consistency-enforced by the database itself. Old dev DBs
-- carried a UUID `id`; the migration block below upgrades them in place.
CREATE TABLE IF NOT EXISTS scopes (
    id           VARCHAR(80) GENERATED ALWAYS AS (entity || ':' || scope) STORED PRIMARY KEY,
    entity       VARCHAR(50) NOT NULL,
    scope        VARCHAR(20) NOT NULL,
    access_level VARCHAR(20) NOT NULL DEFAULT 'public' CHECK (access_level IN ('public', 'protected')),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    -- The (scope, entity) UNIQUE is logically redundant with the PK on the
    -- generated id, but Postgres's ON CONFLICT (scope, entity) targeting in
    -- the seed scripts requires a real constraint on those columns.
    UNIQUE(scope, entity)
);

-- =============================================================================
-- MIGRATION: upgrade pre-existing dev DBs from UUID `id` to generated `id`
-- =============================================================================
-- Safe and idempotent: each step checks current schema state before mutating.
-- On a fresh DB created by the CREATE TABLE above, every guard short-circuits.
DO $$
DECLARE
    id_data_type TEXT;
BEGIN
    -- 1. Ensure entity / scope are NOT NULL (older dev DBs may have had them nullable).
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name = 'scopes' AND column_name = 'entity' AND is_nullable = 'YES'
    ) THEN
        ALTER TABLE scopes ALTER COLUMN entity SET NOT NULL;
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name = 'scopes' AND column_name = 'scope' AND is_nullable = 'YES'
    ) THEN
        ALTER TABLE scopes ALTER COLUMN scope SET NOT NULL;
    END IF;

    -- 2. If `id` exists and is a UUID (the old shape), drop the PK + column so
    --    we can re-create as a GENERATED column. Skip on fresh installs where
    --    the column was already created as VARCHAR(80) GENERATED ALWAYS.
    SELECT data_type
        INTO id_data_type
        FROM information_schema.columns
        WHERE table_name = 'scopes' AND column_name = 'id';

    IF id_data_type = 'uuid' THEN
        -- Drop the old UUID PK constraint (named scopes_pkey by default).
        IF EXISTS (
            SELECT 1 FROM pg_constraint WHERE conname = 'scopes_pkey'
        ) THEN
            ALTER TABLE scopes DROP CONSTRAINT scopes_pkey;
        END IF;

        ALTER TABLE scopes DROP COLUMN id;
    END IF;

    -- 3. If `id` is missing entirely (it was just dropped above, or this is a
    --    legacy DB that never had it), add it as a GENERATED ALWAYS column.
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name = 'scopes' AND column_name = 'id'
    ) THEN
        ALTER TABLE scopes
            ADD COLUMN id VARCHAR(80)
                GENERATED ALWAYS AS (entity || ':' || scope) STORED;
    END IF;

    -- 4. Ensure `id` is the primary key. Avoid duplicate PK if the CREATE
    --    TABLE branch already established it.
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'scopes_pkey' AND conrelid = 'scopes'::regclass
    ) THEN
        ALTER TABLE scopes ADD CONSTRAINT scopes_pkey PRIMARY KEY (id);
    END IF;

    -- 5. Replace any old access_level CHECK constraint (which only allowed
    --    'public') with the new one that also allows 'protected'.
    IF EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_access_level'
    ) THEN
        ALTER TABLE scopes DROP CONSTRAINT chk_access_level;
    END IF;

    -- Re-add the named CHECK constraint so future migrations have a stable
    -- handle. CREATE TABLE above produced an anonymous inline CHECK; this
    -- adds an explicitly-named one only if absent.
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'scopes'::regclass
          AND pg_get_constraintdef(oid) ILIKE '%access_level%public%protected%'
    ) THEN
        ALTER TABLE scopes ADD CONSTRAINT chk_access_level
            CHECK (access_level IN ('public', 'protected'));
    END IF;
END $$;

-- =============================================================================
-- SCOPE_APIS TABLE
-- =============================================================================
-- Maps each API ID (context.id) to its required scope_key (entity:scope).
-- Single source of truth for both scope enforcement and rate limiting.
CREATE TABLE IF NOT EXISTS scope_apis (
    id         UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    scope_key  VARCHAR(80)   NOT NULL,
    api_id     VARCHAR(100)  NOT NULL,
    created_at TIMESTAMPTZ   DEFAULT NOW(),
    UNIQUE(scope_key, api_id)
);

CREATE INDEX IF NOT EXISTS idx_scope_apis_api_id ON scope_apis(api_id);

-- Validate scope_key format matches entity:scope pattern from the scopes table.
-- No FK because scope_key is a composite string, not a single-column reference.
-- This check constraint catches typos at insert time (e.g., "toekns:view").
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_scope_apis_scope_key_format') THEN
        ALTER TABLE scope_apis ADD CONSTRAINT chk_scope_apis_scope_key_format
            CHECK (scope_key ~ '^[a-zA-Z0-9_-]+:[a-zA-Z]+$');
    END IF;
END $$;

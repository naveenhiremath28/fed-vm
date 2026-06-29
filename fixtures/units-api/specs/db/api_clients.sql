-- Set lock timeout to prevent long waits
SET lock_timeout = '2s';

-- =============================================================================
-- API CLIENTS TABLE
-- =============================================================================
-- Description:
--   Registered API clients (applications) that are authorized to make
--   API calls. Ownership is tracked via the identities JSONB column
--   (owner identity type).
--
-- Columns:
--   - scopes: JSONB array of scope strings (e.g. ["tokens:view", "tokens:transact"])
--   - allowed_operations: JSONB map of scope -> allowed operations
--     (e.g. {"tokens:transact": ["transfer", "split"]})
--   - identities: JSONB array of identity objects. Owner identity determines
--     account ownership (e.g., [{"id": "<hashed_address>", "type": "owner", "name": "Alice"}])
--   - rate_limit_tier_id: FK to rate_limit_tiers for scope-tier rate limiting
--
-- Relationships:
--   - Owner resolved from identities JSONB (type="owner")
--   - Linked to rate_limit_tiers via rate_limit_tier_id (optional)
--   - Referenced by api_keys table via id
--
-- API: /v1/api-clients/register, /v1/api-clients/get, /v1/api-clients/list
-- =============================================================================
CREATE TABLE IF NOT EXISTS api_clients (
    id                  UUID          PRIMARY KEY,
    name                VARCHAR(255)  NOT NULL,
    description         TEXT,
    scopes              JSONB         NOT NULL DEFAULT '[]',
    allowed_operations  JSONB         NOT NULL DEFAULT '{}',
    rate_limit_tier_id  UUID          REFERENCES rate_limit_tiers(id),
    identities          JSONB         NOT NULL DEFAULT '[]'::jsonb,
    status              VARCHAR(20)   NOT NULL DEFAULT 'active',
    created_at          TIMESTAMPTZ   DEFAULT NOW(),
    updated_at          TIMESTAMPTZ   DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_api_clients_identities ON api_clients USING GIN(identities);

-- Drop legacy account_id column and related objects (Release B).
-- Safe: all queries now use identities JSONB for ownership resolution.
ALTER TABLE api_clients DROP CONSTRAINT IF EXISTS fk_api_clients_account_id;
DROP INDEX IF EXISTS idx_api_clients_account_id;
ALTER TABLE api_clients DROP COLUMN IF EXISTS account_id;

-- =============================================================================
-- API KEYS TABLE
-- =============================================================================
-- Description:
--   API keys issued to registered clients. Keys are stored as SHA-256
--   hashes only -- plaintext keys are returned once at creation and
--   never stored.
--
-- Key Features:
--   - key_hash is a 64-char hex SHA-256 digest (unique, indexed)
--   - Supports expiration, revocation, and last-used tracking
--   - Status lifecycle: active -> revoked
--
-- Relationships:
--   - Linked to api_clients table via client_id (with FK constraint)
--
-- API: /v1/api-keys/create, /v1/api-keys/list, /v1/api-keys/revoke
-- =============================================================================
CREATE TABLE IF NOT EXISTS api_keys (
    id            UUID          PRIMARY KEY,
    client_id     UUID          NOT NULL,
    key_hash      VARCHAR(64)   NOT NULL UNIQUE,
    name          VARCHAR(255)  NOT NULL,
    status        VARCHAR(20)   NOT NULL DEFAULT 'active',
    expires_at    TIMESTAMPTZ   NOT NULL,
    last_used_at  TIMESTAMPTZ,
    revoked_at    TIMESTAMPTZ,
    created_at    TIMESTAMPTZ   DEFAULT NOW(),
    updated_at    TIMESTAMPTZ   DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_api_keys_client_id ON api_keys(client_id);

DO $$ BEGIN
    ALTER TABLE api_keys
        ADD CONSTRAINT fk_api_keys_client_id
        FOREIGN KEY (client_id) REFERENCES api_clients(id)
        ON DELETE RESTRICT
        NOT VALID;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE api_keys VALIDATE CONSTRAINT fk_api_keys_client_id;

ALTER TABLE api_keys ADD COLUMN IF NOT EXISTS identities JSONB NOT NULL DEFAULT '[]'::jsonb;
CREATE INDEX IF NOT EXISTS idx_api_keys_identities ON api_keys USING GIN(identities);

RESET lock_timeout;

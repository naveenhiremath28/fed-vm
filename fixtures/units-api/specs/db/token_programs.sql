-- =============================================================================
-- TOKEN PROGRAMS TABLE
-- =============================================================================
-- Description:
--   Registry of available token programs. Token programs are pluggable modules
--   that implement the TokenProgram interface and execute token operations
--   (mint, burn, transfer, etc.).
--
-- Key Features:
--   - Stores available token programs and their capabilities
--   - Lists supported token standards (e.g., UNITS-FT, ERC-3643, ERC-20)
--   - Lists supported operations (e.g., mint, burn, transfer, freeze)
--   - Configuration for program-specific settings
--   - Status lifecycle: active, deprecated, disabled
--
-- Examples:
--   program_id: "fungible", name: "Fungible Token Program"
--   supported_standards: ["UNITS-FT", "ERC-3643"]
--   supported_operations: ["mint", "burn", "transfer", "freeze", "unfreeze", "lock", "unlock"]
-- =============================================================================
CREATE TABLE IF NOT EXISTS token_programs (
    id UUID PRIMARY KEY,                                        -- Internal PrimaryKey (UUIDv7)
    program_id VARCHAR UNIQUE NOT NULL,                         -- Program identifier (e.g., "fungible")
    name VARCHAR NOT NULL,                                      -- Display name
    description TEXT,                                           -- Program description
    version VARCHAR NOT NULL,                                   -- Program version (e.g., "1.0.0")
    supported_standards JSONB NOT NULL,                         -- Array of supported token standards
                                                                -- e.g., ["UNITS-FT", "ERC-3643", "ERC-20"]
    supported_operations JSONB NOT NULL,                        -- Array of supported operations
                                                                -- e.g., ["mint", "burn", "transfer", "freeze", "unfreeze", "lock", "unlock"]
    config JSONB,                                               -- Program-specific configuration
                                                                -- e.g., {"maxBatchSize": 100, "enableAuditLog": true}
    identities JSONB NOT NULL DEFAULT '[]'::jsonb,              -- Identity-based access control
                                                                -- e.g., [{"id": "<account_id>", "type": "owner"}]
                                                                -- Roles: owner, creator (any role grants identical rights)
                                                                -- Populated at Register time with caller as owner
    status VARCHAR NOT NULL DEFAULT 'active',                   -- Status: active, deprecated, disabled
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE token_programs IS 'Registry of available token programs. Token programs implement the TokenProgram interface and execute token operations. Each program declares its supported standards and operations.';

-- Indexes for token_programs
CREATE INDEX IF NOT EXISTS idx_token_programs_status ON token_programs(status);
CREATE INDEX IF NOT EXISTS idx_token_programs_supported_standards ON token_programs USING GIN(supported_standards);
CREATE INDEX IF NOT EXISTS idx_token_programs_supported_operations ON token_programs USING GIN(supported_operations);
CREATE INDEX IF NOT EXISTS idx_token_programs_identities ON token_programs USING GIN(identities);

-- =============================================================================
-- TOKEN CLASS CONFIGS TABLE
-- =============================================================================
-- Description:
--   Configuration mapping between token classes and their token programs.
--   Defines which program executes operations for each token class and
--   configures pre-hooks and post-hooks for the operation lifecycle.
--
-- Key Features:
--   - Maps token_class to program_id (which program handles operations)
--   - Pre-hooks run before operation execution (validation, rate limiting)
--   - Post-hooks run after execution (audit, notifications, analytics)
--   - Operation overrides for class-specific behavior
--   - Class-specific configuration
--
-- Note: Token fungibility is defined in token_classes.metadata.fungible boolean.
-- See tokens_transactions.sql for fungibility and token model documentation.
--
-- Hook Configuration:
--   pre_hooks/post_hooks example:
--   [{"hookId": "validation", "priority": 1, "enabled": true, "operations": ["mint", "transfer"]},
--    {"hookId": "audit-log", "priority": 10, "enabled": true}]
--
-- Design Notes:
--   - Hooks at token_class level (all tokens of same class share hooks)
--   - Priority determines execution order (lower = earlier)
--   - Operations array filters which operations trigger the hook (null = all)
-- =============================================================================
CREATE TABLE IF NOT EXISTS token_class_configs (
    id UUID PRIMARY KEY,                                        -- Internal PrimaryKey (UUIDv7)
    token_class VARCHAR UNIQUE NOT NULL,                        -- Token class identifier (reference to token_classes.token_class)
    token_class_id UUID NOT NULL,                               -- Reference to token_classes.id (no FK constraint)
    program_id VARCHAR NOT NULL,                                -- Program that handles this class (reference to token_programs.program_id)
    pre_hooks JSONB,                                            -- Pre-execution hooks
                                                                -- e.g., [{"hookId": "validation", "priority": 1, "enabled": true, "operations": ["mint"]}]
    post_hooks JSONB,                                           -- Post-execution hooks
                                                                -- e.g., [{"hookId": "audit-log", "priority": 1, "enabled": true}]
    operation_overrides JSONB,                                  -- Class-specific operation configurations
                                                                -- e.g., {"mint": {"requireApproval": true}, "transfer": {"maxUnits": "1000000"}}
    config JSONB,                                               -- Class-specific configuration
                                                                -- e.g., {"enableStateHistory": true, "stateCommitmentAlgorithm": "sha256"}
    identities JSONB NOT NULL DEFAULT '[]'::jsonb,              -- Identity-based access control (override)
                                                                -- Empty array = defer to parent token_class.identities
                                                                -- Non-empty = override; config row is authoritative
                                                                -- e.g., [{"id": "<account_id>", "type": "owner"}]
    status VARCHAR NOT NULL DEFAULT 'active',                   -- Status: active, inactive, suspended
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE token_class_configs IS 'Configuration mapping between token classes and their token programs. Defines pre-hooks (validation, rate limiting) and post-hooks (audit, notifications) for the operation lifecycle. Hooks configured at token_class level apply to all tokens of that class.';

-- Indexes for token_class_configs
CREATE INDEX IF NOT EXISTS idx_token_class_configs_token_class_id ON token_class_configs(token_class_id);
CREATE INDEX IF NOT EXISTS idx_token_class_configs_program_id ON token_class_configs(program_id);
CREATE INDEX IF NOT EXISTS idx_token_class_configs_status ON token_class_configs(status);
CREATE INDEX IF NOT EXISTS idx_token_class_configs_pre_hooks ON token_class_configs USING GIN(pre_hooks);
CREATE INDEX IF NOT EXISTS idx_token_class_configs_post_hooks ON token_class_configs USING GIN(post_hooks);
CREATE INDEX IF NOT EXISTS idx_token_class_configs_identities ON token_class_configs USING GIN(identities);


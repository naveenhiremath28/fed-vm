-- =============================================================================
-- ACCOUNTS TABLE
-- =============================================================================
-- Description:
--   Core identity table for all participants in the Finternet ecosystem.
--   Stores user and business accounts with their associated identifiers,
--   contact information, and integration details.
--
-- Key Features:
--   - Supports both individual and business entity types
--   - PII data is stored encrypted in vault with masked values for display
--   - Integrates with external identity providers (Keycloak, etc.)
--   - DID (Decentralized Identifier) for verifiable identity
--   - Cryptographic keys managed separately in key_references table
--
-- API: /v1/account/register, /v1/account/get, /v1/account/search
-- =============================================================================
CREATE TABLE accounts (
    account_id UUID PRIMARY KEY,  -- Internal PrimaryKey (UUIDv7)
    address VARCHAR UNIQUE NOT NULL,                        -- Primary Address (e.g., alice)
    name VARCHAR,                                           -- Full legal name or Business name
    email VARCHAR,                                          -- Masked email for display (e.g., "a***@example.com")
    mobile VARCHAR,                                         -- Masked mobile for display (e.g., "+1***1234")
    pii JSONB,                                              -- e.g., {"email_masked": "a***@example.com", "mobile_masked": "+9***3210", "email_encrypted": "vault:v1:WbwHDA", "mobile_encrypted": "vault:v1:Qz7Z1f1MgyqniYLkEFOxSprPJcW3u"}
    vault_entity_id VARCHAR,
    entity_type VARCHAR,                                    -- Entity type
    did VARCHAR UNIQUE,                                     -- Verifiable DID (did:...)
    -- Note: public_key column removed - keys are now managed separately in key_references table
    flags JSONB,                                            -- e.g., {isWhatsAppSendingAllowed: true, piiEncryptionEnabled: true, piiMaskingEnabled: true}
    integrations JSONB,                                     -- e.g., [{provider: 'KEYCLOAK', external_user_id: '...', linked_at: '...'}]
    contact_methods JSONB,                                  -- e.g., [{type: 'EMAIL', value: '...', verified: true, verified_at: '...'}]
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE accounts IS 'Core identity table for all participants in the Finternet ecosystem. Stores user and business accounts with DIDs, encrypted PII, and integration details. Created via /v1/account/register API.';

-- Create indexes for masked fields (used for searching)
CREATE INDEX idx_accounts_email ON accounts(email);
CREATE INDEX idx_accounts_mobile ON accounts(mobile);

-- Composite indexes for frequently queried field combinations
-- Improves query performance on combined lookups (email + mobile, vault_entity_id + did, address + entity_type)
CREATE INDEX idx_account_email_mobile ON accounts(email, mobile);
CREATE INDEX idx_account_vault_entity_did ON accounts(vault_entity_id, did);
CREATE INDEX idx_account_address_entity_type ON accounts(address, entity_type);

-- =============================================================================
-- KEY REFERENCES TABLE
-- =============================================================================
-- Description:
--   Cryptographic key metadata for accounts. Keys are stored securely in
--   vault, and this table maintains references and public key information.
--
-- Key Features:
--   - Supports multiple key types (Ethereum, Solana, etc.)
--   - Stores public key in hex format and derived blockchain address
--   - Key name is an opaque reference to the actual key in vault
--   - One account can have multiple keys of different types
--
-- Relationships:
--   - Linked to accounts table via account_id (with FK constraint)
-- =============================================================================
CREATE TABLE key_references (
    id UUID PRIMARY KEY,                                    -- Unique identifier for the key reference
    account_id UUID NOT NULL REFERENCES accounts(account_id) ON DELETE CASCADE,
    key_type VARCHAR NOT NULL,                              -- Type of key: 'ethereum', 'solana', etc.
    key_name VARCHAR UNIQUE NOT NULL,                       -- Vault key name (opaque reference)
    public_key_hex VARCHAR NOT NULL,                        -- Public key in hexadecimal format
    address VARCHAR NOT NULL,                               -- Derived blockchain address
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE key_references IS 'Cryptographic key metadata for accounts. Stores references to keys in vault (Ethereum, Solana, etc.) with public keys and derived blockchain addresses. Linked to accounts table.';

-- Create indexes for key_references
CREATE INDEX idx_key_ref_account ON key_references(account_id);
CREATE INDEX idx_key_ref_account_type ON key_references(account_id, key_type);
CREATE INDEX idx_key_ref_address ON key_references(address);

-- TODO: Add JSONLD validation for flags field
-- TODO: Implement flag-based encryption/masking logic in application layer
-- TODO: Consider adding constraints for encrypted fields when encryption flag is enabled

-- =============================================================================
-- CHAIN REGISTRY TABLE
-- =============================================================================
-- Description:
--   Registry of blockchain networks supported by the Finternet platform.
--   Captures network identity and metadata only — adapter routing is managed
--   separately in the adapter_registry table.
--
-- Key Features:
--   - CAIP-2 network identifiers (e.g., "eip155:1" for Ethereum Mainnet)
--   - Chain family grouping (evm, solana, cosmos, substrate)
--   - Extensible metadata (icons, explorers, native currency, etc.)
--   - Testnet/mainnet distinction
--
-- API: /v1/registry/chains/register, /v1/registry/chains/update,
--      /v1/registry/chains/get, /v1/registry/chains/search
--
-- Examples:
--   network_id: "eip155:1", name: "Ethereum Mainnet", chain_family: "evm"
--   network_id: "eip155:137", name: "Polygon Mainnet", chain_family: "evm"
--   network_id: "solana:mainnet", name: "Solana Mainnet", chain_family: "solana"
--
-- metadata JSONB sample:
--   {
--     "iconUrl": "https://assets.finternet.io/chains/ethereum.svg",
--     "explorers": [
--       {"name": "Etherscan", "url": "https://etherscan.io", "type": "primary"}
--     ],
--     "nativeCurrency": {"name": "Ether", "symbol": "ETH", "decimals": 18},
--     "blockTime": 12
--   }
-- =============================================================================
CREATE TABLE IF NOT EXISTS chain_registry (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    network_id      VARCHAR(64) NOT NULL UNIQUE,    -- CAIP-2 chain identifier (e.g., "eip155:1")
    name            VARCHAR(128) NOT NULL,           -- Human-readable name (e.g., "Ethereum Mainnet")
    chain_family    VARCHAR(32) NOT NULL,            -- Protocol family: evm, solana, cosmos, substrate
    is_testnet      BOOLEAN NOT NULL DEFAULT false,  -- Whether this is a test network
    status          VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',  -- Registry status: ACTIVE, INACTIVE, DEPRECATED
    metadata        JSONB NOT NULL DEFAULT '{}',     -- Extensible: icon, explorers, native currency, block time, etc.
    identities      JSONB NOT NULL DEFAULT '[]'::jsonb,  -- Identity-based access control
                                                    -- e.g., [{"id": "<account_id>", "type": "owner"}]
                                                    -- Any identity role grants read + manage rights
                                                    -- Delegation via chain:UUID label (view/manage)
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE chain_registry IS 'Registry of blockchain networks (identity and metadata only). Adapter routing is managed via adapter_registry. Managed via /v1/registry/chains/* endpoints.';
COMMENT ON COLUMN chain_registry.network_id IS 'CAIP-2 chain identifier (e.g., eip155:1 for Ethereum Mainnet, eip155:137 for Polygon)';
COMMENT ON COLUMN chain_registry.chain_family IS 'Protocol family grouping: evm, solana, cosmos, substrate';
COMMENT ON COLUMN chain_registry.metadata IS 'Extensible metadata: iconUrl, explorers, nativeCurrency, blockTime, etc.';
COMMENT ON COLUMN chain_registry.identities IS 'Identity-based access control. Any role in array grants full access. Delegation via chain:UUID label.';

-- Indexes for chain_registry
CREATE INDEX IF NOT EXISTS idx_chain_registry_chain_family ON chain_registry(chain_family);
CREATE INDEX IF NOT EXISTS idx_chain_registry_status ON chain_registry(status);
CREATE INDEX IF NOT EXISTS idx_chain_registry_is_testnet ON chain_registry(is_testnet);
CREATE INDEX IF NOT EXISTS idx_chain_registry_identities ON chain_registry USING GIN(identities);


-- =============================================================================
-- WALLET PROVIDER REGISTRY TABLE
-- =============================================================================
-- Description:
--   Policy allow-list for wallet applications on the Finternet platform.
--   Not enforced by UNITS directly — consumed by App Backends to filter
--   wallet options presented to users.
--
-- Key Features:
--   - Uses rdns (EIP-6963 standard) as the universal, library-agnostic identifier
--   - Status lifecycle: ACTIVE, INACTIVE, BLOCKED (regulatory action)
--   - Supported chains list for filtering
--   - Extensible metadata (icon, website, platforms, deep links)
--
-- API: /v1/registry/wallets/register, /v1/registry/wallets/update,
--      /v1/registry/wallets/get, /v1/registry/wallets/search
--
-- Examples:
--   name: "MetaMask", rdns: "io.metamask"
--   name: "Coinbase Wallet", rdns: "com.coinbase.wallet"
--   name: "Trust Wallet", rdns: "com.trustwallet.app"
--
-- metadata JSONB sample:
--   {
--     "iconUrl": "https://assets.finternet.io/wallets/metamask.svg",
--     "website": "https://metamask.io",
--     "description": "A crypto wallet & gateway to blockchain apps",
--     "platforms": ["browser", "mobile"],
--     "deepLink": "metamask://",
--     "universalLink": "https://metamask.app.link/"
--   }
-- =============================================================================
CREATE TABLE IF NOT EXISTS wallet_provider_registry (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name             VARCHAR(128) NOT NULL,                          -- Display name (e.g., "MetaMask")
    rdns             VARCHAR(128) NOT NULL UNIQUE,                   -- EIP-6963 reverse domain (e.g., "io.metamask") - library-agnostic
    status           VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',          -- Status: ACTIVE, INACTIVE, BLOCKED
    supported_chains JSONB DEFAULT '[]',                             -- CAIP-2 chain IDs: ["eip155:1", "eip155:137", ...]
    metadata         JSONB NOT NULL DEFAULT '{}',                    -- Extensible: icon, website, platforms, deep links, etc.
    identities       JSONB NOT NULL DEFAULT '[]'::jsonb,             -- Identity-based access control
                                                                     -- e.g., [{"id": "<account_id>", "type": "owner"}]
                                                                     -- Any identity role grants read + manage rights
                                                                     -- Delegation via wallet:UUID label (view/manage)
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE wallet_provider_registry IS 'Policy allow-list for wallet applications. Uses EIP-6963 rdns as universal identifier. Consumed by App Backends, not enforced by UNITS. Managed via /v1/registry/wallets/* endpoints.';
COMMENT ON COLUMN wallet_provider_registry.rdns IS 'EIP-6963 reverse domain identifier (e.g., io.metamask). Library-agnostic, works across WalletConnect, injected providers, etc.';
COMMENT ON COLUMN wallet_provider_registry.status IS 'ACTIVE = allowed, INACTIVE = temporarily disabled, BLOCKED = regulatory action';
COMMENT ON COLUMN wallet_provider_registry.supported_chains IS 'CAIP-2 chain IDs this wallet supports. Used for filtering by App Backend.';
COMMENT ON COLUMN wallet_provider_registry.metadata IS 'Extensible metadata: iconUrl, website, description, platforms, deepLink, universalLink, etc.';
COMMENT ON COLUMN wallet_provider_registry.identities IS 'Identity-based access control. Any role in array grants full access. Delegation via wallet:UUID label.';

-- Indexes for wallet_provider_registry
CREATE INDEX IF NOT EXISTS idx_wallet_provider_registry_status ON wallet_provider_registry(status);
CREATE INDEX IF NOT EXISTS idx_wallet_provider_registry_supported_chains ON wallet_provider_registry USING GIN(supported_chains jsonb_path_ops);
CREATE INDEX IF NOT EXISTS idx_wallet_provider_registry_identities ON wallet_provider_registry USING GIN(identities);


-- =============================================================================
-- PUBLIC KEY REGISTRY TABLE
-- =============================================================================
-- Description:
--   Cryptographic identity mapping: account -> public key -> derived on-chain address.
--   Key provider / wallet app metadata stays in the App Backend (linked_wallets table).
--   Address is derived by the server at registration time:
--     EVM (eip155:*):    0x + keccak256(uncompressed_pubkey[1:])[12:]  (go-ethereum crypto.PubkeyToAddress)
--     Solana (solana:*): base58-encoded Ed25519 public key (address IS the pubkey)
--
-- Key Features:
--   - One account can have multiple keys per chain
--   - Exactly one primary key per account per chain (enforced by partial unique index)
--   - Address derived server-side and stored for query efficiency
--   - No key_provider or status — simplified cryptographic identity only
--
-- API: /v1/account/keys/register, /v1/account/keys/remove,
--      /v1/account/keys/get, /v1/account/keys/search
-- =============================================================================
CREATE TABLE IF NOT EXISTS public_key_registry (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id  UUID NOT NULL,              -- references accounts.id (no FK enforced; denormalized model)
    chain_id    VARCHAR(64) NOT NULL,        -- CAIP-2: "eip155:1"
    public_key  VARCHAR(512) NOT NULL,       -- hex-encoded public key
    address     VARCHAR(255) NOT NULL,       -- derived on-chain address (stored for query efficiency)
    is_primary  BOOLEAN NOT NULL DEFAULT false,  -- primary key for recipient resolution fallback
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE(account_id, chain_id, address)
);

COMMENT ON TABLE public_key_registry IS 'Maps accounts to on-chain public keys. Address is derived server-side. Managed via /v1/account/keys/* endpoints.';
COMMENT ON COLUMN public_key_registry.public_key IS 'Hex-encoded public key. EVM: uncompressed (04...) or compressed (02/03...). Solana: base58 Ed25519 key.';
COMMENT ON COLUMN public_key_registry.address IS 'Derived on-chain address. EVM: checksummed 0x+20bytes. Solana: base58 pubkey (address = pubkey for Ed25519).';
COMMENT ON COLUMN public_key_registry.is_primary IS 'Primary key for this account on this chain. Used as recipient resolution fallback in proxy transfers.';

CREATE INDEX IF NOT EXISTS idx_public_key_registry_account_chain ON public_key_registry(account_id, chain_id);
CREATE INDEX IF NOT EXISTS idx_public_key_registry_address ON public_key_registry(address);

-- Enforce one primary key per account per chain
CREATE UNIQUE INDEX IF NOT EXISTS uq_public_key_registry_primary
    ON public_key_registry(account_id, chain_id)
    WHERE is_primary = true;


-- =============================================================================
-- ADAPTER REGISTRY TABLE
-- =============================================================================
-- Description:
--   Registry of adapter service instances. Each row is one adapter that
--   declares the set of chains it supports via chain_ids[].
--
--   The AdapterOrchestrator queries this table to find the highest-priority
--   active adapter that covers the requested chain_id.
--
--   Multiple adapters may cover the same chain (priority-based failover,
--   future: weighted routing, A/B testing, cost/latency-based selection).
--
-- Key Features:
--   - One row per adapter instance (not per chain)
--   - chain_ids TEXT[] — all CAIP-2 chains this adapter handles
--   - type column for future non-chain adapters (e.g. "oracle", "indexer")
--   - config JSONB holds adapter-specific settings (url, apiKey, timeout, etc.)
--   - Priority-based selection (higher value = preferred)
--   - Active/inactive flag for zero-downtime rotation
--
-- config JSONB sample (chain adapter):
--   {"url": "http://chain-adapter:3500", "apiKey": "...", "timeoutMs": 5000}
--
-- Relationship to chain_registry:
--   chain_registry holds network identity and metadata.
--   adapter_registry is the operational routing table — adapter config lives here.
-- =============================================================================
CREATE TABLE IF NOT EXISTS adapter_registry (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    adapter_id VARCHAR(128) NOT NULL UNIQUE,               -- Stable programmatic identifier (e.g., "alchemy_chain_adapter")
    name       VARCHAR(128) NOT NULL,                      -- Human-readable adapter name
    type       VARCHAR(32) NOT NULL DEFAULT 'chain',       -- Adapter type: "chain" (future: "oracle", "indexer")
    chain_ids  TEXT[] NOT NULL DEFAULT '{}',               -- CAIP-2 chain IDs this adapter handles
    priority   INT NOT NULL DEFAULT 0,                     -- Higher priority = preferred
    active     BOOLEAN NOT NULL DEFAULT true,
    config     JSONB NOT NULL DEFAULT '{}',                -- url (required), apiKey, timeoutMs, etc.
    identities JSONB NOT NULL DEFAULT '[]'::jsonb,        -- Identity-based access control
                                                          -- e.g., [{"id": "<account_id>", "type": "owner"}]
                                                          -- Any identity role grants read + manage rights
                                                          -- Delegation via adapter:UUID label (view/manage)
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE adapter_registry IS 'Registry of adapter service instances. Each adapter declares the chains it supports via chain_ids[]. Queried by AdapterOrchestrator for priority-based routing.';
COMMENT ON COLUMN adapter_registry.adapter_id IS 'Stable programmatic identifier (e.g., "alchemy_chain_adapter"). Unique key for upsert-safe seeding.';
COMMENT ON COLUMN adapter_registry.name IS 'Human-readable adapter name (e.g., "Alchemy Chain Adapter")';
COMMENT ON COLUMN adapter_registry.type IS 'Adapter category. Currently "chain" for chain RPC adapters.';
COMMENT ON COLUMN adapter_registry.chain_ids IS 'CAIP-2 chain IDs this adapter handles (e.g., {eip155:1, eip155:8453, solana:mainnet})';
COMMENT ON COLUMN adapter_registry.priority IS 'Selection priority — higher value wins. Ties broken by id.';
COMMENT ON COLUMN adapter_registry.config IS 'Adapter-specific configuration: url (required), apiKey, timeoutMs, etc.';
COMMENT ON COLUMN adapter_registry.identities IS 'Identity-based access control. Any role in array grants full access. Delegation via adapter:UUID label.';

-- GIN index enables fast array containment queries: chain_ids @> ARRAY['eip155:1']
CREATE INDEX IF NOT EXISTS idx_adapter_registry_chain_ids ON adapter_registry USING GIN(chain_ids);
CREATE INDEX IF NOT EXISTS idx_adapter_registry_type ON adapter_registry(type) WHERE active = true;
CREATE INDEX IF NOT EXISTS idx_adapter_registry_identities ON adapter_registry USING GIN(identities);

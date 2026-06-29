-- =============================================================================
-- 02: TOKEN CLASSES AND CONFIGS
-- =============================================================================
-- Run after 01-token-programs.sql to create token class definitions.
-- Includes both token_classes and token_class_configs tables.
--
-- Token Classes:
--   Proxy Assets (PROXY-FT / stables program):
--     - USDC  - USD Coin (Circle)
--     - USDT  - Tether USD
--     - EURC  - Euro Coin (Circle)
--     - ETH   - Ether (via WETH ERC-20)
--     - SOL   - Solana (native SOL)
--     - BTC   - Bitcoin (via WBTC / cbBTC)
--     - DAI   - DAI Stablecoin (Sky Protocol, formerly MakerDAO)
--     - PYUSD - PayPal USD (Paxos)
--     - FDUSD - First Digital USD
--     - USDe  - Ethena USDe
--     - USDS  - Sky Dollar (successor to DAI)
--     - GHO   - Aave GHO
--     - RLUSD - Ripple USD
--     - FRAX  - Frax
--     - USDP  - Pax Dollar (Paxos)
--     - GUSD  - Gemini Dollar
--     - crvUSD - Curve USD
--     - LUSD  - Liquity USD
--     - TUSD  - TrueUSD
--     - XSGD  - StraitsX SGD
--     - EURS  - STASIS Euro
--     - GYEN  - GMO JPY
--
--   Native UNITS tokens (fungible program):
--     - NFH-T - Network for Humanities Token (with supply/balance constraints)
--
--   Credential tokens (credential program):
--     - CREDENTIAL - W3C Verifiable Credential (Soulbound)
--
--   Loan Pool NFT tokens (loan-pool-nft-program):
--     - LOAN-POOL - Generic securitisation loan pool (PTC, DA, etc.)
--
-- contractIds: CAIP-2 chain ID → deployed contract address for proxy assets.
-- Usage: psql $DATABASE_URL -f scripts/seed/02-token-classes.sql
-- =============================================================================

-- =============================================================================
-- TOKEN CLASSES — Proxy Assets (PROXY-FT)
-- =============================================================================

-- 1. USDC — USD Coin (Circle)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000010'::UUID,
    'USDC',
    'PROXY-FT',
    'USD Coin',
    'Circle USD stablecoin backed 1:1 by USD reserves. Regulated and audited.',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$", "description": "On-chain balance in smallest unit (6 decimals)"},
            "chainId":  {"type": "string", "description": "CAIP-2 chain ID where this balance is held"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 6,
        "symbol": "USDC",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48",
            "eip155:8453":      "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913",
            "eip155:11155111":  "0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238",
            "eip155:84532":     "0x036CbD53842c5426634e7929541eC2318f3dCF7e",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v",
            "solana:EtWTRABZaYq6iMfeYKouRu166VU2xqa1wcaWoxPkrZBG":    "4zMMC9srt5Ri5X14GAgXhaHii3GnPAEERYPJgZJDncDU"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- 2. USDT — Tether USD
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000011'::UUID,
    'USDT',
    'PROXY-FT',
    'Tether USD',
    'Tether USD stablecoin. Largest stablecoin by market cap, deployed on multiple chains.',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$"},
            "chainId":  {"type": "string"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 6,
        "symbol": "USDT",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xdAC17F958D2ee523a2206206994597C13D831ec7",
            "eip155:8453":      "0xfde4C96c8593536E31F229EA8f37b2ADa2699bb2",
            "eip155:11155111":  "0xaA8E23Fb1079EA71e0a56F48a2aA51851D8433D0",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "Es9vMFrzaCERmJfrF4H2FYD4KCoNkY11McCe8BenwNYB",
            "solana:EtWTRABZaYq6iMfeYKouRu166VU2xqa1wcaWoxPkrZBG":    "EJwZgeZrdC8TXTQbQBoL6bfuAnFUUy1PVCMB4DYPzVaS"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- 3. EURC — Euro Coin (Circle)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000012'::UUID,
    'EURC',
    'PROXY-FT',
    'Euro Coin',
    'Circle Euro stablecoin backed 1:1 by EUR reserves. MiCA-regulated.',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$"},
            "chainId":  {"type": "string"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 6,
        "symbol": "EURC",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x1aBaEA1f7C830bD89Acc67eC4af516284b1bC33c",
            "eip155:8453":      "0x60a3E35Cc302bFA44Cb288Bc5a4F316Fdb1adb42",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "HzwqbKZw8HxMN6bF2yFZNrht3c2iXXzpKcFu7uBEDKtr"
        },
        "valuation": {"parValue": "1", "currency": "EUR", "region": "EU", "compliance": "MiCA"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- 4. ETH — Ether
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000013'::UUID,
    'ETH',
    'PROXY-FT',
    'Ether',
    'Ether — native currency of Ethereum. Represented as WETH (ERC-20) for token composability on EVM chains.',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$"},
            "chainId":  {"type": "string"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "ETH",
        "fungible": true,
        "category": "native_asset",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2",
            "eip155:8453":      "0x4200000000000000000000000000000000000006",
            "eip155:11155111":  "0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9",
            "eip155:84532":     "0x4200000000000000000000000000000000000006",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "7vfCXTUXx5WJV5JADk17DUJ4ksgau7utNKj4b963voxs"
        },
        "valuation": {"parValue": null, "currency": "ETH", "region": "global", "compliance": null}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- 5. SOL — Solana
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000014'::UUID,
    'SOL',
    'PROXY-FT',
    'Solana',
    'SOL — native currency of the Solana blockchain. Uses the wrapped SOL SPL address for token operations.',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$"},
            "chainId":  {"type": "string"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 9,
        "symbol": "SOL",
        "fungible": true,
        "category": "native_asset",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "So11111111111111111111111111111111111111112",
            "solana:EtWTRABZaYq6iMfeYKouRu166VU2xqa1wcaWoxPkrZBG":    "So11111111111111111111111111111111111111112",
            "eip155:1":         "0xD31a59c85ae9D8edEFeC411D448f05086951E2f5"
        },
        "valuation": {"parValue": null, "currency": "SOL", "region": "global", "compliance": null}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- 6. BTC — Bitcoin
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000015'::UUID,
    'BTC',
    'PROXY-FT',
    'Bitcoin',
    'Bitcoin — represented as WBTC on Ethereum, cbBTC on Base (Coinbase), and Wormhole-bridged BTC on Solana.',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$"},
            "chainId":  {"type": "string"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 8,
        "symbol": "BTC",
        "fungible": true,
        "category": "native_asset",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599",
            "eip155:8453":      "0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "3NZ9JMVBmGAqocybic2c7LQCJScmgsAZ6vQqTDzcqmJh"
        },
        "valuation": {"parValue": null, "currency": "BTC", "region": "global", "compliance": null}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- 7. DAI — DAI Stablecoin (Sky Protocol)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000016'::UUID,
    'DAI',
    'PROXY-FT',
    'DAI Stablecoin',
    'Decentralized USD stablecoin soft-pegged to $1. Over-collateralized by on-chain assets. Maintained by Sky Protocol (formerly MakerDAO).',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$"},
            "chainId":  {"type": "string"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "DAI",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x6B175474E89094C44Da98b954EedeAC495271d0F",
            "eip155:8453":      "0x50c5725949A6F0c72E6C4a641F24049A917DB0Cb",
            "eip155:11155111":  "0x3e622317f8C93f7328350cF0B56d9eD4C620C5d6"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "decentralized"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- =============================================================================
-- TOKEN CLASSES — Native UNITS Tokens (fungible)
-- =============================================================================

-- 8. NFH-T — Network for Humanities Token (with supply and balance constraints)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000017'::UUID,
    'NFH-T',
    'UNITS-FT',
    'Network for Humanities Token',
    'Token for the Network for Humanities project with supply and balance constraints',
    '{
        "type": "object",
        "properties": {
            "supply": {
                "type": "object",
                "properties": {
                    "total": {"type": "string", "pattern": "^[0-9]+$"},
                    "circulating": {"type": "string", "pattern": "^[0-9]+$"}
                }
            }
        },
        "required": ["supply"]
    }'::JSONB,
    '[]'::JSONB,
    '{"decimals": 2, "symbol": "NFH", "fungible": true, "category": "utility", "transferable": true, "divisible": true, "burnable": true, "revocable": false, "soulbound": false, "maxSupply": "100000000000", "minBalance": "10000", "valuation": {"parValue": "0", "currency": null, "region": "global", "compliance": null}}'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    schema     = EXCLUDED.schema,
    identities = EXCLUDED.identities,
    metadata   = EXCLUDED.metadata,
    updated_at = NOW();

-- =============================================================================
-- TOKEN CLASSES — Credential Tokens (Soulbound)
-- =============================================================================

-- 9. CREDENTIAL — W3C Verifiable Credential (Soulbound Token)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000018'::UUID,
    'CREDENTIAL',
    'UNITS-CREDENTIAL',
    'Verifiable Credential',
    'W3C Verifiable Credential - Soulbound Token for identity documents and verifiable claims',
    '{
        "$schema": "https://json-schema.org/draft/2020-12/schema",
        "type": "object",
        "required": ["verifiableCredential"],
        "properties": {
            "verifiableCredential": {
                "type": "object",
                "required": ["@context", "type", "issuer", "credentialSubject"],
                "properties": {
                    "@context": {"type": "array"},
                    "id": {"type": "string"},
                    "type": {"type": "array"},
                    "issuer": {"type": ["string", "object"]},
                    "validFrom": {"type": "string", "format": "date-time"},
                    "validUntil": {"type": "string", "format": "date-time"},
                    "credentialSubject": {"type": "object"},
                    "credentialStatus": {"type": "object"},
                    "evidence": {"type": "array"}
                }
            }
        }
    }'::JSONB,
    '[]'::JSONB,
    '{
        "fungible": false,
        "symbol": "CRED",
        "category": "credential",
        "transferable": false,
        "divisible": false,
        "burnable": false,
        "revocable": true,
        "soulbound": true,
        "defaultValidityDays": 365
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    schema     = EXCLUDED.schema,
    identities = EXCLUDED.identities,
    metadata   = EXCLUDED.metadata,
    updated_at = NOW();

-- =============================================================================
-- TOKEN CLASSES — PYUSD (PayPal USD) — inserted separately for clean ordering
-- =============================================================================

-- 10. PYUSD — PayPal USD
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000019'::UUID,
    'PYUSD',
    'PROXY-FT',
    'PayPal USD',
    'PayPal USD stablecoin issued by Paxos Trust Company on behalf of PayPal. Pegged 1:1 to USD.',
    '{
        "type": "object",
        "properties": {
            "balance":  {"type": "string", "pattern": "^[0-9]+$"},
            "chainId":  {"type": "string"}
        },
        "required": ["balance", "chainId"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 6,
        "symbol": "PYUSD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x6c3ea9036406852006290770BEDfcAbA0e23A0e8",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "2b1kV6DkPAnxd5ixfnxCpjxmKwqjjaYmCZfHsFu24GXo"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "US", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- =============================================================================
-- TOKEN CLASSES — Additional Stablecoins (PROXY-FT)
-- =============================================================================

-- 11. FDUSD — First Digital USD
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-00000000001b'::UUID,
    'FDUSD',
    'PROXY-FT',
    'First Digital USD',
    'First Digital USD stablecoin issued by First Digital Labs (Hong Kong). Pegged 1:1 to USD.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "FDUSD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xc5f0f7b66764F6ec8C8Dff7BA683102295E16409",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "9zNQRsGLjNKwCUU5Gq5LR8beUCPzQMVMqKAi3SSZh54u"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "HK", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 12. USDe — Ethena USDe
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-00000000001c'::UUID,
    'USDe',
    'PROXY-FT',
    'Ethena USDe',
    'Ethena USDe — synthetic dollar backed by delta-neutral hedging of staked ETH positions.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "USDe",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x4c9EDD5852cd905f086C759E8383e09bff1E68B3",
            "eip155:8453":      "0x5d3a1Ff2b6BAb83b63cd9AD0787074081a52ef34",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "DEkqHyPN7GMRJ5cArtQFAWefqbZb33Hyf6s5iCwjEonT"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "decentralized"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 13. USDS — Sky Dollar (successor to DAI)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-00000000001d'::UUID,
    'USDS',
    'PROXY-FT',
    'Sky Dollar',
    'USDS — upgraded stablecoin from Sky Protocol (formerly MakerDAO). Successor to DAI with enhanced features.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "USDS",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xdC035D45d973E3EC169d2276DDab16f1e407384F",
            "eip155:8453":      "0x820C137fa70C8691f0e44Dc420a5e53c168921Dc",
            "solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp":   "USDSwr9ApdHk5bvJKMjzff41FfuX8bSxdKcR81vTwcA"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "decentralized"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 14. GHO — Aave GHO
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-00000000001e'::UUID,
    'GHO',
    'PROXY-FT',
    'Aave GHO',
    'GHO — decentralized stablecoin issued by the Aave DAO. Over-collateralized by Aave lending positions.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "GHO",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x40D16FC0246aD3160Ccc09B8D0D3A2cD28aE6C2f"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "decentralized"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 15. RLUSD — Ripple USD
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-00000000001f'::UUID,
    'RLUSD',
    'PROXY-FT',
    'Ripple USD',
    'RLUSD — USD stablecoin issued by Standard Custody & Trust Company (Ripple subsidiary). NYDFS-regulated.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "RLUSD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x8292Bb45bf1Ee4d140127049757C2E0fF06317eD"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "US", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 16. FRAX — Frax
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000030'::UUID,
    'FRAX',
    'PROXY-FT',
    'Frax',
    'Frax — hybrid algorithmic/collateralized stablecoin by Frax Finance. Transitioning to fully collateralized frxUSD.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "FRAX",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x853d955aCEf822Db058eb8505911ED77F175b99e"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "decentralized"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 17. USDP — Pax Dollar (Paxos)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000031'::UUID,
    'USDP',
    'PROXY-FT',
    'Pax Dollar',
    'Pax Dollar — USD stablecoin issued by Paxos Trust Company. NYDFS-regulated, backed 1:1 by USD reserves.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "USDP",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x8E870D67F660D95d5be530380D0eC0bd388289E1"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "US", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 18. GUSD — Gemini Dollar
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000032'::UUID,
    'GUSD',
    'PROXY-FT',
    'Gemini Dollar',
    'Gemini Dollar — USD stablecoin issued by Gemini Trust Company. NYDFS-regulated.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 2,
        "symbol": "GUSD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x056Fd409E1d7A124BD7017459dFEa2F387b6d5Cd"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "US", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 19. crvUSD — Curve USD
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000033'::UUID,
    'crvUSD',
    'PROXY-FT',
    'Curve USD',
    'crvUSD — over-collateralized stablecoin by Curve Finance with LLAMMA soft-liquidation mechanism.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "crvUSD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xf939E0A03FB07F59A73314E73794Be0E57ac1b4E",
            "eip155:8453":      "0x417Ac0e078398C154EdFadD9Ef675d30Be60Af93"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "decentralized"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 20. LUSD — Liquity USD
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000034'::UUID,
    'LUSD',
    'PROXY-FT',
    'Liquity USD',
    'LUSD — decentralized stablecoin by Liquity Protocol. Over-collateralized by ETH with no governance.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "LUSD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x5f98805A4E8be255a32880FDeC7F6728C6568bA0"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "decentralized"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 21. TUSD — TrueUSD
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000035'::UUID,
    'TUSD',
    'PROXY-FT',
    'TrueUSD',
    'TrueUSD — fiat-backed USD stablecoin issued by Archblock (formerly TrueCoin).',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 18,
        "symbol": "TUSD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x0000000000085d4780B73119b644AE5ecd22b376"
        },
        "valuation": {"parValue": "1", "currency": "USD", "region": "global", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- =============================================================================
-- TOKEN CLASSES — Non-USD Stablecoins (PROXY-FT)
-- =============================================================================

-- 22. XSGD — StraitsX Singapore Dollar
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000036'::UUID,
    'XSGD',
    'PROXY-FT',
    'StraitsX SGD',
    'XSGD — Singapore Dollar stablecoin issued by StraitsX (Xfers Pte Ltd). MAS-regulated.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 6,
        "symbol": "XSGD",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0x70e8dE73cE538DA2bEEd35d14187F6959a8ecA96"
        },
        "valuation": {"parValue": "1", "currency": "SGD", "region": "SG", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 23. EURS — STASIS Euro
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000037'::UUID,
    'EURS',
    'PROXY-FT',
    'STASIS Euro',
    'EURS — Euro-backed stablecoin issued by STASIS. Collateralized 1:1 by EUR reserves.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 2,
        "symbol": "EURS",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xdB25f211AB05b1c97D595516F45794528a807ad8"
        },
        "valuation": {"parValue": "1", "currency": "EUR", "region": "EU", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- 24. GYEN — GMO JPY
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000038'::UUID,
    'GYEN',
    'PROXY-FT',
    'GMO Japanese Yen',
    'GYEN — Japanese Yen stablecoin issued by GMO-Z.com Trust Company. NYDFS-regulated.',
    '{"type": "object", "properties": {"balance": {"type": "string", "pattern": "^[0-9]+$"}, "chainId": {"type": "string"}}, "required": ["balance", "chainId"]}'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 6,
        "symbol": "GYEN",
        "fungible": true,
        "category": "stablecoin",
        "transferable": true,
        "divisible": true,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "proxyFor": "native",
        "contractIds": {
            "eip155:1":         "0xC08512927D12348F6620a698105e1BAac6EcD911"
        },
        "valuation": {"parValue": "1", "currency": "JPY", "region": "JP", "compliance": "regulated"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard, name = EXCLUDED.name, description = EXCLUDED.description,
    schema = EXCLUDED.schema, identities = EXCLUDED.identities, metadata = EXCLUDED.metadata, updated_at = NOW();

-- =============================================================================
-- TOKEN CLASS CONFIGS — Proxy Assets (stables program)
-- =============================================================================

INSERT INTO token_class_configs (
    id, token_class, token_class_id, program_id, pre_hooks, post_hooks, operation_overrides, config, status
) VALUES
    -- USDC: sha256, full state commitment
    ('01938000-0000-7000-8000-000000000020'::UUID, 'USDC', '01938000-0000-7000-8000-000000000010'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- USDT: sha256
    ('01938000-0000-7000-8000-000000000021'::UUID, 'USDT', '01938000-0000-7000-8000-000000000011'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- EURC: sha256
    ('01938000-0000-7000-8000-000000000022'::UUID, 'EURC', '01938000-0000-7000-8000-000000000012'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- ETH: blake3 (high-throughput asset)
    ('01938000-0000-7000-8000-000000000023'::UUID, 'ETH', '01938000-0000-7000-8000-000000000013'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "blake3"}'::JSONB, 'active'),

    -- SOL: blake3
    ('01938000-0000-7000-8000-000000000024'::UUID, 'SOL', '01938000-0000-7000-8000-000000000014'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "blake3"}'::JSONB, 'active'),

    -- BTC: sha256 (compliance-grade for high-value asset)
    ('01938000-0000-7000-8000-000000000025'::UUID, 'BTC', '01938000-0000-7000-8000-000000000015'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- DAI: sha256
    ('01938000-0000-7000-8000-000000000026'::UUID, 'DAI', '01938000-0000-7000-8000-000000000016'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- PYUSD: sha256 (regulated)
    ('01938000-0000-7000-8000-000000000029'::UUID, 'PYUSD', '01938000-0000-7000-8000-000000000019'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- FDUSD: sha256 (regulated)
    ('01938000-0000-7000-8000-00000000002b'::UUID, 'FDUSD', '01938000-0000-7000-8000-00000000001b'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- USDe: sha256
    ('01938000-0000-7000-8000-00000000002c'::UUID, 'USDe', '01938000-0000-7000-8000-00000000001c'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- USDS: sha256
    ('01938000-0000-7000-8000-00000000002d'::UUID, 'USDS', '01938000-0000-7000-8000-00000000001d'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- GHO: sha256
    ('01938000-0000-7000-8000-00000000002e'::UUID, 'GHO', '01938000-0000-7000-8000-00000000001e'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- RLUSD: sha256 (regulated)
    ('01938000-0000-7000-8000-00000000002f'::UUID, 'RLUSD', '01938000-0000-7000-8000-00000000001f'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- FRAX: sha256
    ('01938000-0000-7000-8000-000000000040'::UUID, 'FRAX', '01938000-0000-7000-8000-000000000030'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- USDP: sha256 (regulated)
    ('01938000-0000-7000-8000-000000000041'::UUID, 'USDP', '01938000-0000-7000-8000-000000000031'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- GUSD: sha256 (regulated)
    ('01938000-0000-7000-8000-000000000042'::UUID, 'GUSD', '01938000-0000-7000-8000-000000000032'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- crvUSD: sha256
    ('01938000-0000-7000-8000-000000000043'::UUID, 'crvUSD', '01938000-0000-7000-8000-000000000033'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- LUSD: sha256
    ('01938000-0000-7000-8000-000000000044'::UUID, 'LUSD', '01938000-0000-7000-8000-000000000034'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- TUSD: sha256 (regulated)
    ('01938000-0000-7000-8000-000000000045'::UUID, 'TUSD', '01938000-0000-7000-8000-000000000035'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- XSGD: sha256 (regulated)
    ('01938000-0000-7000-8000-000000000046'::UUID, 'XSGD', '01938000-0000-7000-8000-000000000036'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- EURS: sha256 (regulated)
    ('01938000-0000-7000-8000-000000000047'::UUID, 'EURS', '01938000-0000-7000-8000-000000000037'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active'),

    -- GYEN: sha256 (regulated)
    ('01938000-0000-7000-8000-000000000048'::UUID, 'GYEN', '01938000-0000-7000-8000-000000000038'::UUID, 'stables',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256"}'::JSONB, 'active')

ON CONFLICT (token_class) DO UPDATE SET
    token_class_id      = EXCLUDED.token_class_id,
    program_id          = EXCLUDED.program_id,
    pre_hooks           = EXCLUDED.pre_hooks,
    post_hooks          = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config              = EXCLUDED.config,
    status              = EXCLUDED.status,
    updated_at          = NOW();

-- =============================================================================
-- TOKEN CLASS CONFIGS — NFH-T (fungible with supply/balance hooks)
-- =============================================================================

INSERT INTO token_class_configs (
    id, token_class, token_class_id, program_id, pre_hooks, post_hooks, operation_overrides, config, status
) VALUES
    -- NFH-T: Exclude identities/relationships (constraint-focused token), SHA256
    -- Hook filters are case/alias-normalized by token-engine. Seed lower-case
    -- names so primitive debit/lock paths exercise the same policy.
    -- additionalStateRequirements: loads receiver's NFH-T token during transfer (replaces hardcoded FT transfer logic)
    ('01938000-0000-7000-8000-000000000027'::UUID, 'NFH-T', '01938000-0000-7000-8000-000000000017'::UUID, 'fungible',
     '[{"hookId": "max-supply", "priority": 5, "enabled": true, "operations": ["mint"]}, {"hookId": "min-balance", "priority": 5, "enabled": true, "operations": ["transfer", "burn", "lock", "debit"]}, {"hookId": "validation", "priority": 10, "enabled": true}, {"hookId": "logging", "priority": 20, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256", "stateCommitmentFields": ["previous_commitment", "last_tx_id", "timestamp", "token_id", "owner", "state", "state_version"], "additionalStateRequirements": [{"key": "recipient", "tokenClass": "SELF", "ownerFrom": "payload.to", "operations": ["transfer"], "multiple": false, "filters": null}]}'::JSONB, 'active')
ON CONFLICT (token_class) DO UPDATE SET
    token_class_id      = EXCLUDED.token_class_id,
    program_id          = EXCLUDED.program_id,
    pre_hooks           = EXCLUDED.pre_hooks,
    post_hooks          = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config              = EXCLUDED.config,
    status              = EXCLUDED.status,
    updated_at          = NOW();

-- =============================================================================
-- TOKEN CLASS CONFIGS — CREDENTIAL (credential program, soulbound)
-- =============================================================================

INSERT INTO token_class_configs (
    id, token_class, token_class_id, program_id, pre_hooks, post_hooks, operation_overrides, config, status
) VALUES
    -- CREDENTIAL: All fields, SHA256 (compliance), soulbound operations disabled
    ('01938000-0000-7000-8000-000000000028'::UUID, 'CREDENTIAL', '01938000-0000-7000-8000-000000000018'::UUID, 'credential',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '[{"hookId": "audit", "priority": 1, "enabled": true}, {"hookId": "logging", "priority": 10, "enabled": true}]'::JSONB,
     '{"transfer": {"disabled": true, "reason": "Soulbound tokens cannot be transferred"}, "burn": {"disabled": true, "reason": "Credentials cannot be burned"}}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256", "defaultValidityDays": 365}'::JSONB, 'active')
ON CONFLICT (token_class) DO UPDATE SET
    token_class_id      = EXCLUDED.token_class_id,
    program_id          = EXCLUDED.program_id,
    pre_hooks           = EXCLUDED.pre_hooks,
    post_hooks          = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config              = EXCLUDED.config,
    status              = EXCLUDED.status,
    updated_at          = NOW();

-- =============================================================================
-- TOKEN CLASSES — Loan NFT (loan-nft-program, non-fungible)
-- =============================================================================

-- 11. LOAN-NFT — Loan Non-Fungible Token (single shared class for all lenders)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '019d0a5d-2671-76a3-9856-28755c8a2992'::UUID,
    'LOAN-NFT',
    'UNITS-Loan',
    'Loan NFT',
    'Non-fungible token representing a single loan account. Carries the full lifecycle state of a loan from origination through closure. One shared class; all originators mint against it.',
    '{
        "$schema": "https://json-schema.org/draft/2020-12/schema",
        "type": "object",
        "properties": {
            "loanRefId":              {"type": "string"},
            "loanAmount":             {"type": "string", "pattern": "^[0-9]+$"},
            "currency":               {"type": "string", "minLength": 3, "maxLength": 3},
            "loanType":               {"type": "string"},
            "program":                {"type": "string"},
            "sourcingState":          {"type": "string"},
            "originationDate":        {"type": "string", "format": "date"},
            "sanctionDate":           {"type": "string", "format": "date"},
            "firstEmiDate":           {"type": "string", "format": "date"},
            "interestRateType":       {"type": "string", "enum": ["Fixed", "Floating"]},
            "collateralType":         {"type": "string"},
            "borrowerId":             {"type": "string"},
            "coBorrowerIds":          {"type": "array", "items": {"type": "string"}},
            "guarantorIds":           {"type": "array", "items": {"type": "string"}},
            "productCode":            {"type": "string"},
            "disbursementSchedule":   {"type": "array"},
            "prepaymentLockInMonths": {"type": "integer", "minimum": 0},
            "lockInRestriction":      {"type": "string", "enum": ["NoForeclosure", "NoPrepayment"]},
            "cersaiApplicable":       {"type": "boolean"},
            "loanEntityStatus":       {"type": "string", "enum": ["Active", "Delinquent", "NPA", "WrittenOff", "Closed"]},
            "foir":                   {"type": "string", "pattern": "^[0-9]+$"},
            "disbursementAmount":     {"type": "string", "pattern": "^[0-9]+$"},
            "disbursementStatus":     {"type": "string", "enum": ["NotStarted", "Partial", "Full"]},
            "disbursements":          {"type": "array"},
            "principalOutstanding":   {"type": "string", "pattern": "^[0-9]+$"},
            "benchmark":              {"type": "string"},
            "spread":                 {"type": "string", "pattern": "^[0-9]+$"},
            "interestRate":           {"type": "string", "pattern": "^[0-9]+$"},
            "tenure":                 {"type": "integer", "minimum": 1},
            "remainingTenure":        {"type": "integer", "minimum": 0},
            "maturityDate":           {"type": "string", "format": "date"},
            "emiDay":                 {"type": "integer", "minimum": 1, "maximum": 31},
            "emiPerMonth":            {"type": "string", "pattern": "^[0-9]+$"},
            "totalEmis":              {"type": "integer", "minimum": 1},
            "emisPaid":               {"type": "integer", "minimum": 0},
            "dpd":                    {"type": "integer", "minimum": 0},
            "maxDpd":                 {"type": "integer", "minimum": 0},
            "overdueAmount":          {"type": "string", "pattern": "^[0-9]+$"},
            "lastPaymentDate":        {"type": "string", "format": "date"},
            "lastPaymentAmount":      {"type": "string", "pattern": "^[0-9]+$"},
            "nextEmiDate":            {"type": "string", "format": "date"},
            "isRescheduled":          {"type": "boolean"},
            "rescheduleCount":        {"type": "integer", "minimum": 0},
            "rescheduleHistory":      {"type": "array"},
            "charges":                {"type": "array"},
            "penalRate":              {"type": "string", "pattern": "^[0-9]+$"},
            "penalCharges":           {"type": "array"},
            "ltvRatio":               {"type": "string", "pattern": "^[0-9]+$"},
            "cersaiDate":             {"type": "string", "format": "date"},
            "cersaiRegNumber":        {"type": "string"},
            "cersaiModifiedCount":    {"type": "integer", "minimum": 0},
            "closureData":            {"type": "object"},
            "writeOffData":           {"type": "object"}
        },
        "additionalProperties": false
    }'::JSONB,
    '[{"id": "realassets-admin", "type": "Issuer"}]'::JSONB,
    '{
        "fungible": false,
        "symbol": "LOAN",
        "category": "loan",
        "transferable": true,
        "divisible": false,
        "burnable": false,
        "revocable": false,
        "soulbound": false,
        "valueCurrency": "INR",
        "allowedMinters": ["realassets-admin"],
        "valuation": {"parValue": null, "currency": null, "region": "IN", "compliance": "RBI"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- =============================================================================
-- TOKEN CLASSES — Purpose-Bound Voucher (purpose-bound-voucher program, semi-fungible)
-- =============================================================================

-- 11. SODEXO-MV — Sodexo Meal Voucher (purpose-bound semi-fungible voucher)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-00000000001a'::UUID,
    'SODEXO-MV',
    'UNITS-SFT',
    'Sodexo Meal Voucher',
    'Purpose-bound meal voucher backed by stablecoin escrow. Redeemable at authorized merchants for groceries, beverages, and meals.',
    '{
        "type": "object",
        "properties": {
            "value":          {"type": "string", "pattern": "^[0-9]+$", "description": "Face value in smallest unit (2 decimals)"},
            "categoryLimits": {"type": "object", "additionalProperties": {"type": "string", "pattern": "^[0-9]+$"}},
            "status":         {"type": "string", "enum": ["Created", "Active", "Redeemed", "Revoked", "TransferredOut"]},
            "expiryDate":     {"type": "string", "format": "date", "description": "ISO 8601 date"}
        },
        "required": ["value", "status", "expiryDate"]
    }'::JSONB,
    '[]'::JSONB,
    '{
        "decimals": 2,
        "symbol": "SODEXO-MV",
        "fungible": false,
        "category": "voucher",
        "transferable": false,
        "divisible": false,
        "burnable": false,
        "revocable": true,
        "soulbound": false,
        "redeemableCategories": ["groceries", "beverages", "meals", "snacks", "dairy", "bakery"],
        "escrowCurrency": "USDC",
        "valuation": {"parValue": "1", "currency": "INR", "region": "IN", "compliance": "RBI"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- =============================================================================
-- TOKEN CLASS CONFIGS — LOAN-NFT (loan-nft-program)
-- =============================================================================

INSERT INTO token_class_configs (
    id, token_class, token_class_id, program_id, pre_hooks, post_hooks,
    operation_overrides, config, status
) VALUES (
    '019d0a5e-3d19-749f-8536-adafbbdd588c'::UUID,
    'LOAN-NFT',
    '019d0a5d-2671-76a3-9856-28755c8a2992'::UUID,
    'loan-nft-program',
    '[
        {"hookId": "logging", "priority": 20, "enabled": true}
    ]'::JSONB,
    '[
        {"hookId": "logging", "priority": 1, "enabled": true}
    ]'::JSONB,
    '{}'::JSONB,
    '{
        "stateCommitmentAlgorithm": "sha256",
        "includeDataInCommitment": true
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_class_id      = EXCLUDED.token_class_id,
    program_id          = EXCLUDED.program_id,
    pre_hooks           = EXCLUDED.pre_hooks,
    post_hooks          = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config              = EXCLUDED.config,
    status              = EXCLUDED.status,
    updated_at          = NOW();

-- =============================================================================
-- TOKEN CLASS CONFIGS — SODEXO-MV (purpose-bound-voucher program)
-- =============================================================================

INSERT INTO token_class_configs (
    id, token_class, token_class_id, program_id, pre_hooks, post_hooks, operation_overrides, config, status
) VALUES
    -- SODEXO-MV: SHA256 with data included in commitment, credential verification + validation + logging hooks
    -- additionalStateRequirements: loads beneficiary's CREDENTIAL tokens during issue, redeemer's during redeem
    ('01938000-0000-7000-8000-00000000002a'::UUID, 'SODEXO-MV', '01938000-0000-7000-8000-00000000001a'::UUID, 'purpose-bound-voucher',
     '[{"hookId": "validation", "priority": 1, "enabled": true}, {"hookId": "credential-verification", "priority": 10, "enabled": true, "operations": ["issue"]}, {"hookId": "logging", "priority": 20, "enabled": true}]'::JSONB,
     '[{"hookId": "logging", "priority": 1, "enabled": true}]'::JSONB, '{}'::JSONB,
     '{"stateCommitmentAlgorithm": "sha256", "includeDataInCommitment": true, "voucherTransfer": {"enabled": false}, "credentialVerification": {"requiredCredentials": ["KYC-BASIC"], "additionalStatesKey": "beneficiary_credentials"}, "additionalStateRequirements": [{"key": "beneficiary_credentials", "tokenClass": "CREDENTIAL", "ownerFrom": "payload.to", "operations": ["issue"], "multiple": true, "filters": null}, {"key": "redeemer_credentials", "tokenClass": "CREDENTIAL", "ownerFrom": "initiator", "operations": ["redeem"], "multiple": true, "filters": null}]}'::JSONB, 'active')
ON CONFLICT (token_class) DO UPDATE SET
    token_class_id      = EXCLUDED.token_class_id,
    program_id          = EXCLUDED.program_id,
    pre_hooks           = EXCLUDED.pre_hooks,
    post_hooks          = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config              = EXCLUDED.config,
    status              = EXCLUDED.status,
    updated_at          = NOW();

-- =============================================================================
-- TOKEN CLASSES — Loan Pool NFT (loan-pool-nft-program, non-fungible)
-- =============================================================================

-- 12. LOAN-POOL — Generic securitisation loan pool (PTC, DA, etc.)
INSERT INTO token_classes (
    id, token_class, token_standard, name, description, schema, identities, metadata, status
) VALUES (
    '01938000-0000-7000-8000-000000000039'::UUID,
    'LOAN-POOL',
    'UNITS-LoanPool',
    'Loan Pool',
    'Non-fungible token representing a securitisation pool of loans (PTC, DA, or other structures). Carries full lifecycle state from pool formation through closure. The relationships field holds per-loan dependency claims added by the LoanDependencyHook.',
    '{
        "$schema": "https://json-schema.org/draft/2020-12/schema",
        "type": "object",
        "properties": {
            "pool_ref_id":                {"type": "string"},
            "pool_type":                  {"type": "string", "enum": ["PassThroughCertificate", "DirectAssignment"]},
            "loan_token_ids":             {"type": "array", "items": {"type": "string"}},
            "loan_count":                 {"type": "integer", "minimum": 1},
            "originator_id":              {"type": "string"},
            "trustee_id":                 {"type": "string"},
            "investor_id":                {"type": "string"},
            "cutoff_date":                {"type": "string", "format": "date"},
            "total_pool_amount":          {"type": "number"},
            "min_seasoning_months":       {"type": "integer", "minimum": 0},
            "expected_maturity_date":     {"type": "string", "format": "date"},
            "payout_day":                 {"type": "string", "format": "date"},
            "investor_share":             {"type": "number", "minimum": 0, "maximum": 1},
            "pool_status":                {"type": "string", "enum": ["Active", "Closed"]},
            "active_loan_count":          {"type": "integer", "minimum": 0},
            "delinquent_loan_count":      {"type": "integer", "minimum": 0},
            "npa_loan_count":             {"type": "integer", "minimum": 0},
            "closed_loan_count":          {"type": "integer", "minimum": 0},
            "written_off_loan_count":     {"type": "integer", "minimum": 0},
            "pool_outstanding":           {"type": "number"},
            "investor_os":                {"type": "number"},
            "internal_rate_of_return":    {"type": "number"},
            "cumulative_principal_collected": {"type": "number"},
            "fldg":                       {"type": "number"},
            "dpd_bucket_distribution":    {"type": "object"},
            "current_rating":             {"type": "string"},
            "closure_date":               {"type": "string", "format": "date"},
            "closure_reason":             {"type": "string"}
        },
        "required": ["pool_ref_id", "pool_type", "loan_token_ids", "loan_count", "originator_id", "cutoff_date", "total_pool_amount"],
        "additionalProperties": false
    }'::JSONB,
    '[{"id": "realassets-admin", "type": "Issuer"}]'::JSONB,
    '{
        "fungible": false,
        "symbol": "LOAN-POOL",
        "category": "loan-pool",
        "transferable": false,
        "divisible": false,
        "burnable": false,
        "revocable": false,
        "soulbound": true,
        "valueCurrency": "INR",
        "allowedMinters": ["realassets-admin"],
        "valuation": {"parValue": null, "currency": "INR", "region": "IN", "compliance": "RBI-SEBI"}
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name           = EXCLUDED.name,
    description    = EXCLUDED.description,
    schema         = EXCLUDED.schema,
    identities     = EXCLUDED.identities,
    metadata       = EXCLUDED.metadata,
    updated_at     = NOW();

-- =============================================================================
-- TOKEN CLASS CONFIGS — LOAN-POOL (loan-pool-nft-program)
-- =============================================================================
-- additionalStateRequirements pre-loads constituent loan tokens (referenced by
-- payload.loan_token_ids) into ctx.additional_states["loan_tokens"]. The
-- program produces updated states for both the pool and each loan token with
-- bidirectional links, and the engine persists all modified states atomically.
-- Same pattern as CREDENTIAL tokens in SODEXO-MV.
-- =============================================================================

INSERT INTO token_class_configs (
    id, token_class, token_class_id, program_id, pre_hooks, post_hooks,
    operation_overrides, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000049'::UUID,
    'LOAN-POOL',
    '01938000-0000-7000-8000-000000000039'::UUID,
    'loan-pool-nft-program',
    '[
        {"hookId": "logging", "priority": 20, "enabled": true}
    ]'::JSONB,
    '[
        {"hookId": "logging", "priority": 20, "enabled": true}
    ]'::JSONB,
    '{}'::JSONB,
    '{
        "stateCommitmentAlgorithm": "sha256",
        "includeDataInCommitment": true,
        "includeRelationshipsInCommitment": true,
        "additionalStateRequirements": [
            {
                "key": "loan_tokens",
                "tokenClass": "LOAN-NFT",
                "tokenIdsFrom": "payload.loan_token_ids",
                "operations": ["mint"],
                "multiple": true
            }
        ]
    }'::JSONB,
    'active'
) ON CONFLICT (token_class) DO UPDATE SET
    token_class_id      = EXCLUDED.token_class_id,
    program_id          = EXCLUDED.program_id,
    pre_hooks           = EXCLUDED.pre_hooks,
    post_hooks          = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config              = EXCLUDED.config,
    status              = EXCLUDED.status,
    updated_at          = NOW();

-- Verification
SELECT '=== Token Classes ===' AS section;
SELECT token_class, token_standard, metadata->>'symbol' AS symbol,
       metadata->>'category' AS category, metadata->>'fungible' AS fungible,
       metadata->>'soulbound' AS soulbound,
       CASE WHEN metadata->'contractIds' IS NOT NULL THEN 'yes' ELSE 'no' END AS has_contract_ids
FROM token_classes ORDER BY token_standard, token_class;

SELECT '=== Token Class Configs ===' AS section;
SELECT token_class, program_id, config->>'stateCommitmentAlgorithm' AS algorithm, status
FROM token_class_configs ORDER BY token_class;

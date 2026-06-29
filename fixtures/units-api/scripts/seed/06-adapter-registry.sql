-- Adapter Registry seed data — registers the Alchemy chain adapter.
-- The adapter URL uses the Docker service name; update for local development.
-- Apply with: make db-seed-file FILE=scripts/seed/06-adapter-registry.sql
--
-- Fixed UUID ensures idempotent upserts: re-running db-seed updates the row
-- rather than creating duplicates. ON CONFLICT (adapter_id) is the stable key.

INSERT INTO adapter_registry (id, adapter_id, name, type, chain_ids, priority, active, config) VALUES (
    '01938000-0000-7000-8002-000000000001'::UUID,
    'alchemy_chain_adapter',
    'Alchemy Chain Adapter',
    'chain',
    ARRAY[
        -- EVM Mainnets
        'eip155:1',         -- Ethereum Mainnet
        'eip155:137',       -- Polygon Mainnet
        'eip155:42161',     -- Arbitrum One
        'eip155:10',        -- Optimism
        'eip155:8453',      -- Base Mainnet
        'eip155:56',        -- BNB Smart Chain
        'eip155:43114',     -- Avalanche C-Chain
        'eip155:59144',     -- Linea Mainnet
        'eip155:324',       -- zkSync Era
        'eip155:534352',    -- Scroll
        'eip155:42170',     -- Arbitrum Nova
        'eip155:81457',     -- Blast
        'eip155:1101',      -- Polygon zkEVM
        'eip155:100',       -- Gnosis Chain
        'eip155:42220',     -- Celo
        'eip155:5000',      -- Mantle
        'eip155:7777777',   -- Zora
        'eip155:252',       -- Fraxtal
        'eip155:80084',     -- Berachain
        -- EVM Testnets
        'eip155:11155111',  -- Ethereum Sepolia
        'eip155:80002',     -- Polygon Amoy
        'eip155:421614',    -- Arbitrum Sepolia
        'eip155:11155420',  -- Optimism Sepolia
        'eip155:84532',     -- Base Sepolia
        'eip155:59141',     -- Linea Sepolia
        'eip155:300',       -- zkSync Sepolia
        'eip155:534351',    -- Scroll Sepolia
        'eip155:168587773', -- Blast Sepolia
        'eip155:80069',     -- Berachain Bartio
        -- Solana
        'solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp',              -- Solana Mainnet
        'solana:EtWTRABZaYq6iMfeYKouRu166VU2xqa1wcaWoxPkrZBG'   -- Solana Devnet
    ],
    1,
    true,
    '{"url": "http://chain-adapter:3500"}'
) ON CONFLICT (adapter_id) DO UPDATE SET
    name = EXCLUDED.name,
    type = EXCLUDED.type,
    chain_ids = EXCLUDED.chain_ids,
    priority = EXCLUDED.priority,
    active = EXCLUDED.active,
    config = EXCLUDED.config,
    updated_at = NOW();

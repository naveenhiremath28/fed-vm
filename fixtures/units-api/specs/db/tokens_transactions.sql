-- #############################################################################
-- DATA MODEL OVERVIEW: IDENTITIES AND PARTICIPANTS
-- #############################################################################
--
-- This schema uses INTENTIONAL REDUNDANCY for performance and audit purposes.
-- Understanding why data appears in multiple places is critical for maintainers.
--
-- ┌─────────────────────────────────────────────────────────────────────────────┐
-- │  IDENTITIES vs PARTICIPANTS - Different Concepts!                           │
-- ├─────────────────────────────────────────────────────────────────────────────┤
-- │                                                                             │
-- │  IDENTITIES (Token-level relationships):                                    │
-- │    - WHO has WHAT ROLE on the token (issuer, owner, creator, custodian)    │
-- │    - Stored in: tokens.identities, token_transactions.identities           │
-- │    - Owner is determined by identity with type="owner"                     │
-- │    - Example: [{"id": "Circle", "type": "issuer"},                         │
-- │                {"id": "Alice", "type": "owner"}]                           │
-- │    - To find owner: identities @> '[{"type": "owner"}]'                    │
-- │                                                                             │
-- │  PARTICIPANTS (Transaction-level roles):                                    │
-- │    - WHO did WHAT in THIS SPECIFIC TRANSACTION                             │
-- │    - Stored in: token_transactions.participants                            │
-- │    - Roles: sender, receiver, operator, approver                           │
-- │    - Example: [{"accountId": "Alice", "role": "sender"},                   │
-- │                {"accountId": "Bob", "role": "receiver"}]                   │
-- │                                                                             │
-- └─────────────────────────────────────────────────────────────────────────────┘
--
-- WHY THE REDUNDANCY?
--
--   1. tokens.identities vs token_transactions.identities
--      - tokens.identities: CURRENT state (mutable, updated on each operation)
--      - token_transactions.identities: SNAPSHOT at transaction time (immutable)
--      - Purpose: Audit trail - "What were the identities WHEN this happened?"
--
--   2. token_transactions.participants
--      - Structured array with roles (extensible for approvers, etc.)
--      - Query sender/receiver using JSONB operators: participants @> '[{"role": "sender"}]'
--
--   3. transactions.identities
--      - SNAPSHOT of ALL parties involved at transaction envelope level
--      - Different from token-level identities (transaction may span multiple tokens)
--      - Consider removing if token_transactions.identities is sufficient
--
-- QUERYING OWNER:
--   - Use GIN index on identities: SELECT * FROM tokens WHERE identities @> '[{"type": "owner", "id": "0xAbC...789"}]'
--   - Or use jsonb_path_query: SELECT * FROM tokens WHERE identities @? '$[*] ? (@.type == "owner" && @.id == "0xAbC...789")'
--
-- #############################################################################

-- =============================================================================
-- TOKEN CLASSES TABLE
-- =============================================================================
-- Description:
--   Registry of token classes (e.g., USDC, USDT, WETH). A token class is a
--   template that defines the structure and rules for token instances.
--   Must be registered before tokens of that class can be minted.
--
-- Key Features:
--   - Defines JSON Schema for validating token instance data
--   - Stores authorized minter identities (who can mint tokens)
--   - Supports multiple token standards (ERC-3643, UNITS-FT, ERC-20)
--   - Status lifecycle: active -> deprecated -> suspended
--
-- API: /v1/registry/tokenclasses/register, /v1/registry/tokenclasses/update, /v1/registry/tokenclasses/get, /v1/registry/tokenclasses/search
--
-- Example:
--   token_class: "USDC", token_standard: "UNITS-FT",
--   identities: [{"id": "0xA0b8...", "type": "issuer"}]
--   metadata: {"decimals": 6, "symbol": "USDC", ...}
--
-- Balance Model (derived from token_standard, NOT configurable):
--   The balance model is deterministically derived from the token standard:
--     - UNITS-FT, ERC-20, ERC-3643 → Fungible (per-owner balances)
--       Mint: Creates/updates token for the owner
--       Transfer: Debits sender's token, credits recipient's token
--     - UNITS-NFT, ERC-721 → Non-fungible (unique tokens)
--       Mint: Creates a unique token
--       Transfer: Changes ownership of the token
-- =============================================================================
CREATE TABLE token_classes (
    id UUID PRIMARY KEY,                                        -- PrimaryKey (UUIDv7), also the token class identifier
    token_class VARCHAR UNIQUE NOT NULL,                        -- Unique token class name (e.g., USDC, USDT)
    token_standard VARCHAR NOT NULL,                            -- Base protocol standard (e.g., ERC-3643, UNITS-FT)
    name VARCHAR NOT NULL,                                      -- Display name
    description TEXT,                                           -- Description of the token class
    schema JSONB NOT NULL,                                      -- JSON Schema definition for token instances
    identities JSONB,                                           -- Authorized identities who can mint tokens of this class
                                                                -- e.g., [{"id": "0xA0b86991c6...", "type": "issuer"}]
    metadata JSONB,                                             -- Additional metadata (symbol, decimals, etc.)
                                                                -- e.g., {"decimals": 6, "symbol": "USDC"}
    chain_deployments JSONB DEFAULT '[]',                       -- On-chain contract deployments for proxy token import filtering
                                                                -- e.g., [{"chainId": "eip155:1", "contractAddress": "0xA0b8...", "assetType": "erc20", "decimals": 6}]
    status VARCHAR NOT NULL DEFAULT 'active',                   -- Status: active, deprecated, suspended
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE token_classes IS 'Registry of token classes (e.g., USDC, USDT, WETH). Defines the JSON schema for token validation and authorized minter identities. Must be registered via /v1/registry/tokenclasses/register before tokens can be minted.';

-- Indexes for token_classes
CREATE INDEX idx_token_classes_token_standard ON token_classes(token_standard);
CREATE INDEX idx_token_classes_status ON token_classes(status);
CREATE INDEX idx_token_classes_identities ON token_classes USING GIN(identities);
CREATE INDEX idx_token_classes_chain_deployments ON token_classes USING GIN(chain_deployments jsonb_path_ops);

-- =============================================================================
-- TOKENS TABLE
-- =============================================================================
-- Description:
--   Token instances representing digital assets. Each row is a specific token
--   owned by an account (e.g., Alice's 100 USDC). This is the core asset table.
--
-- Key Features:
--   - id is the token identifier (UUIDv7)
--   - Denormalized: stores token_class_id AND token_class name to avoid JOINs
--   - Identities stored as JSONB snapshot (issuer, owner, custodian, etc.)
--   - Relationships stored as JSONB (verifiable claims, dependent tokens)
--   - State includes status and supply information (readable JSON)
--   - Protected JSONB column for encrypted copies of any sensitive column
--   - State versioning with commitment hashes for verification
--
-- API: /v1/token/mint, /v1/token/get, /v1/token/search
--
-- OWNER DETERMINATION:
--   - Owner is determined from "identities" JSONB array
--   - Look for identity with type="owner": identities @> '[{"type": "owner"}]'
--   - On transfer: Update the identity with type="owner" in identities array
--   - GIN index on identities enables efficient owner queries
--
-- Proxy Token Columns:
--   - chain_id, contract_id, wallet_address: NULL for native tokens, NOT NULL for proxy tokens
--   - Promoted to columns for fast filtered queries and partial indexes
--   - "isProxy" is implicit: chain_id IS NOT NULL means proxy
--   - wallet_address: The on-chain address that holds this asset. Required for proxy tokens
--     because the adapter needs the "from" address to build transactions.
--     Same seed phrase → same address regardless of wallet software (MetaMask, Coinbase, etc.)
--   - UNIQUE(chain_id, contract_id, wallet_address) prevents duplicate proxy tokens
--     for the same on-chain balance. Different wallet apps with the same seed produce
--     the same address, so no duplicates arise from importing the same seed twice.
--
-- Design Notes:
--   - No foreign key to token_classes (denormalized for performance)
--   - GIN indexes on identities and relationships for JSONB queries
-- =============================================================================
CREATE TABLE tokens (
    id UUID PRIMARY KEY,                                        -- Token identifier (UUIDv7)
    token_class_id UUID NOT NULL,                               -- Reference to token_classes.id (no FK constraint)
    token_class VARCHAR NOT NULL,                               -- Denormalized token class name (e.g., USDC)
    token_standard VARCHAR NOT NULL,                            -- Denormalized token standard (e.g., UNITS-FT)
    identities JSONB,                                           -- Token identities: ALL relationships (issuer, owner, creator, custodian, etc.)
                                                                -- Owner is determined by identity with type="owner"
                                                                -- e.g., [{"id": "0xA0b86991c6...", "type": "issuer"}, {"id": "0xAbC...789", "type": "owner"}]
    relationships JSONB,                                        -- Token relationships (verifiable claims, dependent tokens, etc.)
                                                                -- e.g., [{"type": "KYC", "issuer": "0xKyC...456", "value": {...}}]
    data JSONB,                                                 -- Token-specific data validated against token_class schema
    state JSONB NOT NULL,                                       -- Readable token state for application purposes
                                                                -- e.g., {"status": "active", "supply": {"totalSupply": "1000000", "circulatingSupply": "500000"}}
    protected JSONB,                                            -- Encrypted copies of sensitive columns (key = column name, value = encrypted data)
                                                                -- e.g., {"state": "vault:v1:...", "data": "vault:v1:...", "relationships": "vault:v1:..."}
    state_commitment VARCHAR,                                   -- Current state commitment hash (e.g., 0xabcdef...)
    last_tx_id VARCHAR,                                         -- Last transaction ID that modified this token (used in commitment hash)
                                                                -- TODO: Review - consider whether all fields required for state_commitment
                                                                -- computation should be stored in the same table, or if last_tx_id should
                                                                -- be retrieved from token_transactions or state_history instead.
    state_version INTEGER NOT NULL DEFAULT 1,                   -- Current state version number

    -- Proxy token fields (NULL for native tokens)
    -- Promoted to columns for fast filtered queries and partial indexes.
    -- For native tokens, all three are NULL. For proxy tokens, all three are NOT NULL.
    chain_id VARCHAR,                                           -- CAIP-2 chain ID (e.g., "eip155:1")
    contract_id VARCHAR,                                        -- Contract address on source chain (e.g., "0xA0b8..." or "native")
    wallet_address VARCHAR,                                     -- On-chain wallet address that holds this asset (e.g., "0xAbC...789")

    tags JSONB,                                                 -- Tags for categorization (key-value pairs)
                                                                -- e.g., {"category": "stablecoin", "region": "us"}
    metadata JSONB,                                             -- Additional metadata
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE tokens IS 'Token instances representing digital assets. Each row is a specific token (e.g., Alice''s 100 USDC). Denormalized with token_class fields to avoid JOINs. Stores current state, identities, and relationships as JSONB. Created via /v1/token/mint API.';

-- Indexes for tokens
CREATE INDEX idx_tokens_token_class_id ON tokens(token_class_id);
CREATE INDEX idx_tokens_token_class ON tokens(token_class);
CREATE INDEX idx_tokens_state_version ON tokens(state_version);
CREATE INDEX idx_tokens_identities ON tokens USING GIN(identities);
CREATE INDEX idx_tokens_relationships ON tokens USING GIN(relationships);
CREATE INDEX idx_tokens_tags ON tokens USING GIN(tags);
CREATE INDEX idx_tokens_protected ON tokens USING GIN(protected);
-- Proxy token indexes: fast lookup by chain, filtered queries
CREATE INDEX idx_tokens_chain_id ON tokens(chain_id) WHERE chain_id IS NOT NULL;
CREATE INDEX idx_tokens_chain_contract ON tokens(chain_id, contract_id) WHERE chain_id IS NOT NULL;
CREATE INDEX idx_tokens_wallet_address ON tokens(wallet_address) WHERE wallet_address IS NOT NULL;
-- Prevents duplicate proxy tokens for the same owner + on-chain balance.
-- The owner is extracted from the identities JSONB array (first element with type="owner").
-- Two different users linking the same wallet each get their own proxy token.
CREATE UNIQUE INDEX uq_tokens_proxy
    ON tokens (
        (identities #>> '{0,id}'),
        chain_id,
        contract_id,
        wallet_address
    )
    WHERE chain_id IS NOT NULL;

-- =============================================================================
-- TRANSACTIONS TABLE
-- =============================================================================
-- Description:
--   Async transaction envelope for token operations. When /v1/token/transact
--   is called, a record is created here, a Kafka event is emitted, and the
--   id is returned immediately. Background workers process the transaction.
--
-- Key Features:
--   - Async processing: write to DB -> emit Kafka -> return id
--   - Status lifecycle: pending -> processing -> completed/failed/cancelled
--   - Identities snapshot captures all involved parties at transaction time
--   - Timestamps track full lifecycle (submitted, started, completed, finalized)
--   - Links to proofs table for cryptographic verification
--   - Supports batched transactions via batch_id
--
-- API: /v1/token/transact, /v1/token/transaction/get
--
-- NOTE on identities column:
--   This column stores identities at the TRANSACTION ENVELOPE level, which may
--   span multiple tokens. For single-token transactions, this is often redundant
--   with token_transactions.identities. Consider whether this column is needed:
--   - KEEP if: Transactions can span multiple tokens with different identity sets
--   - REMOVE if: token_transactions.identities is always sufficient for audit
--   Current recommendation: Keep for now, evaluate during performance optimization.
--
-- Relationships:
--   - Parent of token_transactions (one transaction -> many token changes)
--   - Links to proofs via proof_id (no FK constraint)
-- =============================================================================
CREATE TABLE transactions (
    id UUID PRIMARY KEY,                                        -- Transaction identifier (UUIDv7)
    correlation_id VARCHAR,                                     -- External correlation ID for tracking
    initiator VARCHAR NOT NULL,                                 -- DID of the transaction initiator
    identities JSONB,                                           -- Snapshot of all involved identities at transaction envelope level
                                                                -- NOTE: May be redundant with token_transactions.identities for single-token txs
                                                                -- e.g., [{"id": "0xAbC...789", "type": "owner"}]
    workflow_instance_id VARCHAR,                               -- Workflow instance URN if applicable
    status VARCHAR NOT NULL DEFAULT 'pending',                  -- Status: pending, processing, awaiting_signature, completed, failed, cancelled
    error JSONB,                                                -- Error details if failed
                                                                -- e.g., {"code": "INSUFFICIENT_BALANCE", "message": "..."}
    timestamps JSONB NOT NULL,                                  -- Lifecycle timestamps
                                                                -- e.g., {"submitted": "...", "started": "...", "completed": "...", "finalized": "..."}
    proof_id UUID,                                              -- Reference to proofs.id. NULL = pending (awaiting proof); non-NULL = proven.
                                                                -- Per-batch anchoring lifecycle lives on proofs.status, joined via proof_id.
    proof_profile VARCHAR,                                      -- Proof profile used (e.g., zk-snark)
    batch_id VARCHAR,                                           -- Batch identifier for batched transactions
    response_data JSONB DEFAULT '{}',                            -- Operation-specific response data
                                                                -- For proxy transfers in AWAITING_SIGNATURE: contains unsigned tx payload
                                                                -- e.g., {"unsignedTx": "0x...", "chainId": "eip155:1", "expiresAt": "..."}
                                                                -- For completed proxy transfers: {"chainTxHash": "0x...", "blockNumber": 19234567}
    metadata JSONB,                                             -- Additional metadata
                                                                -- e.g., {"description": "...", "tags": [...], "custom": {...}}
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE transactions IS 'Async transaction envelope for token operations. Created when /v1/token/transact API is called, then Kafka event emitted and id returned immediately. Status progresses: pending -> processing -> awaiting_signature -> completed/failed. For proxy token transfers, response_data holds unsigned tx payload at AWAITING_SIGNATURE state and chain tx hash at COMPLETED state.';

-- Indexes for transactions
CREATE INDEX idx_transactions_correlation_id ON transactions(correlation_id);
CREATE INDEX idx_transactions_initiator ON transactions(initiator);
CREATE INDEX idx_transactions_status ON transactions(status);
CREATE INDEX idx_transactions_proof_id ON transactions(proof_id);
CREATE INDEX idx_transactions_batch_id ON transactions(batch_id);
CREATE INDEX idx_transactions_timestamps ON transactions USING GIN(timestamps);
CREATE INDEX idx_transactions_identities ON transactions USING GIN(identities);
CREATE INDEX idx_transactions_created_at ON transactions(created_at);

-- =============================================================================
-- TOKEN TRANSACTIONS TABLE
-- =============================================================================
-- Description:
--   Per-token state changes within a transaction. Each row represents one
--   token's state change. A single transaction can affect multiple tokens,
--   resulting in multiple token_transactions records.
--
-- Key Features:
--   - Records operation type: mint, transfer, burn, lock, unlock, update
--   - Captures full state_before and state_after snapshots for auditability
--   - Protected JSONB column for encrypted copies of any sensitive column
--   - Identities snapshot preserves access control state at transaction time
--   - Participants array tracks sender/receiver roles
--   - Units field (not amount) - flexible for different token types
--   - Cryptographic signature for non-repudiation
--
-- IMPORTANT - Identities vs Participants (Different Concepts!):
--
--   IDENTITIES = Token-level relationships (WHO has WHAT ROLE on the token)
--     - Snapshot of tokens.identities at the time of this transaction
--     - Purpose: Audit trail - "What were the token's identities WHEN this happened?"
--     - Example: [{"id": "Circle", "type": "issuer"}, {"id": "Alice", "type": "owner"}]
--     - Immutable after transaction - never updated
--
--   PARTICIPANTS = Transaction-level roles (WHO did WHAT in THIS transaction)
--     - Specific to this operation, not the token's general identity graph
--     - Roles: sender, receiver, operator, approver
--     - Example: [{"accountId": "Alice", "role": "sender"}, {"accountId": "Bob", "role": "receiver"}]
--     - Use case: "Show me all transactions where Alice was the sender"
--
--   WHY BOTH?
--     - identities answers: "Who could act on this token at transaction time?"
--     - participants answers: "Who actually participated in this specific transaction?"
--     - A custodian in identities might not be a participant if they didn't act
--     - An approver in participants might not be in identities (external approval)
--
-- Double-Entry Bookkeeping (entry_type):
--   - Transfer operations create TWO token_transactions with the same tx_id:
--     1. entry_type='debit'  for sender's token (balance decreases)
--     2. entry_type='credit' for recipient's token (balance increases)
--   - Non-transfer operations have entry_type=NULL
--
-- Design Notes:
--   - No foreign keys (tx_id, token_id are logical references)
--   - Denormalized token_class for efficient filtering
--   - State snapshots enable complete reconstruction of token history
-- =============================================================================
CREATE TABLE token_transactions (
    id UUID PRIMARY KEY,                                        -- Token transaction identifier (UUIDv7)
    tx_id UUID NOT NULL,                                        -- Parent transaction id (reference to transactions.id, no FK)
    token_id UUID NOT NULL,                                     -- Token id (reference to tokens.id, no FK)
    token_class VARCHAR NOT NULL,                               -- Denormalized token class for quick filtering
    operation VARCHAR NOT NULL,                                 -- Operation: mint, transfer, burn, lock, unlock, update
    entry_type VARCHAR,                                         -- Double-entry bookkeeping: 'debit' or 'credit' (NULL for non-transfer ops)
    identities JSONB,                                           -- SNAPSHOT of token identities at transaction time (audit trail)
                                                                -- Different from participants! See header comment for explanation.
    participants JSONB,                                         -- WHO did WHAT in this transaction (sender, receiver, operator, approver)
                                                                -- Different from identities! See header comment for explanation.
                                                                -- e.g., [{"accountId": "0xAbC...789", "role": "sender"}]
                                                                -- Query sender: participants @> '[{"role": "sender", "accountId": "alice"}]'
    units JSONB,                                                -- Units involved in the transaction
                                                                -- e.g., {"value": "100000000", "unit": "token", "decimals": 6}
    state_before JSONB NOT NULL,                                -- Readable state snapshot before transaction
                                                                -- e.g., {"stateCommitment": "0x...", "stateVersion": 42, "stateSnapshot": {...}}
    state_after JSONB NOT NULL,                                 -- Readable state snapshot after transaction
    protected JSONB,                                            -- Encrypted copies of sensitive columns
                                                                -- e.g., {"state_before": "vault:v1:...", "state_after": "vault:v1:...", "units": "vault:v1:..."}
    proof_id UUID,                                              -- Reference to proofs.id
    timestamp TIMESTAMPTZ NOT NULL,                             -- Transaction execution timestamp
    metadata JSONB,                                             -- Additional metadata
    signature JSONB,                                            -- Transaction signature
                                                                -- e.g., {"type": "Ed25519Signature2018", "value": "...", "signer": "did:...#key-1"}
    created_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE token_transactions IS 'Per-token state changes within a transaction. Records operation (mint/transfer/burn/lock/unlock), participants, amount, and full state snapshots before and after. Enables complete audit trail and state reconstruction. One transaction can have multiple token_transactions.';

-- Indexes for token_transactions
CREATE INDEX idx_token_transactions_tx_id ON token_transactions(tx_id);
CREATE INDEX idx_token_transactions_token_id ON token_transactions(token_id);
CREATE INDEX idx_token_transactions_token_class ON token_transactions(token_class);
CREATE INDEX idx_token_transactions_operation ON token_transactions(operation);
CREATE INDEX idx_token_transactions_entry_type ON token_transactions(entry_type) WHERE entry_type IS NOT NULL;
CREATE INDEX idx_token_transactions_proof_id ON token_transactions(proof_id);
CREATE INDEX idx_token_transactions_timestamp ON token_transactions(timestamp);
CREATE INDEX idx_token_transactions_identities ON token_transactions USING GIN(identities);
CREATE INDEX idx_token_transactions_participants ON token_transactions USING GIN(participants);
CREATE INDEX idx_token_transactions_protected ON token_transactions USING GIN(protected);

-- =============================================================================
-- PROOFS TABLE
-- =============================================================================
-- Description:
--   On-chain proof commitments for transaction verification. Stores
--   cryptographic proofs and references to their anchors on multiple
--   blockchains (Ethereum, Solana, etc.).
--
-- Key Features:
--   - Supports multiple proof profiles: zk-snark, merkle-tree, etc.
--   - proof_data contains the actual cryptographic proof (root, witnesses, etc.)
--   - ledger_anchors array supports multi-chain anchoring
--   - Can cover batched transactions (multiple tx_ids per proof)
--   - Status lifecycle: pending -> anchoring -> anchored/failed
--
-- Multi-Chain Support:
--   ledger_anchors example:
--   [{"chain": "ethereum", "network": "sepolia", "txHash": "0x...", "blockId": "123", "timestamp": "..."},
--    {"chain": "solana", "network": "mainnet", "txHash": "...", "slot": "456", "timestamp": "..."}]
--
-- Design Notes:
--   - One proof can validate multiple transactions (batching)
--   - GIN indexes on tx_ids and ledger_anchors for JSONB queries
-- =============================================================================
CREATE TABLE proofs (
    id UUID PRIMARY KEY,                                        -- Proof identifier (UUIDv7)
    proof_profile VARCHAR NOT NULL,                             -- Proof profile (e.g., zk-snark, merkle-tree)
    proof_data JSONB NOT NULL,                                  -- The actual proof data
                                                                -- e.g., {"root": "0x...", "witnesses": [...], "publicInputs": [...]}
    state_commitment VARCHAR NOT NULL,                          -- State commitment this proof validates
    batch_id VARCHAR,                                           -- Batch identifier if proof covers multiple transactions
    tx_ids JSONB,                                               -- Array of transaction IDs covered by this proof
                                                                -- e.g., ["550e8400-e29b-41d4-a716-446655440000", "660e8400-e29b-41d4-a716-446655440001"]
    ledger_anchors JSONB,                                       -- Multi-chain anchor references
                                                                -- e.g., [{"chain": "ethereum", "network": "sepolia", "txHash": "0x...", "blockId": "...", "timestamp": "..."}]
    status VARCHAR NOT NULL DEFAULT 'pending',                  -- Status: pending, proven, anchoring, anchored, failed
    metadata JSONB,                                             -- Additional metadata
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE proofs IS 'On-chain proof commitments for transaction verification. Stores cryptographic proofs (zk-snark, merkle-tree) and ledger_anchors array for multi-chain references (Ethereum, Solana, etc.). Can cover batched transactions. Status: pending -> proven -> anchoring -> anchored.';

-- Indexes for proofs
CREATE INDEX idx_proofs_proof_profile ON proofs(proof_profile);
CREATE INDEX idx_proofs_state_commitment ON proofs(state_commitment);
CREATE INDEX idx_proofs_batch_id ON proofs(batch_id);
CREATE INDEX idx_proofs_status ON proofs(status);
CREATE INDEX idx_proofs_tx_ids ON proofs USING GIN(tx_ids);
CREATE INDEX idx_proofs_ledger_anchors ON proofs USING GIN(ledger_anchors);

-- =============================================================================
-- AUDIT EVENTS TABLE
-- =============================================================================
-- Description:
--   Administrative audit trail for compliance, debugging, and forensics.
--   Captures all significant actions performed in the system. This is an
--   immutable append-only log - records are never updated or deleted.
--
-- Key Features:
--   - Event types: TOKEN_CLASS_REGISTERED, TOKEN_MINTED, IDENTITY_ADDED,
--     IDENTITY_REMOVED, TOKEN_TRANSFERRED, ACL_UPDATED, etc.
--   - Captures actor DID (who performed the action)
--   - Changes JSONB stores before/after state for full diff
--   - Context captures request metadata (IP, user agent, session)
--
-- Event Types:
--   - TOKEN_CLASS_REGISTERED: New token class created
--   - TOKEN_MINTED: New token instance created
--   - TOKEN_TRANSFERRED: Token ownership changed
--   - IDENTITY_ADDED/REMOVED: Token ACL modified
--   - STATUS_CHANGED: Entity status updated
--
-- Design Notes:
--   - Append-only: no UPDATE or DELETE operations
--   - High cardinality: consider partitioning by timestamp for large deployments
-- =============================================================================
CREATE TABLE audit_events (
    id UUID PRIMARY KEY,                                        -- Event identifier (UUIDv7)
    event_type VARCHAR NOT NULL,                                -- Event type (e.g., TOKEN_CLASS_REGISTERED, TOKEN_MINTED, IDENTITY_ADDED)
    entity_type VARCHAR NOT NULL,                               -- Entity type affected (e.g., token_class, token, transaction)
    entity_id UUID NOT NULL,                                    -- Entity identifier (UUID)
    actor VARCHAR NOT NULL,                                     -- DID of the actor who triggered the event
    action VARCHAR NOT NULL,                                    -- Action performed (e.g., create, update, delete, approve)
    changes JSONB,                                              -- Detailed change information
                                                                -- e.g., {"before": {...}, "after": {...}, "fields": ["status", "identities"]}
    context JSONB,                                              -- Additional context
                                                                -- e.g., {"ip": "...", "userAgent": "...", "sessionId": "..."}
    timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE audit_events IS 'Administrative audit trail for compliance and debugging. Captures all significant actions (TOKEN_CLASS_REGISTERED, TOKEN_MINTED, IDENTITY_ADDED, etc.) with actor DID, before/after changes, and request context. Immutable append-only log.';

-- Indexes for audit_events
CREATE INDEX idx_audit_events_event_type ON audit_events(event_type);
CREATE INDEX idx_audit_events_entity_type ON audit_events(entity_type);
CREATE INDEX idx_audit_events_entity_id ON audit_events(entity_id);
CREATE INDEX idx_audit_events_actor ON audit_events(actor);
CREATE INDEX idx_audit_events_action ON audit_events(action);
CREATE INDEX idx_audit_events_timestamp ON audit_events(timestamp);
CREATE INDEX idx_audit_events_entity_lookup ON audit_events(entity_type, entity_id);

-- =============================================================================
-- STATE HISTORY TABLE
-- =============================================================================
-- Description:
--   Historical state snapshots for tokens. Stores both full state snapshots
--   and cryptographic commitment hashes for each version. Enables complete
--   state reconstruction at any point in time.
--
-- Key Features:
--   - Readable state_snapshot JSONB for each version
--   - Protected JSONB column for encrypted copies of sensitive data
--   - state_commitment hash for cryptographic verification
--   - previous_commitment enables chain verification
--   - Links to token_tx_id that caused each state change
--   - Unique constraint on (token_id, state_version)
--
-- Use Cases:
--   - Reconstruct token state at any historical point
--   - Verify state transition integrity via commitment chain
--   - Audit trail for compliance and dispute resolution
--   - Debug and forensic analysis
--
-- Design Notes:
--   - Immutable: records are never updated
--   - Growing table: consider archival strategy for old records
--   - Indexed by token_id + state_version DESC for efficient latest queries
-- =============================================================================
CREATE TABLE state_history (
    id UUID PRIMARY KEY,                                        -- Internal PrimaryKey (UUIDv7)
    token_id UUID NOT NULL,                                     -- Token id (reference to tokens.id, no FK)
    state_version INTEGER NOT NULL,                             -- State version number
    state_commitment VARCHAR NOT NULL,                          -- State commitment hash
    state_snapshot JSONB NOT NULL,                              -- Readable state snapshot at this version
    protected JSONB,                                            -- Encrypted copies of sensitive columns
                                                                -- e.g., {"state_snapshot": "vault:v1:..."}
    token_tx_id UUID,                                           -- Token transaction that caused this state change
    previous_commitment VARCHAR,                                -- Previous state commitment for chain verification
    commitment_config JSONB,                                    -- Config used to compute the commitment (for backward compatibility)
                                                                -- e.g., {"stateCommitmentFields": ["token_id", "owner", ...], "stateCommitmentAlgorithm": "sha256"}
                                                                -- Enables re-verification even if config changes in the future.
                                                                -- NOTE: when "identities" is included in stateCommitmentFields, entries whose
                                                                -- type is in the delegation-managed set (currently ["access"], see
                                                                -- units-token-runtime/tokenPrograms/programs/core::DELEGATION_MANAGED_IDENTITY_TYPES
                                                                -- and units-workflows/packages/db/src/reconcile.ts::MANAGED_TYPES) are filtered
                                                                -- out before hashing so a delegation grant/revoke does not invalidate the
                                                                -- prior commitment.
    timestamp TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),

    UNIQUE(token_id, state_version)                             -- Ensure unique version per token
);

COMMENT ON TABLE state_history IS 'Historical state snapshots for tokens. Stores both full state snapshots and commitment hashes for each version. Enables state reconstruction at any point in time and verification of state transitions. Links to token_transactions that caused each state change.';

-- Indexes for state_history
CREATE INDEX idx_state_history_token_id ON state_history(token_id);
CREATE INDEX idx_state_history_state_version ON state_history(state_version);
CREATE INDEX idx_state_history_state_commitment ON state_history(state_commitment);
CREATE INDEX idx_state_history_token_tx_id ON state_history(token_tx_id);
CREATE INDEX idx_state_history_timestamp ON state_history(timestamp);
CREATE INDEX idx_state_history_token_version ON state_history(token_id, state_version DESC);
CREATE INDEX idx_state_history_protected ON state_history USING GIN(protected);

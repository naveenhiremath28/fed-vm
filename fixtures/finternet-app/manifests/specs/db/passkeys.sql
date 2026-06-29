CREATE TABLE IF NOT EXISTS  user_passkeys (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    address       VARCHAR(255) NOT NULL UNIQUE,
    credential_id TEXT NOT NULL,
    display_name  VARCHAR(255),
    status        VARCHAR(50) NOT NULL DEFAULT 'active',
    created_at    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_user_passkeys_address ON user_passkeys (address);

CREATE TABLE IF NOT EXISTS  user_mpc_keys (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    address        VARCHAR(255) NOT NULL,
    passkey_id     UUID NOT NULL REFERENCES user_passkeys(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    key_id         TEXT NOT NULL,
    wallet_address VARCHAR(255) NOT NULL,
    sign_alg       VARCHAR(50) NOT NULL,
    -- KeyPurpose tag (Spec 09c §2): 'chain:ethereum' | 'chain:solana' |
    -- 'finternet:identity'. Required so the federation identity ed25519 key
    -- can coexist with the Solana chain ed25519 key (same sign_alg, distinct
    -- purpose). Default 'chain:solana' preserves the prior single-row-per-alg
    -- semantics for pre-existing rows in environments that ALTER in place.
    purpose        VARCHAR(64) NOT NULL DEFAULT 'chain:solana',
    public_key     TEXT NOT NULL,
    threshold      INTEGER NOT NULL,
    total_parties  INTEGER NOT NULL,
    status         VARCHAR(50) NOT NULL DEFAULT 'active',
    is_primary     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

    UNIQUE (address, key_id),
    UNIQUE (address, sign_alg, purpose)
);

CREATE INDEX idx_user_mpc_keys_address ON user_mpc_keys (address);

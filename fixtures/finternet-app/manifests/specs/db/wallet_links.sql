CREATE TABLE IF NOT EXISTS  user_wallet_links (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    address VARCHAR(255) NOT NULL,
    namespace VARCHAR(50) NOT NULL,
    wallet_address VARCHAR(255) NOT NULL,
    address_normalized VARCHAR(255) NOT NULL,
    caip_address VARCHAR(255) NOT NULL,
    is_evm BOOLEAN NOT NULL DEFAULT FALSE,
    linked_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

    UNIQUE (address, namespace, address_normalized, caip_address)
);

CREATE INDEX idx_user_wallet_links_address ON user_wallet_links (address);

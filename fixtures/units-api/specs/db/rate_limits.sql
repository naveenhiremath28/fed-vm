-- Set lock timeout to prevent long waits
SET lock_timeout = '2s';

-- =============================================================================
-- RATE LIMIT TIERS TABLE
-- =============================================================================
CREATE TABLE IF NOT EXISTS rate_limit_tiers (
    id              UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(50)   NOT NULL UNIQUE,
    description     TEXT,
    created_at      TIMESTAMPTZ   DEFAULT NOW()
);

-- =============================================================================
-- RATE LIMIT RULES TABLE
-- =============================================================================
CREATE TABLE IF NOT EXISTS rate_limit_rules (
    id              UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    tier_id         UUID          NOT NULL REFERENCES rate_limit_tiers(id),
    scope_pattern   VARCHAR(100)  NOT NULL,
    max_requests    INT           NOT NULL,
    window_seconds  INT           NOT NULL,
    created_at      TIMESTAMPTZ   DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_rate_limit_rules_unique ON rate_limit_rules(tier_id, scope_pattern);

RESET lock_timeout;

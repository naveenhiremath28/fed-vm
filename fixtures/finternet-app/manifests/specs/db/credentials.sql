-- =============================================================================
-- Finternet App Database Schema - Credential Integration
-- =============================================================================
--
-- Generic integration provider architecture supporting:
-- - Multiple providers (Signzy, Digilocker, Onfido, etc.)
-- - Configuration-driven provider setup
-- - Minimal PII storage (Workflow handles encryption)
--
-- Design Principles:
-- - No ENUMs (use VARCHAR for flexibility)
-- - No Foreign Keys (application-level integrity)
-- - Minimal PII (only audit-relevant data, no sensitive info)
-- - Document type determined AFTER journey completion
--
-- Database: PostgreSQL
-- =============================================================================

-- =============================================================================
-- INTEGRATION PROVIDERS TABLE
-- =============================================================================
-- Description:
--   Provider configuration for external credential/identity verification services.
--   Stores API credentials, configuration, and feature flags for integration providers
--   like Signzy, DigiLocker, etc.
--
-- Key Features:
--   - Provider-specific configuration (base URL, API version, etc.)
--   - Flow-based configuration (same provider, different flows per country)
--   - API credentials storage
--   - Feature flags for provider capabilities
--   - Status lifecycle: active, inactive, deprecated
--
-- Examples:
--   provider_key: "signzy", flow_id: "922e2a58-..." - Signzy India KYC flow
--   provider_key: "signzy", flow_id: "e6961430-..." - Signzy UAE KYC flow
--
-- Unique Constraint:
--   (provider_key, flow_id) ensures one config per provider per flow
-- =============================================================================
CREATE TABLE IF NOT EXISTS integration_providers (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider_key        VARCHAR(50) NOT NULL,                       -- Provider identifier (e.g., "signzy", "digilocker")
    provider_name       VARCHAR(100) NOT NULL,                      -- Display name (e.g., "Signzy India KYC")
    provider_type       VARCHAR(30) NOT NULL,                       -- Type: credential_provider, identity_provider, etc.
    flow_id             VARCHAR(100) NOT NULL,                      -- Flow identifier from provider
    country             VARCHAR(2),                                 -- ISO 3166-1 alpha-2 country code (NULL = global)
    config              JSONB NOT NULL DEFAULT '{}',                -- Provider configuration
                                                                    -- e.g., {"baseUrl": "https://api.signzy.tech", "apiVersion": "v3"}
    credentials         JSONB NOT NULL DEFAULT '{}',                -- API credentials
                                                                    -- e.g., {"apiKey": "..."}
    features            JSONB DEFAULT '{}',                         -- Feature flags and capabilities
                                                                    -- e.g., {"supportsCallback": true, "supportsPolling": true}
    status              VARCHAR(20) NOT NULL DEFAULT 'active',      -- Status: active, inactive, deprecated
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE integration_providers IS 'Provider configuration for external credential/identity verification services';
COMMENT ON COLUMN integration_providers.provider_key IS 'Provider identifier used in API requests (e.g., "signzy")';
COMMENT ON COLUMN integration_providers.provider_type IS 'Type of provider: credential_provider, identity_provider, payment_provider';
COMMENT ON COLUMN integration_providers.flow_id IS 'Flow identifier from the provider (e.g., Signzy flowId)';
COMMENT ON COLUMN integration_providers.country IS 'ISO 3166-1 alpha-2 country code. NULL means global/default configuration';
COMMENT ON COLUMN integration_providers.credentials IS 'API credentials for the provider';

-- Indexes for integration_providers
CREATE INDEX IF NOT EXISTS idx_integration_providers_key ON integration_providers(provider_key);
CREATE INDEX IF NOT EXISTS idx_integration_providers_flow ON integration_providers(flow_id);
CREATE INDEX IF NOT EXISTS idx_integration_providers_country ON integration_providers(country);
CREATE INDEX IF NOT EXISTS idx_integration_providers_status ON integration_providers(status);
CREATE INDEX IF NOT EXISTS idx_integration_providers_type ON integration_providers(provider_type);

-- Unique constraint: one config per provider per flow
CREATE UNIQUE INDEX IF NOT EXISTS idx_integration_providers_key_flow
    ON integration_providers(provider_key, flow_id);

-- -----------------------------------------------------------------------------
-- PROVIDER JOURNEYS TABLE
-- -----------------------------------------------------------------------------
-- Tracks provider journeys - MINIMAL DATA, NO PII
-- Document type and verification details come from Workflow after completion
CREATE TABLE IF NOT EXISTS provider_journeys (
    -- Primary Key
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- User identification (non-PII identifiers only)
    address             VARCHAR(100) NOT NULL,        -- Finternet address

    -- Provider reference (UUID of integration_providers row)
    provider_id         UUID NOT NULL,
    provider_key        VARCHAR(50) NOT NULL,         -- Denormalized for queries
    provider_name       VARCHAR(100),                 -- Denormalized for display
    country             VARCHAR(2),                   -- Country for this journey

    -- Journey identifiers (from provider)
    journey_id          VARCHAR(100) NOT NULL,

    -- URLs
    journey_url         TEXT,

    -- Status tracking
    -- Values: 'initiated', 'in_progress', 'callback_received', 'processing',
    --         'completed', 'failed', 'cancelled', 'expired'
    status              VARCHAR(30) NOT NULL DEFAULT 'initiated',

    -- Document type (determined AFTER journey completion)
    document_type       VARCHAR(50),                  -- PAN, AADHAAR, etc. - set after callback

    -- Result reference (after successful completion)
    -- Actual data is in Workflow - we just keep transaction reference
    transaction_id      VARCHAR(100),

    -- Timestamps only (for audit)
    created_at          TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    started_at          TIMESTAMP WITH TIME ZONE,
    completed_at        TIMESTAMP WITH TIME ZONE,
    expires_at          TIMESTAMP WITH TIME ZONE,

    -- Constraints
    CONSTRAINT unique_provider_journey UNIQUE (provider_key, journey_id)
);

-- Indexes
CREATE INDEX idx_provider_journeys_address ON provider_journeys(address);
CREATE INDEX idx_provider_journeys_provider_id ON provider_journeys(provider_id);
CREATE INDEX idx_provider_journeys_provider_key ON provider_journeys(provider_key);
CREATE INDEX idx_provider_journeys_country ON provider_journeys(country);
CREATE INDEX idx_provider_journeys_status ON provider_journeys(status);
CREATE INDEX idx_provider_journeys_journey_id ON provider_journeys(journey_id);
CREATE INDEX idx_provider_journeys_created ON provider_journeys(created_at DESC);

COMMENT ON TABLE provider_journeys IS 'Tracks provider journeys - minimal data, no PII';

-- -----------------------------------------------------------------------------
-- HELPER FUNCTIONS
-- -----------------------------------------------------------------------------

-- Check if user has active journey
CREATE OR REPLACE FUNCTION has_active_provider_journey(p_address VARCHAR)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM provider_journeys
        WHERE address = p_address
          AND status IN ('initiated', 'in_progress', 'callback_received', 'processing')
          AND (expires_at IS NULL OR expires_at > NOW())
    );
END;
$$ LANGUAGE plpgsql;

-- Get user's completed journeys (for reference only - actual credentials from Workflow)
CREATE OR REPLACE FUNCTION get_user_completed_journeys(p_address VARCHAR)
RETURNS TABLE (
    journey_id VARCHAR,
    provider_key VARCHAR,
    transaction_id VARCHAR,
    completed_at TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        pj.journey_id,
        pj.provider_key,
        pj.transaction_id,
        pj.completed_at
    FROM provider_journeys pj
    WHERE pj.address = p_address
      AND pj.status = 'completed'
      AND pj.transaction_id IS NOT NULL
    ORDER BY pj.completed_at DESC;
END;
$$ LANGUAGE plpgsql;

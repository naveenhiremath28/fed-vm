-- Set lock timeout to prevent long waits
SET lock_timeout = '2s';

-- =============================================================================
-- DELEGATIONS TABLE
-- =============================================================================
-- Description:
--   Stores all access delegations: allow and deny rules.
--   Labels are scoped to the grantor's owned resources.
--   A delegation targets a label (token, tokenclass, registry, user tag),
--   not a resource type. Works uniformly for accounts, tokens, and registries.
--
-- Identity model:
--   grantor_address, grantee_address, requested_by store the HASHED account
--   address (matches accounts.address and the identities JSONB on resources).
--   No FK to accounts(account_id) — label resolvers may return hashed
--   addresses that don't correspond to registered accounts.
--
-- Key Constraints:
--   - permission must be 'view', 'transact', or 'manage'
--   - rule_type must be 'allow' or 'deny'
--   - status lifecycle: active, pending, rejected, revoked, expired, cancelled
--   - self-delegation is prohibited (grantor_address != grantee_address)
--   - Non-owner-initiated deny rules land in status='pending' with rule_type='deny'
--     until the owner approves via delegation signal; owner-initiated deny is
--     synchronous (status='active', rule_type='deny').
--
-- API: mutations via /v1/workflows/execute, reads via /v1/delegations/list|check
-- =============================================================================
CREATE TABLE IF NOT EXISTS delegations (
    id                  UUID          PRIMARY KEY,
    grantor_address     VARCHAR(255)  NOT NULL,
    grantee_address     VARCHAR(255)  NOT NULL,
    label               VARCHAR(255)  NOT NULL,
    permission          VARCHAR(20)   NOT NULL,
    rule_type           VARCHAR(10)   NOT NULL DEFAULT 'allow',
    status              VARCHAR(20)   NOT NULL DEFAULT 'active',
    expires_at          TIMESTAMPTZ,
    requested_by        VARCHAR(255),
    approved_at         TIMESTAMPTZ,
    revoked_at          TIMESTAMPTZ,
    workflow_id         UUID,
    allowed_operations  JSONB         NOT NULL DEFAULT '{}',
    created_at          TIMESTAMPTZ   DEFAULT NOW(),
    updated_at          TIMESTAMPTZ   DEFAULT NOW(),

    CONSTRAINT chk_permission CHECK (permission IN ('view', 'transact', 'manage')),
    CONSTRAINT chk_rule_type CHECK (rule_type IN ('allow', 'deny')),
    CONSTRAINT chk_status CHECK (status IN ('active', 'pending', 'rejected', 'revoked', 'expired', 'cancelled')),
    CONSTRAINT chk_no_self_delegation CHECK (grantor_address != grantee_address)
);

-- Idempotent upgrade for environments created before the allowed_operations column existed,
-- including those that ran the interim `metadata` column from the previous migration.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name = 'delegations' AND column_name = 'metadata'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name = 'delegations' AND column_name = 'allowed_operations'
    ) THEN
        EXECUTE 'ALTER TABLE delegations RENAME COLUMN metadata TO allowed_operations';
    END IF;
END$$;

ALTER TABLE delegations ADD COLUMN IF NOT EXISTS allowed_operations JSONB NOT NULL DEFAULT '{}';

-- Prevent duplicate active/pending delegations for the same grantor+grantee+label+permission+rule_type.
-- Includes rule_type so a pending-allow and pending-deny for the same tuple can coexist.
CREATE UNIQUE INDEX IF NOT EXISTS idx_delegations_unique_active
ON delegations (grantor_address, grantee_address, label, permission, rule_type)
WHERE status IN ('active', 'pending');

-- Hot-path index: find active delegations for a grantee (cache miss query)
CREATE INDEX IF NOT EXISTS idx_delegations_grantee ON delegations(grantee_address, status);

-- Grantor lookups: list delegations I've granted
CREATE INDEX IF NOT EXISTS idx_delegations_grantor ON delegations(grantor_address, status);

-- Label lookups: find delegations by label
CREATE INDEX IF NOT EXISTS idx_delegations_label ON delegations(label, status);

-- Compound index: find specific delegation for grantee on a label+permission
CREATE INDEX IF NOT EXISTS idx_delegations_grantee_label ON delegations(grantee_address, label, permission, status);

-- Workflow tracking
CREATE INDEX IF NOT EXISTS idx_delegations_workflow ON delegations(workflow_id);

RESET lock_timeout;

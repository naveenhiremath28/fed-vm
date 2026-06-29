-- Migration 005: instance_keys table for key pre-registration (ADR-006)
--
-- Each UNITS instance must pre-register its signing key with the registry
-- before onboarding. On capability-doc publish, the registry verifies the
-- presented key matches a pre-registered entry. Malicious instances cannot
-- register with arbitrary keys.
--
-- For v1, pre-registration is a manual DB insert (operator action).

CREATE TABLE IF NOT EXISTS instance_keys (
    instance_namespace VARCHAR(255) NOT NULL,
    key_id            VARCHAR(255) NOT NULL,
    algorithm         VARCHAR(32)  NOT NULL DEFAULT 'ed25519',
    public_key        VARCHAR(512) NOT NULL,
    status            VARCHAR(32)  NOT NULL DEFAULT 'pending',
    registered_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    activated_at      TIMESTAMPTZ,
    PRIMARY KEY (instance_namespace, key_id)
);

COMMENT ON TABLE instance_keys IS 'Pre-registered instance signing keys. status: pending → active on first verified capability publish. ADR-006.';
COMMENT ON COLUMN instance_keys.status IS 'pending | active | superseded | revoked';

CREATE INDEX IF NOT EXISTS idx_instance_keys_status ON instance_keys(status);

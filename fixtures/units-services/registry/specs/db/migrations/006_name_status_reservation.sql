-- Migration 006: add status + expires_at to registered_names (ADR-007)
--
-- status: 'reserved' (name locked during signup, expires_at set) or
--         'active' (committed account, expires_at = NULL or 0).
-- expires_at: NULL/zero = active forever. Non-zero = reservation expiry
--             or account lock expiry (reusable for future lock-user flows).

ALTER TABLE registered_names
  ADD COLUMN IF NOT EXISTS status VARCHAR(32) NOT NULL DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS challenge_id VARCHAR(255);

COMMENT ON COLUMN registered_names.status IS 'reserved | active | locked';
COMMENT ON COLUMN registered_names.expires_at IS 'NULL = active forever. Non-zero = reservation/lock expiry.';

CREATE INDEX IF NOT EXISTS idx_registered_names_status ON registered_names(status);

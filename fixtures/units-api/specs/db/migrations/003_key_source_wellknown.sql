-- Migration 003: key_source + vault_key_name on key_references (ADR-005)
-- Distinguishes how each key is managed: mpc (Silence Labs), vault_transit
-- (Vault), or external (client-managed). vault_key_name is the Vault Transit
-- key name, only set for key_source='vault_transit'.

ALTER TABLE key_references
  ADD COLUMN IF NOT EXISTS key_source VARCHAR(32) NOT NULL DEFAULT 'mpc',
  ADD COLUMN IF NOT EXISTS vault_key_name VARCHAR(255);

COMMENT ON COLUMN key_references.key_source IS 'mpc | vault_transit | external';
COMMENT ON COLUMN key_references.vault_key_name IS 'Vault Transit key name; only for key_source=vault_transit';

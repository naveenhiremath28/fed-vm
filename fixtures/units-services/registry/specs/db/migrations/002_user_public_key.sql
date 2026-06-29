-- ============================================================================
-- units-services/registry  -- 002_user_public_key
-- Spec 09 §7 — anchor the user-key boundary in the signed NameRecord by
-- recording the 32-byte Ed25519 public key that signed the inner
-- RegisterName envelope. Required for cross-instance verifiers to
-- re-derive `did:units:0x<hex(pubkey)>` and reject mismatched DIDs.
--
-- Backfill: NONE.
--   * Smoke/dev wipes the volume on cold runs.
--   * Production has no `registered_names` rows yet (Slice 4 hasn't gone GA).
-- Legacy rows from `register-names.sh` (empty user envelope path) land
-- here with the default '' bytea; the signer omits the field from the
-- canonical body when empty so existing JWS signatures stay verifiable.
-- See units-services/registry/src/services/signer.go::canonicalize.
-- ============================================================================

BEGIN;

ALTER TABLE registered_names
    ADD COLUMN IF NOT EXISTS user_public_key BYTEA NOT NULL DEFAULT ''::bytea;

COMMENT ON COLUMN registered_names.user_public_key IS
    'Raw 32-byte Ed25519 public key of the user that signed the inner RegisterName envelope (Spec 09 §7). Empty bytea for legacy rows registered without a user-key boundary.';

COMMIT;

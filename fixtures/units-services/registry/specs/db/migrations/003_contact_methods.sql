-- ============================================================================
-- units-services/registry  -- 003_contact_methods
-- Plan §"Contact-Method Resolution" (G13) — make email/phone the
-- federation routing key for signup/login. The registry gains HASHED-ONLY
-- contact columns (canonical.HashContact == hex(sha256(lower(trim(x)))));
-- no recoverable PII is centralised. email_hash/phone_hash are
-- federation-wide UNIQUE so a contact maps to exactly one DID/home and
-- login routing is deterministic.
--
-- Backfill: NONE.
--   * Smoke/dev wipes the volume on cold runs.
--   * Production has no `registered_names` rows yet (Slice 4 not GA).
-- Legacy / address-only rows land here with the default '' and are
-- EXEMPT from the unique constraint via the partial index (WHERE <> '').
-- The signer omits email_hash/phone_hash from the canonical body when
-- empty so existing JWS signatures stay byte-identical and verifiable.
-- See units-services/registry/src/services/signer.go::canonicalize.
-- ============================================================================

BEGIN;

ALTER TABLE registered_names
    ADD COLUMN IF NOT EXISTS email_hash VARCHAR(64) NOT NULL DEFAULT '',
    ADD COLUMN IF NOT EXISTS phone_hash VARCHAR(64) NOT NULL DEFAULT '';

COMMENT ON COLUMN registered_names.email_hash IS
    'canonical.HashContact(email) = hex(sha256(lower(trim(email)))). Federation-wide-unique (partial index). Empty = address-only/legacy row. Hashed-only: no recoverable PII in the central registry (plan G13).';
COMMENT ON COLUMN registered_names.phone_hash IS
    'canonical.HashContact(phone) over E.164 plaintext. Federation-wide-unique (partial index). Empty = address-only/legacy row. Hashed-only (plan G13).';

-- Federation-wide uniqueness, legacy/empty rows exempt. This index is
-- also the race-loser backstop behind the service-layer pre-check that
-- returns CONTACT_TAKEN (mirrors the address PK / NAME_TAKEN pattern).
CREATE UNIQUE INDEX IF NOT EXISTS uq_registered_names_email_hash
    ON registered_names (email_hash) WHERE email_hash <> '';
CREATE UNIQUE INDEX IF NOT EXISTS uq_registered_names_phone_hash
    ON registered_names (phone_hash) WHERE phone_hash <> '';

COMMIT;

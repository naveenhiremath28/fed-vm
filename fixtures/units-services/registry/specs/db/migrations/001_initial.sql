-- ============================================================================
-- units-services/registry  -- initial schema (Spec 04b §4)
-- Slice 4 — names, instances, replay protection, audit log
-- Deferred to v2: lifecycle_history, migration_records, reconciliation_*,
--                metering_records, audit_anchors, telemetry_records
-- ============================================================================

BEGIN;

-- ─────────────────────────────────────────────────────────────────────────
-- registered_names — atomic uniqueness lives here. PK on `name`.
-- The DB unique index is the race-killer for concurrent RegisterName calls
-- across replicas.
-- ─────────────────────────────────────────────────────────────────────────
-- registered_names is the atomic federation account-claim table.
-- Uniqueness key = `address` = SHA-256(lower(trim(plaintext address)))
-- hex (64 chars), byte-identical with units-api utils.HashValue. The
-- wire carries the PLAINTEXT address; the registry hashes it server-side
-- at this storage boundary. Restores the pre-federation infra
-- account-uniqueness guarantee (old accounts.address UNIQUE). `name`
-- removed; `did` kept indexed but NON-UNIQUE (resolution/routing only).
-- The address PK replaces the former name PK — destructive shape change;
-- the federation registry is pre-GA and recreated from this DDL (the
-- smoke runs a fresh DB).
CREATE TABLE registered_names (
    address        VARCHAR(64)  PRIMARY KEY,
    did            VARCHAR(255) NOT NULL,
    home_instance  VARCHAR(255) NOT NULL,
    version        INT          NOT NULL DEFAULT 1,
    signed_record  JSONB        NOT NULL,
    signed_by      VARCHAR(255) NOT NULL,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_registered_names_did  ON registered_names(did);
CREATE INDEX idx_registered_names_home ON registered_names(home_instance);

COMMENT ON TABLE  registered_names  IS 'Atomic federation account claims. PK = SHA-256 hash of plaintext address; enforces global account uniqueness (pre-federation infra guarantee).';
COMMENT ON COLUMN registered_names.signed_record IS 'Full JWS payload returned to clients; canonical JSON per RFC 8785, Ed25519-signed by the registrar.';
COMMENT ON COLUMN registered_names.signed_by     IS 'Registrar identity that issued the signature.';

-- ─────────────────────────────────────────────────────────────────────────
-- registered_instances — capability + pubkey directory mirror.
-- Self-bind invariant: signed_by MUST equal instance (enforced in
-- application code; see Spec 04b §8.1).
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE registered_instances (
    instance       VARCHAR(255) PRIMARY KEY,
    api_url        VARCHAR(512) NOT NULL,
    ulip_url       VARCHAR(512) NOT NULL,
    public_key     VARCHAR(255) NOT NULL,
    capability     JSONB        NOT NULL,
    signed_by      VARCHAR(255) NOT NULL,
    last_seen_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT capability_self_bind CHECK (signed_by = instance)
);

COMMENT ON TABLE  registered_instances IS 'Per-instance capability + pubkey mirror, signed by the instance itself.';
COMMENT ON COLUMN registered_instances.public_key IS 'Ed25519 public key, base64-std encoded.';

-- ─────────────────────────────────────────────────────────────────────────
-- request_log — replay-protection cache.
-- (caller_instance, txn_id) is the dedup key for ULIP envelopes
-- (Spec 04b §8.2). `method` is kept as a non-PK column for forensic
-- readability only; it does NOT widen the dedup key.
-- TTL 7 days by default (Spec 01 §6.4); purge job removes expired rows.
-- response_json is NULL while a row is reserved but not yet completed.
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE request_log (
    caller_instance VARCHAR(255) NOT NULL,
    txn_id          VARCHAR(255) NOT NULL,
    method          VARCHAR(64)  NOT NULL,
    response_json   JSONB,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    expires_at      TIMESTAMPTZ  NOT NULL,
    PRIMARY KEY (caller_instance, txn_id)
);
CREATE INDEX idx_request_log_expires ON request_log(expires_at);

COMMENT ON TABLE request_log IS 'Replay-protection cache. Second arrival returns cached response without re-execution.';

-- ─────────────────────────────────────────────────────────────────────────
-- audit_log — append-only audit of every state change.
-- Forever-retained in v1 (small volume, forensics-grade).
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE audit_log (
    id             BIGSERIAL    PRIMARY KEY,
    actor_instance VARCHAR(255) NOT NULL,
    action         VARCHAR(64)  NOT NULL,
    subject        VARCHAR(255) NOT NULL,
    before_json    JSONB,
    after_json     JSONB        NOT NULL,
    signed_request JSONB        NOT NULL,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_audit_log_subject ON audit_log(action, subject, created_at);

COMMENT ON TABLE  audit_log IS 'Append-only forensic log of all registry state changes.';
COMMENT ON COLUMN audit_log.action  IS 'register_name | update_name_home | put_capability | migrate_name';
COMMENT ON COLUMN audit_log.subject IS 'The name or instance namespace acted on.';
COMMENT ON COLUMN audit_log.signed_request IS 'Canonical envelope retained for forensic replay.';

-- ─────────────────────────────────────────────────────────────────────────
-- Triggers: keep updated_at fresh on registered_* tables.
-- ─────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_registered_names_updated_at
  BEFORE UPDATE ON registered_names
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_registered_instances_updated_at
  BEFORE UPDATE ON registered_instances
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

COMMIT;

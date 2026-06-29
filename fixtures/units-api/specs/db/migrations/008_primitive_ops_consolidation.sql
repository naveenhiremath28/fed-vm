-- 008 — primitive_ops consolidation (federation refactor).
--
-- primitive_ops becomes the SINGLE per-(txn,op) row that owns the entire op
-- lifecycle: gateway HTTP dedup, the three outbox hops (command→Kafka,
-- completion→source, signal→Restate), and the engine execution/dedup record.
-- This replaces primitive_idempotency_log, primitive_command_outbox,
-- workflow_signal_outbox (units-api) and idempotency_cache,
-- engine_completion_outbox (token-engine) — all dropped in 012 / engine 004.
--
-- Concurrency model: every column group below has exactly ONE writer and is
-- written via a targeted `UPDATE ... WHERE (txn_id, op_seq)` (never a full-row
-- upsert). Groups are disjoint, so concurrent writers (gateway, engine, pollers,
-- completion handler — up to 6 across Go + Rust) never clobber each other.
-- The engine writes its columns (C, D-init) INSIDE the same sqlx transaction as
-- the token state mutation, preserving exactly-once execution.

ALTER TABLE primitive_ops
    -- identity / dedup key attribute (the old idempotency PK was
    -- (caller_instance, txn_id, op_seq); op_seq is unique within a txn so
    -- (txn_id, op_seq) remains the PK and caller_instance is a guarded attribute).
    ADD COLUMN IF NOT EXISTS caller_instance     TEXT,

    -- (A) gateway HTTP dedup  [owner: gateway admit]
    ADD COLUMN IF NOT EXISTS request_hash        TEXT,
    ADD COLUMN IF NOT EXISTS admit_status        TEXT,
    ADD COLUMN IF NOT EXISTS admit_response      JSONB,
    ADD COLUMN IF NOT EXISTS admit_error         TEXT,

    -- (B) command outbox  gateway → Kafka  [owner: gateway admit + command poller]
    ADD COLUMN IF NOT EXISTS command_status      TEXT,
    ADD COLUMN IF NOT EXISTS command_kafka_key   TEXT,
    ADD COLUMN IF NOT EXISTS command_payload     JSONB,
    ADD COLUMN IF NOT EXISTS command_attempts    INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS command_next_at     TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS command_error       TEXT,
    ADD COLUMN IF NOT EXISTS command_sent_at     TIMESTAMPTZ,

    -- (C) engine dedup + execution  [owner: token-engine, written IN the state tx]
    ADD COLUMN IF NOT EXISTS engine_status       TEXT,
    ADD COLUMN IF NOT EXISTS engine_result       JSONB,
    ADD COLUMN IF NOT EXISTS engine_executed_at  TIMESTAMPTZ,

    -- (D) completion outbox  engine → source  [owner: token-engine + completion poller]
    ADD COLUMN IF NOT EXISTS completion_status   TEXT,
    ADD COLUMN IF NOT EXISTS completion_target   TEXT,
    ADD COLUMN IF NOT EXISTS completion_payload  JSONB,
    ADD COLUMN IF NOT EXISTS completion_attempts INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS completion_next_at  TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS completion_error    TEXT,
    ADD COLUMN IF NOT EXISTS completion_sent_at  TIMESTAMPTZ,

    -- (E) signal outbox  source → Restate  [owner: completion handler + signal poller; SOURCE only]
    ADD COLUMN IF NOT EXISTS signal_status       TEXT,
    ADD COLUMN IF NOT EXISTS signal_name         TEXT,
    ADD COLUMN IF NOT EXISTS signal_workflow     TEXT,
    ADD COLUMN IF NOT EXISTS signal_workflow_id  TEXT,
    ADD COLUMN IF NOT EXISTS signal_payload      JSONB,
    ADD COLUMN IF NOT EXISTS signal_attempts     INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS signal_next_at      TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS signal_error        TEXT,
    ADD COLUMN IF NOT EXISTS signal_sent_at      TIMESTAMPTZ;

-- Per-hop partial indexes so each poller scans only its own pending rows.
--
-- PROD NOTE: these are plain (non-CONCURRENT) CREATE INDEX. On a fresh/small
-- primitive_ops table (the case here — pre-GA) that is fine. On a LARGE existing
-- table a plain CREATE INDEX takes a SHARE lock that blocks writes for the build
-- duration. If this migration is ever applied to a large primitive_ops in prod,
-- build these three partial indexes out-of-band with CREATE INDEX CONCURRENTLY
-- (which must run OUTSIDE a transaction block — so it cannot be a transaction-
-- wrapped Flyway migration; run it as a separate non-transactional step).
CREATE INDEX IF NOT EXISTS idx_primitive_ops_command_pending
    ON primitive_ops (command_next_at)
    WHERE command_status IS NOT NULL AND command_status <> 'sent';

CREATE INDEX IF NOT EXISTS idx_primitive_ops_completion_pending
    ON primitive_ops (completion_next_at)
    WHERE completion_status IS NOT NULL AND completion_status <> 'sent';

CREATE INDEX IF NOT EXISTS idx_primitive_ops_signal_pending
    ON primitive_ops (signal_next_at)
    WHERE signal_status IS NOT NULL AND signal_status <> 'sent';

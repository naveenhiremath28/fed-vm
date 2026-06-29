-- 012 — drop the federation tables consolidated into primitive_ops / transactions.
--
-- Clean removal (pre-GA; the harness validates via clean restart, no in-flight
-- transactions to preserve):
--   * primitive_plan_intents     → plan now lives in transactions (009).
--   * primitive_idempotency_log   → gateway HTTP dedup now in primitive_ops (A).
--   * primitive_command_outbox    → command outbox now in primitive_ops (B).
--   * workflow_signal_outbox      → signal outbox now in primitive_ops (E).
-- (idempotency_cache + engine_completion_outbox are dropped by engine migration 004.)

DROP TABLE IF EXISTS primitive_plan_intents;
DROP TABLE IF EXISTS primitive_idempotency_log;
DROP TABLE IF EXISTS primitive_command_outbox;
DROP TABLE IF EXISTS workflow_signal_outbox;

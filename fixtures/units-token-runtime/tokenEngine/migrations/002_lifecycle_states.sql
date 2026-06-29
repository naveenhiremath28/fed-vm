-- Spec 02 / 07a §2 — Federation lifecycle additions on `transactions`.
--
-- Adds:
--   * status_v2     — extended lifecycle (prepared, committing, auto_reversing,
--                     reversed, stuck) without breaking existing readers of
--                     `status`. New writers may populate both columns.
--   * reverses_txn  — references a parent txn for reversal-class operations
--                     (Credit / Debit with reverses_txn).
--   * op_seq        — sequence number within a multi-op txn.

ALTER TABLE transactions
    ADD COLUMN IF NOT EXISTS status_v2    TEXT,
    ADD COLUMN IF NOT EXISTS reverses_txn TEXT,
    ADD COLUMN IF NOT EXISTS op_seq       INTEGER NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS idx_transactions_reverses_txn
    ON transactions (reverses_txn)
    WHERE reverses_txn IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_transactions_status_v2
    ON transactions (status_v2)
    WHERE status_v2 IS NOT NULL;

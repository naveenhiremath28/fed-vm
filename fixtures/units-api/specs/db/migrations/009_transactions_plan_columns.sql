-- 009 — promote the saga plan into the transactions table (federation refactor).
--
-- The executable plan used to live in primitive_plan_intents (dropped in 012),
-- duplicated in transactions.metadata.operation_plan and the Restate payload.
-- It now lives as first-class columns on transactions:
--   * SOURCE writes them at submit (one row, status_v2 progresses to committed).
--   * DEST creates its own transactions row on the first inbound primitive,
--     carrying the plan it validates subsequent inbound primitives against,
--     marked status_v2='inbound' (a non-coordinator row).
--
-- plan_steps stores the FLATTENED step list (1-4 plus compensation opSeqs
-- 101/102/201/202), so the inbound trust boundary can look up any opSeq —
-- identical content to the old primitive_plan_intents.steps.
-- status_v2 is an unconstrained VARCHAR(32), so 'inbound' needs no constraint change.

ALTER TABLE transactions
    ADD COLUMN IF NOT EXISTS template_name       VARCHAR(128),
    ADD COLUMN IF NOT EXISTS template_version    VARCHAR(32),
    ADD COLUMN IF NOT EXISTS operation_name      VARCHAR(64),
    ADD COLUMN IF NOT EXISTS plan_hash           TEXT,
    ADD COLUMN IF NOT EXISTS asset_selector_hash TEXT,
    ADD COLUMN IF NOT EXISTS plan_steps          JSONB,
    ADD COLUMN IF NOT EXISTS plan_participants   JSONB;

-- The inbound trust boundary reads the plan row by (caller, txn). On the dest
-- the caller is initiator_instance; partial index keeps that lookup cheap and
-- lets operator tooling filter the new non-coordinator rows out.
CREATE INDEX IF NOT EXISTS idx_transactions_inbound
    ON transactions (initiator_instance)
    WHERE status_v2 = 'inbound';

-- 004_workflow_ops.sql — units-federation Slice 0
-- Workflow ops audit table populated by every workflow primitive
-- (Lock, CreateIncoming, CommitDebit, CommitCredit, Reverse, ...).
-- Mirrors the schema documented in docs/specs/units-federation/07a-migration-scripts.md
-- §1 (workflow_ops table) so units-api can serve the per-txn audit list
-- exposed by /v1/transactions/status.

BEGIN;

CREATE TABLE IF NOT EXISTS workflow_ops (
  txn_id     VARCHAR(255) NOT NULL,
  op_seq     INT          NOT NULL,
  op_type    VARCHAR(64)  NOT NULL,
  details    JSONB,
  result     JSONB,
  created_at TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
  PRIMARY KEY (txn_id, op_seq)
);

CREATE INDEX IF NOT EXISTS idx_workflow_ops_txn
  ON workflow_ops(txn_id);
CREATE INDEX IF NOT EXISTS idx_workflow_ops_op_type
  ON workflow_ops(op_type, created_at);

COMMENT ON TABLE workflow_ops IS 'Per-primitive audit row written by every federation workflow op (txn_id, op_seq) is unique.';

COMMIT;

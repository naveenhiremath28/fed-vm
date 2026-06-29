-- 002_backfill.sql — units-federation Slice 0
-- Phase 1.2: populate the new columns from existing data.
-- Run AFTER 001 and BEFORE 003. Idempotent — safe to re-run.
-- The instance namespace is provided via psql var:
--   psql -v instance_namespace="'a.finternet.global'" -f 002_backfill.sql
-- See docs/specs/units-federation/07a-migration-scripts.md §1.2

BEGIN;

UPDATE accounts
SET home_instance = :instance_namespace
WHERE home_instance = '';

UPDATE key_references
SET instance_namespace = :instance_namespace
WHERE instance_namespace = '';

UPDATE tokens
SET home_instance = :instance_namespace
WHERE home_instance = '';

UPDATE transactions
SET initiator_instance = :instance_namespace
WHERE initiator_instance = '';

UPDATE delegations
SET delegator_instance = :instance_namespace,
    delegatee_instance = :instance_namespace
WHERE delegator_instance = '' OR delegatee_instance = '';

-- Translate legacy status to status_v2.
UPDATE transactions
   SET status_v2 = CASE status
     WHEN 'completed'           THEN 'committed'
     WHEN 'failed'              THEN 'aborted'
     WHEN 'cancelled'           THEN 'aborted'
     WHEN 'awaiting_signature'  THEN 'committing'
     WHEN 'processing'          THEN 'committing'
     WHEN 'pending'             THEN 'submitted'
     WHEN 'submitted'           THEN 'submitted'
     ELSE 'submitted'
   END
WHERE status_v2 = 'submitted' AND status IS NOT NULL;

-- Verification query — should return zero rows.
SELECT 'orphan_home_instance', COUNT(*) FROM accounts WHERE home_instance = ''
UNION ALL
SELECT 'orphan_status_v2', COUNT(*) FROM transactions
       WHERE status_v2 IS NULL OR (status IS NOT NULL AND status_v2 = 'submitted' AND status NOT IN ('submitted','pending'));

COMMIT;

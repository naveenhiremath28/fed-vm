-- Prisma migration: rename workflows.workflow_id -> txn_id; add federation columns.
--
-- The `workflow_ops` table is owned by units-api (specs/db/migrations/004_workflow_ops.sql).
-- This migration only modifies the `workflows` table that Prisma owns.
--
-- Idempotent: safe to re-run via the smoke bootstrap.

-- 1. Add new columns (nullable for backfill).
ALTER TABLE "workflows"
  ADD COLUMN IF NOT EXISTS "caller_instance"   VARCHAR(255),
  ADD COLUMN IF NOT EXISTS "initiator_account" VARCHAR(255),
  ADD COLUMN IF NOT EXISTS "outcome"           JSONB,
  ADD COLUMN IF NOT EXISTS "retry_attempts"    INT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS "last_error"        TEXT;

-- 2. Backfill initiator_account from existing address column (if address still present).
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'workflows' AND column_name = 'address'
  ) THEN
    UPDATE "workflows" SET "initiator_account" = "address"
    WHERE "initiator_account" IS NULL;
  END IF;
END $$;

-- 3. Drop the old address column if still present.
ALTER TABLE "workflows" DROP COLUMN IF EXISTS "address";

-- 4. Rename workflow_id -> txn_id (only if the old column still exists).
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'workflows' AND column_name = 'workflow_id'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'workflows' AND column_name = 'txn_id'
  ) THEN
    ALTER TABLE "workflows" RENAME COLUMN "workflow_id" TO "txn_id";
  END IF;
END $$;

#!/bin/sh
# Per-instance bootstrap — applies DDL + migrations + NFH-T/REF-NFT seeds to a single
# postgres. Parameterised version of the original
# units-automation/tests/smoke/bootstrap.sh, which targeted both postgres-a
# and postgres-b at once. We split that here so each instance stack can boot
# independently.
#
# Env required:
#   PGURL                e.g. postgres://units:units@postgres-1:5432/units
#   INSTANCE_NAMESPACE   e.g. a.local / b.local
#
# Volumes expected (read-only):
#   /ddl-api             ← units-api/specs/db
#   /migrations-api      ← units-api/specs/db/migrations
#   /seed-api            ← units-api/scripts/seed (optional — skipped if absent)
#   /migrations-engine   ← units-token-runtime/tokenEngine/migrations
#   /migrations-prisma   ← units-workflows/packages/workflow-db/prisma/migrations

set -eu

: "${PGURL:?PGURL is required}"
: "${INSTANCE_NAMESPACE:?INSTANCE_NAMESPACE is required}"

apk add --no-cache postgresql-client >/dev/null 2>&1 || true

wait_for () {
  i=0
  until psql "$PGURL" -c "select 1" >/dev/null 2>&1; do
    i=$((i+1))
    if [ $i -gt 60 ]; then
      echo "[bootstrap] $PGURL not reachable after 60s"
      exit 1
    fi
    sleep 1
  done
  echo "[bootstrap] $PGURL reachable"
}

echo "[bootstrap] target=$INSTANCE_NAMESPACE"
wait_for

echo "[bootstrap] applying base DDL"
for f in /ddl-api/accounts.sql \
         /ddl-api/tokens_transactions.sql \
         /ddl-api/token_programs.sql \
         /ddl-api/registry.sql \
         /ddl-api/workflow_registry.sql \
         /ddl-api/workflows.sql \
         /ddl-api/rate_limits.sql \
         /ddl-api/add_identities_columns.sql \
         /ddl-api/api_clients.sql \
         /ddl-api/scopes.sql \
         /ddl-api/delegations.sql \
         /ddl-api/rbac_identity_collapse.sql \
         /ddl-api/flat_permissions_backfill.sql; do
  [ -f "$f" ] || continue
  echo "[bootstrap]   <- $(basename "$f")"
  psql "$PGURL" -v ON_ERROR_STOP=1 -f "$f"
done

echo "[bootstrap] applying federation migrations"
for f in /migrations-api/*.sql; do
  echo "[bootstrap]   <- $(basename "$f")"
  psql "$PGURL" -v ON_ERROR_STOP=1 \
    -v instance_namespace="'$INSTANCE_NAMESPACE'" -f "$f"
done

echo "[bootstrap] applying engine migrations"
for f in /migrations-engine/*.sql; do
  echo "[bootstrap]   <- $(basename "$f")"
  psql "$PGURL" -v ON_ERROR_STOP=1 -f "$f"
done

echo "[bootstrap] applying workflow Prisma migrations"
for f in /migrations-prisma/*/migration.sql; do
  [ -f "$f" ] || continue
  echo "[bootstrap]   <- $(basename "$(dirname "$f")")/migration.sql"
  psql "$PGURL" -v ON_ERROR_STOP=1 -f "$f"
done

if [ -d /seed-api ]; then
  echo "[bootstrap] applying units-api seed fixtures (token programmes, classes, scopes, …)"
  # Fail-open per file: mirrors upstream `units-api/Makefile` `db-seed`, which
  # also tolerates errors via `|| true`. Some seed files (e.g. 07-api-clients)
  # were written against newer DDL than the federation bootstrap applies; we
  # want the compatible ones (01–06, 10) to land and incompatible rows to log
  # rather than abort the entire bootstrap.
  for f in /seed-api/*.sql; do
    [ -f "$f" ] || continue
    echo "[bootstrap]   <- $(basename "$f")"
    psql "$PGURL" -v ON_ERROR_STOP=1 -f "$f" \
      || echo "[bootstrap]   !! $(basename "$f") failed — continuing (schema drift vs federation DDL)"
  done
fi

echo "[bootstrap] seeding NFH-T and REF-NFT programs + classes + configs"
psql "$PGURL" -v ON_ERROR_STOP=1 <<'SQL'
CREATE EXTENSION IF NOT EXISTS pgcrypto;

INSERT INTO token_programs (id, program_id, name, description, version,
                            supported_standards, supported_operations,
                            identities, status)
VALUES (gen_random_uuid(), 'reference-ft', 'Reference FT Program',
        'Reference fungible token program for smoke', '1.0.0',
        '["UNITS-FT"]'::jsonb,
        '["mint","burn","transfer","lock","unlock"]'::jsonb,
        '[]'::jsonb,
        'active')
ON CONFLICT (program_id) DO NOTHING;

INSERT INTO token_classes (id, token_class, token_standard, name, description,
                           schema, identities, metadata, status)
VALUES (gen_random_uuid(), 'NFH-T', 'UNITS-FT', 'NFH Token',
        'Smoke-test fungible token',
        '{"type":"object","properties":{}}'::jsonb,
        '[]'::jsonb,
        '{"decimals":2,"symbol":"NFH-T","minBalance":"0","maxSupply":"1000000000"}'::jsonb,
        'active')
ON CONFLICT (token_class) DO UPDATE SET name = EXCLUDED.name;

INSERT INTO token_class_configs (id, token_class, token_class_id, program_id, status)
SELECT gen_random_uuid(), 'NFH-T', tc.id, 'reference-ft', 'active'
FROM token_classes tc WHERE tc.token_class = 'NFH-T'
ON CONFLICT (token_class) DO NOTHING;

INSERT INTO token_programs (id, program_id, name, description, version,
                            supported_standards, supported_operations,
                            identities, config, status)
VALUES (gen_random_uuid(), 'reference-nft', 'Reference Non-Fungible Token Program',
        'Reference NFT program for unique-ownership primitive transfer smoke tests', '1.0.0',
        '["UNITS-NFT","ERC-721"]'::jsonb,
        '["mint","burn","transfer","lock","unlock","create_incoming","reject_incoming","commit_debit","commit_credit"]'::jsonb,
        '[]'::jsonb,
        '{"enableStateHistory":true,"primitiveAssetModel":"unique_ownership"}'::jsonb,
        'active')
ON CONFLICT (program_id) DO UPDATE SET
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

INSERT INTO token_classes (id, token_class, token_standard, name, description,
                           schema, identities, metadata, status)
VALUES (gen_random_uuid(), 'REF-NFT', 'UNITS-NFT', 'Reference NFT',
        'Smoke-test non-fungible token for unique-ownership transfer',
        '{"type":"object","properties":{"serial":{"type":"string"},"title":{"type":"string"}}}'::jsonb,
        '[]'::jsonb,
        '{"symbol":"REF-NFT","fungible":false,"transferable":true,"assetModel":"unique_ownership"}'::jsonb,
        'active')
ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    schema = EXCLUDED.schema,
    identities = EXCLUDED.identities,
    metadata = EXCLUDED.metadata,
    status = EXCLUDED.status,
    updated_at = NOW();

INSERT INTO token_class_configs (id, token_class, token_class_id, program_id,
                                 pre_hooks, post_hooks, operation_overrides,
                                 config, status)
SELECT gen_random_uuid(), 'REF-NFT', tc.id, 'reference-nft',
       '[]'::jsonb, '[]'::jsonb, '{}'::jsonb,
       '{"stateCommitmentAlgorithm":"sha256"}'::jsonb,
       'active'
FROM token_classes tc WHERE tc.token_class = 'REF-NFT'
ON CONFLICT (token_class) DO UPDATE SET
    token_class_id = EXCLUDED.token_class_id,
    program_id = EXCLUDED.program_id,
    pre_hooks = EXCLUDED.pre_hooks,
    post_hooks = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

INSERT INTO token_programs (id, program_id, name, description, version,
                            supported_standards, supported_operations,
                            identities, config, status)
VALUES (gen_random_uuid(), 'nfh-voucher', 'NFH Voucher Token Program',
        'Purpose-bound semi-fungible voucher program for policy-bound primitive split transfers', '1.0.0',
        '["UNITS-SFT"]'::jsonb,
        '["mint","issue","redeem","revoke","lock","unlock","create_incoming","reject_incoming","commit_debit","commit_credit","credit"]'::jsonb,
        '[]'::jsonb,
        '{"enableStateHistory":true,"primitiveAssetModel":"semi_fungible_policy_bound"}'::jsonb,
        'active')
ON CONFLICT (program_id) DO UPDATE SET
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

INSERT INTO token_classes (id, token_class, token_standard, name, description,
                           schema, identities, metadata, status)
VALUES (gen_random_uuid(), 'NFH-XFER-MV', 'UNITS-SFT', 'Transferable Meal Voucher',
        'Harness-only transferable voucher class for PLAN-5 federation split tests',
        '{"type":"object","properties":{"value":{"type":"string"},"categoryLimits":{"type":"object"},"status":{"type":"string"},"expiryDate":{"type":"string"}}}'::jsonb,
        '[]'::jsonb,
        '{"decimals":2,"symbol":"NFH-XFER-MV","fungible":false,"category":"voucher","transferable":true,"redeemableCategories":["groceries","meals"],"escrowCurrency":"USDC"}'::jsonb,
        'active')
ON CONFLICT (token_class) DO UPDATE SET
    token_standard = EXCLUDED.token_standard,
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    schema = EXCLUDED.schema,
    identities = EXCLUDED.identities,
    metadata = EXCLUDED.metadata,
    status = EXCLUDED.status,
    updated_at = NOW();

INSERT INTO token_class_configs (id, token_class, token_class_id, program_id,
                                 pre_hooks, post_hooks, operation_overrides,
                                 config, status)
SELECT gen_random_uuid(), 'NFH-XFER-MV', tc.id, 'nfh-voucher',
       '[]'::jsonb, '[]'::jsonb, '{}'::jsonb,
       '{"stateCommitmentAlgorithm":"sha256","includeDataInCommitment":true,"voucherTransfer":{"enabled":true}}'::jsonb,
       'active'
FROM token_classes tc WHERE tc.token_class = 'NFH-XFER-MV'
ON CONFLICT (token_class) DO UPDATE SET
    token_class_id = EXCLUDED.token_class_id,
    program_id = EXCLUDED.program_id,
    pre_hooks = EXCLUDED.pre_hooks,
    post_hooks = EXCLUDED.post_hooks,
    operation_overrides = EXCLUDED.operation_overrides,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Federation refactor: backfill template→token-class mapping. The template
-- columns only exist once the template migration has been applied; guard the
-- backfill so bootstrap still succeeds against pre-template schemas (otherwise
-- ON_ERROR_STOP aborts the whole bootstrap with exit 3).
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.columns
             WHERE table_name = 'token_class_configs'
               AND column_name = 'default_template_name') THEN
    UPDATE token_class_configs
    SET default_template_name = 'proxy_record', default_template_version = '2.0',
        supported_templates = '[{"name":"proxy_record","version":"2.0"}]'::jsonb
    WHERE default_template_name IS NULL
      AND (program_id ILIKE '%stable%' OR program_id ILIKE '%proxy%');
    UPDATE token_class_configs
    SET default_template_name = 'domain_lifecycle', default_template_version = '2.0',
        supported_templates = '[{"name":"domain_lifecycle","version":"2.0"}]'::jsonb
    WHERE default_template_name IS NULL AND program_id ILIKE '%loan%';
    UPDATE token_class_configs
    SET default_template_name = 'two_party_prepare_commit', default_template_version = '2.0',
        supported_templates = '[{"name":"two_party_prepare_commit","version":"2.0"}]'::jsonb
    WHERE default_template_name IS NULL;
  ELSE
    RAISE NOTICE '[bootstrap] template columns absent — skipping template backfill (pre-template schema)';
  END IF;
END $$;

SELECT 'programs' AS what, count(*) FROM token_programs
UNION ALL SELECT 'classes', count(*) FROM token_classes
UNION ALL SELECT 'class_configs', count(*) FROM token_class_configs
UNION ALL SELECT 'accounts (expect 0)', count(*) FROM accounts;
SQL

echo "[bootstrap] $INSTANCE_NAMESPACE done"

-- =============================================================================
-- 01: TOKEN PROGRAMS (Registry of available token programs)
-- =============================================================================
-- Run this script first to register token program implementations.
-- These are the core programs that execute token operations.
--
-- Usage: psql $DATABASE_URL -f scripts/seed/01-token-programs.sql
-- =============================================================================

-- Migrate pre-rename rows in place (reference-ft → fungible, reference-nft →
-- non-fungible, nfh-voucher → purpose-bound-voucher) so the inserts below
-- don't collide on the UUID primary keys and operator token_class_configs keep
-- resolving to a registered program (tr-registry-1 / schema-seed-1).
UPDATE token_programs SET program_id = 'fungible', updated_at = NOW()
    WHERE program_id = 'reference-ft';
UPDATE token_programs SET program_id = 'non-fungible', updated_at = NOW()
    WHERE program_id = 'reference-nft';
UPDATE token_programs SET program_id = 'purpose-bound-voucher', updated_at = NOW()
    WHERE program_id = 'nfh-voucher';
UPDATE token_class_configs SET program_id = 'fungible', updated_at = NOW()
    WHERE program_id = 'reference-ft';
UPDATE token_class_configs SET program_id = 'non-fungible', updated_at = NOW()
    WHERE program_id = 'reference-nft';
UPDATE token_class_configs SET program_id = 'purpose-bound-voucher', updated_at = NOW()
    WHERE program_id = 'nfh-voucher';

-- Fungible Token Program
INSERT INTO token_programs (
    id, program_id, name, description, version,
    supported_standards, supported_operations, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000001'::UUID,
    'fungible',
    'Fungible Token Program',
    'Fungible token program. Supports per-owner balance model with double-entry bookkeeping.',
    '1.0.0',
    '["UNITS-FT", "ERC-3643", "ERC-20"]'::JSONB,
    '["mint", "burn", "transfer", "freeze", "unfreeze", "lock", "unlock", "update"]'::JSONB,
    '{"enableStateHistory": true, "enableAuditLog": true}'::JSONB,
    'active'
) ON CONFLICT (program_id) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    version = EXCLUDED.version,
    supported_standards = EXCLUDED.supported_standards,
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Non-Fungible Token Program
INSERT INTO token_programs (
    id, program_id, name, description, version,
    supported_standards, supported_operations, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000002'::UUID,
    'non-fungible',
    'Non-Fungible Token Program',
    'Non-fungible token program. Supports single_token balance model with unique-ownership primitive transfers.',
    '1.0.0',
    '["UNITS-NFT", "ERC-721"]'::JSONB,
    '["mint", "burn", "transfer", "lock", "unlock", "create_incoming", "reject_incoming", "commit_debit", "commit_credit"]'::JSONB,
    '{"enableStateHistory": true, "primitiveAssetModel": "unique_ownership"}'::JSONB,
    'active'
) ON CONFLICT (program_id) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    version = EXCLUDED.version,
    supported_standards = EXCLUDED.supported_standards,
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Credential Token Program (Soulbound)
INSERT INTO token_programs (
    id, program_id, name, description, version,
    supported_standards, supported_operations, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000003'::UUID,
    'credential',
    'Credential Token Program',
    'Token program for W3C Verifiable Credentials. Soulbound tokens that cannot be transferred or burned.',
    '1.0.0',
    '["UNITS-CREDENTIAL", "UNITS-SBT", "W3C-VC-2.0", "ERC-6239"]'::JSONB,
    '["issue", "revoke", "suspend", "resume", "update_status"]'::JSONB,
    '{"enableStateHistory": true, "enableAuditLog": true, "soulbound": true}'::JSONB,
    'active'
) ON CONFLICT (program_id) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    version = EXCLUDED.version,
    supported_standards = EXCLUDED.supported_standards,
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Stables Token Program (PROXY-FT - chain-backed stablecoin and native asset operations)
INSERT INTO token_programs (
    id, program_id, name, description, version,
    supported_standards, supported_operations, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000004'::UUID,
    'stables',
    'Stables Token Program (PROXY-FT)',
    'Proxy fungible token program for chain-backed stablecoins and native assets. Mirrors on-chain balances and communicates with AdapterOrchestrator for on-chain transactions.',
    '1.0.0',
    '["PROXY-FT"]'::JSONB,
    '["import", "transfer", "sign", "reconcile"]'::JSONB,
    '{"enableStateHistory": true, "enableAuditLog": true, "proxyMode": true}'::JSONB,
    'active'
) ON CONFLICT (program_id) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    version = EXCLUDED.version,
    supported_standards = EXCLUDED.supported_standards,
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- NFH Voucher Token Program (purpose-bound semi-fungible vouchers)
INSERT INTO token_programs (
    id, program_id, name, description, version,
    supported_standards, supported_operations, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000005'::UUID,
    'purpose-bound-voucher',
    'Purpose-Bound Voucher Token Program',
    'Purpose-bound semi-fungible vouchers backed by stablecoin escrow. Supports category-constrained redemption and policy-bound primitive split transfers.',
    '1.0.0',
    '["UNITS-SFT"]'::JSONB,
    '["mint", "issue", "redeem", "revoke", "lock", "unlock", "create_incoming", "reject_incoming", "commit_debit", "commit_credit", "credit"]'::JSONB,
    '{"enableStateHistory": true, "enableAuditLog": true, "includeDataInCommitment": true, "primitiveAssetModel": "semi_fungible_policy_bound"}'::JSONB,
    'active'
) ON CONFLICT (program_id) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    version = EXCLUDED.version,
    supported_standards = EXCLUDED.supported_standards,
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Loan NFT Token Program (22-operation loan lifecycle)
INSERT INTO token_programs (
    id, program_id, name, description, version,
    supported_standards, supported_operations, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000006'::UUID,
    'loan-nft-program',
    'Loan NFT Token Program',
    'Non-fungible token program for the full loan lifecycle. Each loan is a unique token carrying its complete state from origination through closure.',
    '1.0.0',
    '["UNITS-NFT", "UNITS-Loan"]'::JSONB,
    '["loan_originated", "loan_disbursed", "emi_due", "payment_received", "dpd_change", "loan_rescheduled", "emi_modified", "interest_rate_reset", "tenure_modified", "cersai_registered", "cersai_modified", "charge_levied", "charge_waived", "charge_collected", "foir_updated", "ltv_updated", "penal_rate_revised", "penal_charge_levied", "penal_charge_waived", "penal_charge_collected", "loan_written_off", "loan_closed"]'::JSONB,
    '{"enableStateHistory": true, "enableAuditLog": true, "includeDataInCommitment": true}'::JSONB,
    'active'
) ON CONFLICT (program_id) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    version = EXCLUDED.version,
    supported_standards = EXCLUDED.supported_standards,
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Loan Pool NFT Token Program (8-operation pool securitisation lifecycle)
INSERT INTO token_programs (
    id, program_id, name, description, version,
    supported_standards, supported_operations, config, status
) VALUES (
    '01938000-0000-7000-8000-000000000007'::UUID,
    'loan-pool-nft-program',
    'Loan Pool NFT Token Program',
    'Non-fungible token program for the full loan securitisation pool lifecycle. Manages pool formation, DPD tracking, principal collections, investor payouts, IRR, FLDG drawdowns, rating updates, and closure. Loan tokens are pre-loaded via additionalStateRequirements for atomic processing.',
    '1.0.0',
    '["UNITS-NFT", "UNITS-LoanPool"]'::JSONB,
    '["mint", "dpd_bucket_updated", "principal_update", "payout", "irr_update", "fldg_update", "pool_rating_updated", "pool_closed"]'::JSONB,
    '{"enableStateHistory": true, "enableAuditLog": true, "includeDataInCommitment": true, "includeRelationshipsInCommitment": true}'::JSONB,
    'active'
) ON CONFLICT (program_id) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    version = EXCLUDED.version,
    supported_standards = EXCLUDED.supported_standards,
    supported_operations = EXCLUDED.supported_operations,
    config = EXCLUDED.config,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Verification
SELECT '=== Token Programs ===' AS section;
SELECT program_id, name, version, status FROM token_programs ORDER BY program_id;

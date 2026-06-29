-- =============================================================================
-- SEED: SUPER ADMIN BOOTSTRAP
-- =============================================================================
-- Creates the genesis super-admin api_client owned by the "engineering"
-- Finternet address. This is the ONLY client that ever holds active '*'
-- without going through the scope-approval workflow. Every subsequent grant
-- of '*' must be approved by this client (or another super admin it has
-- subsequently approved).
--
-- Ownership is via the identities JSONB column (api_clients.account_id was
-- dropped — see api_clients.sql:42-46). The hashed identity ID below matches
-- the value that `accounts.address_hash` will hold once an account is
-- registered with address = "engineering". The hash is computed from the
-- ADDRESS HANDLE only, per services/account.go:68-69:
--   address := strings.ToLower(strings.TrimSpace(req.Address))
--   addressHash := utils.HashValue(address)
-- (utils.HashValue itself lowercases + trims + SHA-256s; emails get a
-- SEPARATE email_hash column and are NOT involved in super-admin mapping.)
--
-- This seed runs as part of `make db-seed` (auto-picked by the
-- scripts/seed/*.sql glob in the Makefile).
-- =============================================================================

INSERT INTO api_clients (
    id, name, description, status,
    scopes, allowed_operations, identities,
    created_at, updated_at
) VALUES (
    '00000000-0000-0000-0000-00000000ad11',  -- deterministic, distinct from 07-api-clients.sql
    'Super Admin Bootstrap',
    'Genesis super-admin client owned by the "engineering" Finternet address. Holds active *.',
    'active',
    '[{"scope":"*","status":"active","approved_by":"system_bootstrap","approved_at":"2026-01-01T00:00:00Z"}]'::jsonb,
    '{}'::jsonb,
    -- Owner identity. SHA-256(lowercased(trimmed("engineering"))) — the address
    -- handle, NOT the email. Verified: printf '%s' "engineering" | shasum -a 256
    -- => 8c85b6639e62e10b8330a8b883004b43c119053d7d62b512a98c77eb069627a7.
    -- Register an account with address = "engineering" (any email) and this
    -- account becomes the super admin.
    '[{"id":"8c85b6639e62e10b8330a8b883004b43c119053d7d62b512a98c77eb069627a7","type":"owner","name":"Engineering Bootstrap"}]'::jsonb,
    NOW(), NOW()
) ON CONFLICT (id) DO NOTHING;

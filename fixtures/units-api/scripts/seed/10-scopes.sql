-- =============================================================================
-- SEED: Scopes (entity x scope matrix)
-- =============================================================================
-- The `id` column is a Postgres GENERATED ALWAYS column (entity || ':' || scope)
-- and MUST NOT appear in the INSERT column list — Postgres computes it.
--
-- access_level note:
--   'public'    — granted to non-internal callers via normal scope rules
--   'protected' — flagged as internal-only; intended for callers operating
--                 inside the platform (e.g., workflow callbacks, system jobs).
--
-- We mark `internal:manage` as protected. Rationale: `internal:*` is the
-- bucket reserved for system / platform operations, and `manage` is the
-- highest-privilege action verb on that bucket — it is the safest existing
-- scope to flag as internal-only without inventing a new entity. Reviewers:
-- adjust the list below if a different scope better fits your release plan.
INSERT INTO scopes (scope, entity, access_level) VALUES
    -- Accounts
    ('view', 'accounts', 'public'),
    ('create', 'accounts', 'public'),
    ('manage', 'accounts', 'public'),
    -- Tokens
    ('view', 'tokens', 'public'),
    ('create', 'tokens', 'public'),
    ('transact', 'tokens', 'public'),
    ('manage', 'tokens', 'public'),
    -- Token Classes
    ('view', 'tokenClasses', 'public'),
    ('create', 'tokenClasses', 'public'),
    ('manage', 'tokenClasses', 'public'),
    -- Token Class Configs
    ('view', 'tokenClassConfigs', 'public'),
    ('create', 'tokenClassConfigs', 'public'),
    ('manage', 'tokenClassConfigs', 'public'),
    -- Delegations
    ('view', 'delegations', 'public'),
    -- Registry - Chains
    ('view', 'registry-chains', 'public'),
    ('create', 'registry-chains', 'public'),
    ('manage', 'registry-chains', 'public'),
    -- Registry - Wallets
    ('view', 'registry-wallets', 'public'),
    ('create', 'registry-wallets', 'public'),
    ('manage', 'registry-wallets', 'public'),
    -- Registry - Adapters
    ('view', 'registry-adapters', 'public'),
    ('create', 'registry-adapters', 'public'),
    ('manage', 'registry-adapters', 'public'),
    -- Registry - Programs
    ('view', 'registry-programs', 'public'),
    ('create', 'registry-programs', 'public'),
    ('manage', 'registry-programs', 'public'),
    -- Clients
    ('view', 'clients', 'public'),
    ('create', 'clients', 'public'),
    ('manage', 'clients', 'public'),
    -- Keys
    ('view', 'keys', 'public'),
    ('create', 'keys', 'public'),
    ('manage', 'keys', 'public'),
    -- Workflows
    ('view', 'workflows', 'public'),
    ('create', 'workflows', 'public'),
    ('manage', 'workflows', 'public'),
    -- Internal (manage flagged as protected — internal-only operations)
    ('view', 'internal', 'public'),
    ('create', 'internal', 'public'),
    ('manage', 'internal', 'protected'),
    -- Scopes catalogue (read-only directory of scopes + scope_apis)
    ('view', 'scopes', 'public')
    -- NOTE: the wildcard `*` scope is intentionally NOT seeded here. It is
    -- handled entirely in code (authz/engine.go: ValidateScopes short-circuits
    -- it; IsScopeProtected returns true for it) so the UI scope catalogue
    -- (powered by /v1/scopes/search reading this table) never surfaces it.
    -- The genesis super admin still gets `*` written directly into
    -- api_clients.scopes JSONB by scripts/seed/12-super-admin-bootstrap.sql,
    -- bypassing the registration API entirely. Subsequent grants of `*` (from
    -- one super-admin to a new client) still flow through the scope-approval
    -- workflow via curl/Postman — UI is deliberately not a path for `*`.
ON CONFLICT (scope, entity) DO NOTHING;

-- =============================================================================
-- SEED: Scope APIs (api_id -> scope_key mappings)
-- =============================================================================
INSERT INTO scope_apis (scope_key, api_id) VALUES
    -- Token operations
    ('tokens:view', 'api.token.get'),
    ('tokens:view', 'api.token.search'),
    ('tokens:create', 'api.token.mint'),
    ('tokens:transact', 'api.token.transact'),
    ('tokens:create', 'api.token.add'),
    ('tokens:view', 'api.token.transactions'),

    -- Account operations
    ('accounts:create', 'api.account.create'),
    ('accounts:manage', 'api.account.login'),
    ('accounts:view', 'api.account.get'),
    ('accounts:manage', 'api.account.update'),
    ('accounts:view', 'api.account.logout'),
    ('accounts:manage', 'api.account.otp.generate'),
    ('accounts:manage', 'api.account.otp.verify'),

    -- Public key registry
    ('keys:create', 'api.account.keys.register'),
    ('keys:manage', 'api.account.keys.remove'),
    ('keys:view', 'api.account.keys.get'),
    ('keys:view', 'api.account.keys.search'),

    -- Address
    ('accounts:view', 'api.address.checkAvailability'),
    ('accounts:view', 'api.address.resolve'),

    -- Token class
    ('tokenClasses:create', 'api.tokenclass.register'),
    ('tokenClasses:manage', 'api.tokenclass.update'),
    ('tokenClasses:view', 'api.tokenclass.get'),
    ('tokenClasses:view', 'api.tokenclass.search'),

    -- Token class config
    ('tokenClassConfigs:create', 'api.tokenclassconfig.register'),
    ('tokenClassConfigs:manage', 'api.tokenclassconfig.update'),
    ('tokenClassConfigs:view', 'api.tokenclassconfig.get'),
    ('tokenClassConfigs:view', 'api.tokenclassconfig.search'),

    -- Delegations
    ('delegations:view', 'api.delegations.list'),
    ('delegations:view', 'api.delegations.check'),

    -- Transactions
    ('tokens:view', 'api.transaction.status'),
    ('tokens:view', 'api.transaction.get'),
    ('tokens:view', 'api.transaction.search'),
    ('tokens:view', 'api.transaction.proof'),
    ('tokens:view', 'api.transaction.proof.leaf'),
    ('tokens:view', 'api.transaction.proof.verify'),

    -- Workflows
    ('workflows:create', 'api.workflow.execute'),
    ('workflows:view', 'api.workflow.status'),
    ('workflows:manage', 'api.workflow.cancel'),

    -- Registry - Chains
    ('registry-chains:create', 'api.registry.chains.register'),
    ('registry-chains:manage', 'api.registry.chains.update'),
    ('registry-chains:view', 'api.registry.chains.get'),
    ('registry-chains:view', 'api.registry.chains.search'),

    -- Registry - Wallets
    ('registry-wallets:create', 'api.registry.wallets.register'),
    ('registry-wallets:manage', 'api.registry.wallets.update'),
    ('registry-wallets:view', 'api.registry.wallets.get'),
    ('registry-wallets:view', 'api.registry.wallets.search'),

    -- Registry - Token Classes
    ('tokenClasses:create', 'api.registry.tokenclasses.register'),
    ('tokenClasses:manage', 'api.registry.tokenclasses.update'),
    ('tokenClasses:view', 'api.registry.tokenclasses.get'),
    ('tokenClasses:view', 'api.registry.tokenclasses.search'),

    -- Adapter registry
    ('registry-adapters:create', 'api.adapter.register'),
    ('registry-adapters:manage', 'api.adapter.update'),
    ('registry-adapters:view', 'api.adapter.get'),
    ('registry-adapters:view', 'api.adapter.search'),

    -- Token programs
    ('registry-programs:create', 'api.tokenprogram.register'),
    ('registry-programs:manage', 'api.tokenprogram.update'),
    ('registry-programs:view', 'api.tokenprogram.get'),
    ('registry-programs:view', 'api.tokenprogram.search'),

    -- Clients
    ('clients:create', 'api.clients.register'),
    ('clients:view', 'api.clients.get'),
    ('clients:view', 'api.clients.list'),
    ('clients:manage', 'api.clients.update'),
    ('clients:manage', 'api.clients.deactivate'),

    -- Client keys
    ('keys:create', 'api.clients.keys.create'),
    ('keys:view', 'api.clients.keys.list'),
    ('keys:manage', 'api.clients.keys.revoke'),

    -- Internal
    ('internal:create', 'api.internal.workflow.register'),

    -- Scope approvals (super-admin list endpoint)
    ('clients:manage', 'api.scope-approvals.list'),

    -- Scopes catalogue search (powers UI scope-pickers, no write surface)
    ('scopes:view', 'api.scopes.search'),
    ('scopes:view', 'api.scopes.apis.search'),

    -- DID
    ('accounts:view', 'api.did.get')
ON CONFLICT (scope_key, api_id) DO NOTHING;

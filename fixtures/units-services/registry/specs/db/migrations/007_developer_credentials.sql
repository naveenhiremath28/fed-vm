-- ============================================================================
-- Migration 007: developer credential identity (federated dev tokens)
-- ============================================================================
-- Moves the developer-token stack from per-instance units-api ownership into
-- the registry as globally-identified, registrar-signed credentials. Instances
-- enforce locally against short-TTL signed bundles resolved over ULIP.
--
-- Source of truth for the prior per-instance shapes:
--   units-api/specs/db/{api_clients.sql,api_keys.sql,scopes.sql,delegations.sql}
--
-- Differences from the units-api shapes (by design — see plan §4.1):
--   * developer_clients gains is_super_admin, owner_dids, issuing_instance;
--     identities is the canonical owner SET (GIN-indexed).
--   * developer_keys drops last_used_at (instance-local telemetry) and the
--     per-key identities (owner is resolved from the client). key_hash is the
--     ONLY credential material ever stored — plaintext never reaches here.
--   * scope_apis is versioned by catalog_version (build artifact; instances
--     fetch the snapshot matching their build to avoid fail-closed skew).
--
-- Greenfield: the federation registry is pre-GA and recreated from this DDL,
-- so these are clean CREATE TABLEs (no in-place upgrade blocks).
-- ============================================================================

BEGIN;

-- ─────────────────────────────────────────────────────────────────────────
-- developer_clients — global credential identity (registrar-signed on read).
-- Ownership tracked via identities JSONB (type="owner"); owner_dids mirrors
-- the owner DIDs for audit/routing. rate_limit_tier_id carries the global
-- tier; counters stay instance-local (no rate_limit_tiers table here, no FK).
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE developer_clients (
    id                  UUID          PRIMARY KEY,
    name                VARCHAR(255)  NOT NULL,
    description         TEXT,
    scopes              JSONB         NOT NULL DEFAULT '[]'::jsonb,
    allowed_operations  JSONB         NOT NULL DEFAULT '{}'::jsonb,
    is_super_admin      BOOLEAN       NOT NULL DEFAULT false,
    rate_limit_tier_id  UUID,
    identities          JSONB         NOT NULL DEFAULT '[]'::jsonb,
    owner_dids          JSONB         NOT NULL DEFAULT '[]'::jsonb,
    issuing_instance    VARCHAR(255),
    status              VARCHAR(20)   NOT NULL DEFAULT 'active',
    created_at          TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ   NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_developer_clients_identities ON developer_clients USING GIN(identities);
CREATE INDEX idx_developer_clients_scopes     ON developer_clients USING GIN(scopes);
-- Audit listing of god-tier credentials.
CREATE INDEX idx_developer_clients_superadmin ON developer_clients(id) WHERE is_super_admin;

COMMENT ON TABLE  developer_clients IS 'Global developer-credential identity. Owner resolved from identities JSONB (type=owner); registrar-signed on resolve.';
COMMENT ON COLUMN developer_clients.scopes           IS 'Array of ScopeEntry objects [{scope,status,workflow_id,...}]; superadmin holds a single literal ["*"] (never expanded).';
COMMENT ON COLUMN developer_clients.is_super_admin   IS 'Source of truth for all-scope access (incl. future scopes). Bypasses the scope-check layer only; resource authz still applies.';
COMMENT ON COLUMN developer_clients.identities       IS 'Canonical owner SET: [{"id":"<hashed_address>","type":"owner","name":"..."}].';
COMMENT ON COLUMN developer_clients.owner_dids       IS 'Owner DIDs (audit/routing only — never an authorization key).';
COMMENT ON COLUMN developer_clients.issuing_instance IS 'Instance that created the credential. Audit only — never gates a request (home-agnostic).';

-- ─────────────────────────────────────────────────────────────────────────
-- developer_keys — SHA-256 hashes only. Hot path is FindByHash → JOIN client.
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE developer_keys (
    id           UUID          PRIMARY KEY,
    client_id    UUID          NOT NULL REFERENCES developer_clients(id) ON DELETE RESTRICT,
    key_hash     VARCHAR(64)   NOT NULL UNIQUE,
    name         VARCHAR(255)  NOT NULL,
    status       VARCHAR(20)   NOT NULL DEFAULT 'active',
    expires_at   TIMESTAMPTZ   NOT NULL,
    revoked_at   TIMESTAMPTZ,
    created_at   TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ   NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_developer_keys_client_id ON developer_keys(client_id);

COMMENT ON TABLE  developer_keys IS 'Developer API keys, stored as 64-hex SHA-256 hashes only. Plaintext is returned once at creation and never persisted/transited to the registry.';
COMMENT ON COLUMN developer_keys.key_hash IS 'SHA-256(fnt_<...>) hex; the only credential material. Unique index = hot-path resolve.';

-- ─────────────────────────────────────────────────────────────────────────
-- scopes — canonical scope catalogue (global). id is GENERATED entity:scope.
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE scopes (
    id           VARCHAR(80) GENERATED ALWAYS AS (entity || ':' || scope) STORED PRIMARY KEY,
    entity       VARCHAR(50) NOT NULL,
    scope        VARCHAR(20) NOT NULL,
    access_level VARCHAR(20) NOT NULL DEFAULT 'public' CHECK (access_level IN ('public', 'protected')),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    -- ON CONFLICT (scope, entity) targeting in the seed scripts needs a real
    -- constraint on those columns (logically redundant with the generated PK).
    UNIQUE(scope, entity)
);

COMMENT ON TABLE scopes IS 'Global scope catalogue (entity:scope). access_level protected = approval-gated / non-self-grantable.';

-- ─────────────────────────────────────────────────────────────────────────
-- scope_apis — endpoint(api_id) → required scope_key, VERSIONED by build.
-- An instance requests the snapshot matching its own catalog_version so an
-- instance ahead of the registry catalogue is never fail-closed-denied on a
-- newly added endpoint. The catalogue is a build artifact; per-instance deploy
-- skew is steady-state, not an error.
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE scope_apis (
    id              UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    scope_key       VARCHAR(80)   NOT NULL,
    api_id          VARCHAR(100)  NOT NULL,
    catalog_version VARCHAR(64)   NOT NULL,
    created_at      TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    UNIQUE(scope_key, api_id, catalog_version),
    -- Same entity:scope format guard as units-api; catches typos at insert.
    CONSTRAINT chk_scope_apis_scope_key_format
        CHECK (scope_key ~ '^[a-zA-Z0-9_-]+:[a-zA-Z]+$')
);

-- Snapshot fetch (all rows for a version) + per-endpoint lookup within a version.
CREATE INDEX idx_scope_apis_version_api ON scope_apis(catalog_version, api_id);

COMMENT ON TABLE  scope_apis IS 'Global endpoint→scope map, versioned by build (catalog_version). Instances fetch + cache the snapshot matching their build.';
COMMENT ON COLUMN scope_apis.catalog_version IS 'Build/catalogue version this mapping belongs to; instances request their own version.';

-- ─────────────────────────────────────────────────────────────────────────
-- delegations — identity→identity grants on resource labels (global).
-- Verbatim shape from units-api/specs/db/delegations.sql. Enforcement happens
-- on the instance hosting the labelled resource, which fetches the grantee's
-- global set from here and re-stamps its local resource identities.
-- ─────────────────────────────────────────────────────────────────────────
CREATE TABLE delegations (
    id                  UUID          PRIMARY KEY,
    grantor_address     VARCHAR(255)  NOT NULL,
    grantee_address     VARCHAR(255)  NOT NULL,
    label               VARCHAR(255)  NOT NULL,
    permission          VARCHAR(20)   NOT NULL,
    rule_type           VARCHAR(10)   NOT NULL DEFAULT 'allow',
    status              VARCHAR(20)   NOT NULL DEFAULT 'active',
    expires_at          TIMESTAMPTZ,
    requested_by        VARCHAR(255),
    approved_at         TIMESTAMPTZ,
    revoked_at          TIMESTAMPTZ,
    workflow_id         UUID,
    allowed_operations  JSONB         NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ   NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_permission        CHECK (permission IN ('view', 'transact', 'manage')),
    CONSTRAINT chk_rule_type         CHECK (rule_type IN ('allow', 'deny')),
    CONSTRAINT chk_status            CHECK (status IN ('active', 'pending', 'rejected', 'revoked', 'expired', 'cancelled')),
    CONSTRAINT chk_no_self_delegation CHECK (grantor_address != grantee_address)
);

-- Prevent duplicate active/pending grants for the same tuple (rule_type included
-- so a pending-allow and pending-deny can coexist).
CREATE UNIQUE INDEX idx_delegations_unique_active
    ON delegations (grantor_address, grantee_address, label, permission, rule_type)
    WHERE status IN ('active', 'pending');

-- Hot-path: active delegations for a grantee (the delegation/fetch query).
CREATE INDEX idx_delegations_grantee       ON delegations(grantee_address, status);
CREATE INDEX idx_delegations_grantor       ON delegations(grantor_address, status);
CREATE INDEX idx_delegations_label         ON delegations(label, status);
CREATE INDEX idx_delegations_grantee_label ON delegations(grantee_address, label, permission, status);
CREATE INDEX idx_delegations_workflow      ON delegations(workflow_id);

COMMENT ON TABLE delegations IS 'Global identity→identity access delegations on resource labels. Enforced on the resource-hosting instance.';

-- ─────────────────────────────────────────────────────────────────────────
-- Triggers: keep updated_at fresh on the mutable tables. set_updated_at()
-- already exists (migration 001). scopes/scope_apis are catalogue-only
-- (created_at only), matching the units-api shapes — no trigger needed.
-- ─────────────────────────────────────────────────────────────────────────
CREATE TRIGGER trg_developer_clients_updated_at
  BEFORE UPDATE ON developer_clients
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_developer_keys_updated_at
  BEFORE UPDATE ON developer_keys
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_delegations_updated_at
  BEFORE UPDATE ON delegations
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

COMMIT;

-- ============================================================================
-- units-services/registry  -- 004_instance_issuer_url
-- BFF federation routing (re-engineered iss-based self-routing).
--
-- Adds the OIDC issuer URL (e.g. Keycloak realm URL) to each instance's
-- catalog row so the finternet-app BFF can map a JWT's standard `iss`
-- claim to the home instance's api_url in one cached lookup — no per-
-- account registry call, no cookie chicken-and-egg.
--
-- Backfill: NONE. The DEFAULT '' covers any row that pre-exists this
-- migration; the next CapabilityPublisher boot publish from each
-- units-api will populate it with the real issuer URL (the publisher
-- now sets `endpoints.issuer_url` from AUTH_CONFIG: {url}/realms/{realm}).
--
-- Canonical signing is unaffected: `endpoints` is cloned as-is into the
-- JCS canonical body by services/capability.go::docToCanonicalMap. Old
-- bodies without `issuer_url` still verify; new bodies include it on
-- both producer and verifier sides.
-- ============================================================================

BEGIN;

ALTER TABLE registered_instances
    ADD COLUMN IF NOT EXISTS issuer_url VARCHAR(512) NOT NULL DEFAULT '';

COMMENT ON COLUMN registered_instances.issuer_url IS
    'OIDC issuer URL (e.g. Keycloak realm URL = "{auth.url}/realms/{auth.realm}"). Used by the finternet-app BFF to route incoming JWTs to their home instance via the JWT-standard `iss` claim. Empty = legacy row pre-dating iss-routing; refreshed on the next capability re-publish.';

COMMIT;

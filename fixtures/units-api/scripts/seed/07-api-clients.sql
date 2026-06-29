-- =============================================================================
-- SEED: API CLIENTS & KEYS  (disabled for federation bootstrap)
-- =============================================================================
-- The api_clients/api_keys test seed was written against the pre-"Release B"
-- schema, where api_clients still had an `account_id` column. The federation
-- DDL (specs/db/api_clients.sql) DROPS that column — ownership is now resolved
-- from the `identities` JSONB — so the old INSERT (... account_id ...) fails
-- with: ERROR: column "account_id" of relation "api_clients" does not exist.
--
-- This seed is "manual testing only" and is not required by the federation
-- smoke/test flows, so it is intentionally left as a no-op here rather than
-- rewritten against the identities-based schema.
-- =============================================================================

SELECT 'api_clients seed: skipped (incompatible with Release B identities schema).' AS notice;

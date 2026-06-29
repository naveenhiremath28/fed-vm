-- =============================================================================
-- API CLIENTS SCOPES MIGRATION
-- =============================================================================
-- Forward-only migration. Reshapes api_clients.scopes from a JSONB array of
-- plain scope strings to a JSONB array of objects { scope, status, ... }.
--
-- Sentinel check: only rewrite rows whose first element is a string (i.e. the
-- legacy shape). Already-migrated rows (first element is an object) are
-- skipped. Empty arrays remain empty.
--
-- Reverse migration is intentionally NOT supported. See plan §8 step 6.
-- =============================================================================

SET lock_timeout = '2s';

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM api_clients
        WHERE jsonb_typeof(scopes) = 'array'
          AND jsonb_array_length(scopes) > 0
          AND jsonb_typeof(scopes->0) = 'string'
        LIMIT 1
    ) THEN
        UPDATE api_clients
        SET scopes = COALESCE(
            (
                SELECT jsonb_agg(jsonb_build_object('scope', s, 'status', 'active'))
                FROM jsonb_array_elements_text(scopes) AS s
            ),
            '[]'::jsonb
        )
        WHERE jsonb_typeof(scopes) = 'array'
          AND jsonb_array_length(scopes) > 0
          AND jsonb_typeof(scopes->0) = 'string';
    END IF;
END $$;

-- Re-assert the default. Same value as the existing default, kept for clarity.
ALTER TABLE api_clients ALTER COLUMN scopes SET DEFAULT '[]'::jsonb;

-- Partial GIN expression index for the pending-list query
-- (POST /v1/scope-approvals uses scopes @> '[{"status":"pending"}]' containment).
CREATE INDEX IF NOT EXISTS idx_api_clients_scopes_status
    ON api_clients USING GIN ((scopes) jsonb_path_ops);

RESET lock_timeout;

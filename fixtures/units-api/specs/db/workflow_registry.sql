-- ===========================================
-- Workflow Registry Table
-- ===========================================
-- Stores workflow definitions for the generic workflow API framework.
-- Restate services self-register their workflow definitions on startup.

CREATE TABLE IF NOT EXISTS workflow_registry (
    id              UUID            PRIMARY KEY DEFAULT gen_random_uuid(),
    workflow_name   VARCHAR(100)    NOT NULL,
    version         VARCHAR(20)     NOT NULL,
    description     TEXT,
    config          JSONB           NOT NULL DEFAULT '{}',
    steps           JSONB           NOT NULL,
    json_schema     JSONB           NOT NULL,
    restate_service VARCHAR(200)    NOT NULL,
    status          VARCHAR(20)     NOT NULL DEFAULT 'active',
    identities      JSONB           NOT NULL DEFAULT '[]'::jsonb,
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT workflow_registry_name_version_unique UNIQUE(workflow_name, version),
    CONSTRAINT workflow_registry_status_check CHECK (status IN ('active', 'deprecated', 'disabled'))
);

CREATE INDEX IF NOT EXISTS idx_workflow_registry_name ON workflow_registry(workflow_name);
CREATE INDEX IF NOT EXISTS idx_workflow_registry_name_status ON workflow_registry(workflow_name, status);
CREATE INDEX IF NOT EXISTS idx_workflow_registry_identities ON workflow_registry USING GIN(identities);

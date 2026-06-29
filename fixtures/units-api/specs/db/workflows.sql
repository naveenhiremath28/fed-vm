-- ===========================================
-- Workflows Table (Simplified)
-- ===========================================
-- Tracks workflow execution metadata for durable, fault-tolerant operations
-- orchestrated via Restate. Persistence is managed by the Restate service,
-- not the Go API.

CREATE TABLE IF NOT EXISTS workflows (
    workflow_id     VARCHAR(255)    PRIMARY KEY,
    workflow_name   VARCHAR(100)    NOT NULL,
    address         VARCHAR(255)    NOT NULL,
    status          VARCHAR(50)     NOT NULL DEFAULT 'pending',
    payload         JSONB           NOT NULL,
    identities      JSONB           NOT NULL DEFAULT '[]'::jsonb,
    created_at      TIMESTAMPTZ     DEFAULT NOW(),
    updated_at      TIMESTAMPTZ     DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_workflows_address ON workflows(address);
CREATE INDEX IF NOT EXISTS idx_workflows_status ON workflows(status);
CREATE INDEX IF NOT EXISTS idx_workflows_name_status ON workflows(workflow_name, status);
CREATE INDEX IF NOT EXISTS idx_workflows_identities ON workflows USING GIN(identities);

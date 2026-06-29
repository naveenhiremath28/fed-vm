-- NOTE (arch-review F7): operation_templates, primitive_plans, and
-- primitive_plan_archive were REMOVED — they were write-only (no service-layer
-- reader). The full executable plan rides in the Restate StartWorkflow payload
-- plus transactions.metadata.operation_plan; only primitive_plan_intents (below)
-- is read, at the inbound ULIP trust boundary.

CREATE TABLE IF NOT EXISTS primitive_plan_intents (
    caller_instance TEXT NOT NULL,
    txn_id TEXT NOT NULL,
    template_name TEXT NOT NULL,
    template_version TEXT NOT NULL,
    operation_name TEXT NOT NULL,
    plan_hash TEXT NOT NULL,
    asset_selector_hash TEXT NOT NULL,
    steps JSONB NOT NULL,
    participants JSONB NOT NULL,
    status TEXT NOT NULL DEFAULT 'active',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (caller_instance, txn_id)
);
CREATE INDEX IF NOT EXISTS idx_primitive_plan_intents_status
    ON primitive_plan_intents(status);

CREATE TABLE IF NOT EXISTS primitive_ops (
    txn_id TEXT NOT NULL,
    op_seq INTEGER NOT NULL,
    method TEXT NOT NULL,
    callee_instance TEXT,
    status TEXT NOT NULL DEFAULT 'recorded',
    details JSONB,
    result JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (txn_id, op_seq)
);
CREATE INDEX IF NOT EXISTS idx_primitive_ops_method ON primitive_ops(method);
CREATE INDEX IF NOT EXISTS idx_primitive_ops_status ON primitive_ops(status);

CREATE TABLE IF NOT EXISTS primitive_idempotency_log (
    caller_instance TEXT NOT NULL,
    txn_id TEXT NOT NULL,
    op_seq INTEGER NOT NULL,
    method TEXT NOT NULL,
    request_hash TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'accepted',
    response JSONB,
    last_error TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (caller_instance, txn_id, op_seq)
);
CREATE INDEX IF NOT EXISTS idx_primitive_idem_status
    ON primitive_idempotency_log(status);

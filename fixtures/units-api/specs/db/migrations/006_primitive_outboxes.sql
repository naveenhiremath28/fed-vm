CREATE TABLE IF NOT EXISTS primitive_command_outbox (
    caller_instance TEXT NOT NULL,
    txn_id TEXT NOT NULL,
    op_seq INTEGER NOT NULL,
    operation TEXT NOT NULL,
    kafka_key TEXT NOT NULL,
    kafka_value JSONB NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending',
    attempts INTEGER NOT NULL DEFAULT 0,
    last_error TEXT,
    next_attempt_at TIMESTAMPTZ,
    sent_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (caller_instance, txn_id, op_seq)
);

CREATE INDEX IF NOT EXISTS idx_primitive_cmd_outbox_status_next
    ON primitive_command_outbox (status, next_attempt_at);

CREATE TABLE IF NOT EXISTS workflow_signal_outbox (
    txn_id TEXT NOT NULL,
    op_seq INTEGER NOT NULL,
    signal_name TEXT NOT NULL,
    workflow_name TEXT NOT NULL,
    workflow_id TEXT NOT NULL,
    payload JSONB NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending',
    attempts INTEGER NOT NULL DEFAULT 0,
    last_error TEXT,
    next_attempt_at TIMESTAMPTZ,
    sent_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (txn_id, op_seq, signal_name)
);

CREATE INDEX IF NOT EXISTS idx_workflow_signal_outbox_status_next
    ON workflow_signal_outbox (status, next_attempt_at);

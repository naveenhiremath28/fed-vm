-- =============================================================================
-- SCOPE APPROVAL WORKFLOW REGISTRY SEED
-- =============================================================================
-- Seeds the workflow_registry row for the `scope-approval` workflow. Mirrors
-- units-workflows/apps/scope-approval/src/register.ts; both register the same
-- shape (so the API can still boot when the workflow service hasn't started
-- yet, and the workflow service's runtime register is an idempotent no-op).
--
-- The unified `reviewed` action accepts a per-scope array with status
-- (approved|rejected); the dispatcher in units-api translates each entry
-- into a distinct Restate signal (`approve` or `reject`). The `cancel`
-- action carries an optional scopes array (omit == cancel all pending the
-- caller requested on this client).
-- =============================================================================

INSERT INTO workflow_registry
    (id, workflow_name, version, description, config, steps, json_schema, restate_service, status, created_at, updated_at)
VALUES (
    gen_random_uuid(),
    'scope-approval',
    '1.0',
    'Protected-scope approval workflow with reviewed/cancel/expire lifecycle',
    '{}'::jsonb,
    '[
        {"name": "request",  "description": "Internal: spawned by clients/register or clients/update for each protected scope"},
        {"name": "reviewed", "description": "Super admin verdict (approve/reject) per scope"},
        {"name": "cancel",   "description": "Original requester withdraws one or more pending requests"}
    ]'::jsonb,
    '{
        "type": "object",
        "required": ["action", "data"],
        "oneOf": [
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["request"]},
                    "data": {
                        "type": "object",
                        "required": ["client_id", "scope"],
                        "properties": {
                            "client_id": {"type": "string", "format": "uuid"},
                            "scope":     {"type": "string", "minLength": 1}
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["reviewed"]},
                    "data": {
                        "type": "object",
                        "required": ["client_id", "scopes"],
                        "properties": {
                            "client_id": {"type": "string", "format": "uuid"},
                            "scopes": {
                                "type": "array",
                                "minItems": 1,
                                "items": {
                                    "type": "object",
                                    "required": ["scope", "status"],
                                    "properties": {
                                        "scope":  {"type": "string", "minLength": 1},
                                        "status": {"type": "string", "enum": ["approved", "rejected"]},
                                        "reason": {"type": "string"}
                                    }
                                }
                            }
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["cancel"]},
                    "data": {
                        "type": "object",
                        "required": ["client_id"],
                        "properties": {
                            "client_id": {"type": "string", "format": "uuid"},
                            "scopes": {
                                "type": "array",
                                "items": {"type": "string", "minLength": 1}
                            }
                        }
                    }
                }
            }
        ]
    }'::jsonb,
    'scope-approval',
    'active',
    NOW(),
    NOW()
)
ON CONFLICT (workflow_name, version) DO NOTHING;

-- =============================================================================
-- WORKFLOW REGISTRY SEED
-- =============================================================================
-- Seeds workflow_registry with the workflows owned by units-workflows. The
-- workflow service also self-registers via POST /v1/internal/workflows/register
-- on startup, but seeding directly lets the API boot with a populated registry
-- when the workflow service hasn't run yet (CI, fresh dev, integration tests).
--
-- Definitions here MUST stay in sync with:
--   units-workflows/apps/delegation/src/register.ts
--   units-workflows/apps/profile-update/src/register.ts
--
-- ON CONFLICT DO NOTHING keeps re-seeds idempotent and lets the live
-- workflow service own runtime updates after first registration.
-- =============================================================================

-- delegation-create: allow / deny + approve / reject / cancel lifecycle
INSERT INTO workflow_registry
    (id, workflow_name, version, description, config, steps, json_schema, restate_service, status, created_at, updated_at)
VALUES (
    gen_random_uuid(),
    'delegation-create',
    '1.0',
    'Create an allow or deny delegation with approve/reject/cancel lifecycle',
    '{}'::jsonb,
    '[
        {"name": "allow",   "description": "Create allow delegation"},
        {"name": "deny",    "description": "Create deny delegation"},
        {"name": "approve", "description": "Owner approves pending delegation"},
        {"name": "reject",  "description": "Owner rejects pending delegation"},
        {"name": "cancel",  "description": "Requester cancels pending delegation"}
    ]'::jsonb,
    '{
        "type": "object",
        "required": ["action", "data"],
        "oneOf": [
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["allow"]},
                    "data": {
                        "type": "object",
                        "required": ["grantee_address", "label", "permission"],
                        "properties": {
                            "grantee_address": {"type": "string", "description": "Plain-text username of the grantee (e.g., ''bob'')"},
                            "label":           {"type": "string"},
                            "permission":      {"type": "string", "enum": ["view", "transact", "manage"]},
                            "expires_at":      {"type": "string", "format": "date-time"}
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["deny"]},
                    "data": {
                        "type": "object",
                        "required": ["grantee_address", "label", "permission"],
                        "properties": {
                            "grantee_address": {"type": "string", "description": "Plain-text username of the grantee"},
                            "label":           {"type": "string"},
                            "permission":      {"type": "string", "enum": ["view", "transact", "manage"]}
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["approve"]},
                    "data": {
                        "type": "object",
                        "required": ["delegation_id"],
                        "properties": {"delegation_id": {"type": "string", "format": "uuid"}}
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["reject"]},
                    "data": {
                        "type": "object",
                        "required": ["delegation_id"],
                        "properties": {"delegation_id": {"type": "string", "format": "uuid"}}
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"type": "string", "enum": ["cancel"]},
                    "data": {
                        "type": "object",
                        "required": ["delegation_id"],
                        "properties": {"delegation_id": {"type": "string", "format": "uuid"}}
                    }
                }
            }
        ]
    }'::jsonb,
    'delegation',
    'active',
    NOW(),
    NOW()
)
ON CONFLICT (workflow_name, version) DO NOTHING;

-- delegation-revoke: synchronous revocation
INSERT INTO workflow_registry
    (id, workflow_name, version, description, config, steps, json_schema, restate_service, status, created_at, updated_at)
VALUES (
    gen_random_uuid(),
    'delegation-revoke',
    '1.0',
    'Revoke an active delegation',
    '{}'::jsonb,
    '[{"name": "revoke", "description": "Revoke delegation"}]'::jsonb,
    '{
        "type": "object",
        "required": ["action", "data"],
        "properties": {
            "action": {"type": "string", "enum": ["revoke"]},
            "data": {
                "type": "object",
                "required": ["delegation_id"],
                "properties": {"delegation_id": {"type": "string", "format": "uuid"}}
            }
        }
    }'::jsonb,
    'delegation',
    'active',
    NOW(),
    NOW()
)
ON CONFLICT (workflow_name, version) DO NOTHING;

-- delegation-activate: internal callbacks from Restate -> units-api
INSERT INTO workflow_registry
    (id, workflow_name, version, description, config, steps, json_schema, restate_service, status, created_at, updated_at)
VALUES (
    gen_random_uuid(),
    'delegation-activate',
    '1.0',
    'Internal delegation lifecycle callbacks from workflow service',
    '{}'::jsonb,
    '[
        {"name": "activate", "description": "Activate pending delegation"},
        {"name": "reject",   "description": "Reject pending delegation"},
        {"name": "expire",   "description": "Expire pending delegation"},
        {"name": "cancel",   "description": "Cancel pending delegation"}
    ]'::jsonb,
    '{
        "type": "object",
        "required": ["action", "data"],
        "properties": {
            "action": {"type": "string", "enum": ["activate", "reject", "expire", "cancel"]},
            "data": {
                "type": "object",
                "required": ["delegation_id"],
                "properties": {
                    "delegation_id":   {"type": "string", "format": "uuid"},
                    "grantor_address": {"type": "string"}
                }
            }
        }
    }'::jsonb,
    'delegation',
    'active',
    NOW(),
    NOW()
)
ON CONFLICT (workflow_name, version) DO NOTHING;

-- profile-update: OTP-verified profile change
INSERT INTO workflow_registry
    (id, workflow_name, version, description, config, steps, json_schema, restate_service, status, created_at, updated_at)
VALUES (
    gen_random_uuid(),
    'profile-update',
    '1.0',
    'Profile update workflow with OTP verification',
    '{"otpTimeoutMs": 600000}'::jsonb,
    '[
        {"name": "initiate",                 "description": "Start the profile update workflow"},
        {"name": "verify_current_ownership", "description": "Verify current owner via OTP"},
        {"name": "verify_new_email",         "description": "Verify new email via OTP"},
        {"name": "verify_new_mobile",        "description": "Verify new mobile via OTP"},
        {"name": "execute_update",           "description": "Apply the profile changes"}
    ]'::jsonb,
    '{
        "$schema": "http://json-schema.org/draft-07/schema#",
        "type": "object",
        "oneOf": [
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"enum": ["initiate"]},
                    "data": {
                        "type": "object",
                        "anyOf": [
                            {"required": ["name"]},
                            {"required": ["email"]},
                            {"required": ["mobile"]}
                        ],
                        "properties": {
                            "name":   {"type": "string"},
                            "email":  {"type": "string", "format": "email"},
                            "mobile": {"type": "string"}
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"enum": ["verify_current_ownership"]},
                    "data": {
                        "type": "object",
                        "required": ["workflowId", "otp", "recipient"],
                        "properties": {
                            "workflowId": {"type": "string", "minLength": 1},
                            "otp":        {"type": "string", "minLength": 4},
                            "recipient":  {"type": "string", "minLength": 1}
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"enum": ["verify_new_email"]},
                    "data": {
                        "type": "object",
                        "required": ["workflowId", "otp", "recipient"],
                        "properties": {
                            "workflowId": {"type": "string", "minLength": 1},
                            "otp":        {"type": "string", "minLength": 4},
                            "recipient":  {"type": "string", "minLength": 1}
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"enum": ["verify_new_mobile"]},
                    "data": {
                        "type": "object",
                        "required": ["workflowId", "otp", "recipient"],
                        "properties": {
                            "workflowId": {"type": "string", "minLength": 1},
                            "otp":        {"type": "string", "minLength": 4},
                            "recipient":  {"type": "string", "minLength": 1}
                        }
                    }
                }
            },
            {
                "required": ["action", "data"],
                "properties": {
                    "action": {"enum": ["execute_update"]},
                    "data": {
                        "type": "object",
                        "required": ["workflowId", "accountId"],
                        "properties": {
                            "workflowId": {"type": "string", "minLength": 1},
                            "accountId":  {"type": "string", "minLength": 1},
                            "name":       {"type": "string"},
                            "email":      {"type": "string"},
                            "mobile":     {"type": "string"}
                        }
                    }
                }
            }
        ]
    }'::jsonb,
    'profileUpdate',
    'active',
    NOW(),
    NOW()
)
ON CONFLICT (workflow_name, version) DO NOTHING;

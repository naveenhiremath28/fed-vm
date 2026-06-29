-- =============================================================================
-- SEED DATA - Integration Providers (Pre-prod Environment)
-- =============================================================================

-- Signzy India KYC Flow
INSERT INTO integration_providers (
    provider_key, provider_name, provider_type, flow_id, country, config, credentials, features, status
) VALUES (
    'signzy',
    'Signzy India KYC',
    'credential_provider',
    '922e2a58-6afa-4a81-a13b-37aa76793641',
    'IN',
    '{
        "flowId": "922e2a58-6afa-4a81-a13b-37aa76793641",
        "baseUrl": "https://api-preproduction.signzy.app",
        "apiVersion": "v2",
        "callbackUrl": "https://foundry.finternetlab.io/api/v1/credential/callback/signzy",
        "failureRedirectPath": "https://foundry.finternetlab.io/dashboard/?kyc=failure",
        "journeyLinkValidity": 3600,
        "successRedirectPath": "https://foundry.finternetlab.io/dashboard/?kyc=succes",
        "journeySessionExpiry": 600,
        "journeyEndpoint": "/api/v3/otk-service/get-journey",
        "timeout": 30000,
        "retryAttempts": 3
    }'::JSONB,
    '{
        "apiKey": "44ahJYxr982JGbd8dfRG6Rz7oLEQl5Ee"
    }'::JSONB,
    '{
        "supportsCallback": true,
        "supportsPolling": true,
        "selfieVerification": true,
        "livenessCheck": true
    }'::JSONB,
    'active'
) ON CONFLICT (provider_key, flow_id) DO UPDATE SET
    provider_name = EXCLUDED.provider_name,
    provider_type = EXCLUDED.provider_type,
    country = EXCLUDED.country,
    config = EXCLUDED.config,
    credentials = EXCLUDED.credentials,
    features = EXCLUDED.features,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Signzy UAE KYC Flow
INSERT INTO integration_providers (
    provider_key, provider_name, provider_type, flow_id, country, config, credentials, features, status
) VALUES (
    'signzy',
    'Signzy UAE KYC',
    'credential_provider',
    'e6961430-1fba-4a62-97f9-c0e08869cca7',
    'AE',
    '{
        "flowId": "e6961430-1fba-4a62-97f9-c0e08869cca7",
        "baseUrl": "https://api-preproduction.signzy.app",
        "apiVersion": "v2",
        "callbackUrl": "https://foundry.finternetlab.io/api/v1/credential/callback/signzy",
        "failureRedirectPath": "https://foundry.finternetlab.io/dashboard/?kyc=failure",
        "journeyLinkValidity": 3600,
        "successRedirectPath": "https://foundry.finternetlab.io/dashboard/?kyc=succes",
        "journeySessionExpiry": 600,
        "journeyEndpoint": "/api/v3/otk-service/get-journey",
        "timeout": 30000,
        "retryAttempts": 3
    }'::JSONB,
    '{
        "apiKey": "44ahJYxr982JGbd8dfRG6Rz7oLEQl5Ee"
    }'::JSONB,
    '{
        "supportsCallback": true,
        "supportsPolling": true,
        "selfieVerification": true,
        "livenessCheck": true
    }'::JSONB,
    'active'
) ON CONFLICT (provider_key, flow_id) DO UPDATE SET
    provider_name = EXCLUDED.provider_name,
    provider_type = EXCLUDED.provider_type,
    country = EXCLUDED.country,
    config = EXCLUDED.config,
    credentials = EXCLUDED.credentials,
    features = EXCLUDED.features,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Signzy Global KYC Flow
INSERT INTO integration_providers (
    provider_key, provider_name, provider_type, flow_id, country, config, credentials, features, status
) VALUES (
    'signzy',
    'Signzy Global KYC',
    'credential_provider',
    'eb589c5d-8f88-46ba-9299-fd7a47ed0078',
    NULL,
    '{
        "flowId": "eb589c5d-8f88-46ba-9299-fd7a47ed0078",
        "baseUrl": "https://api-preproduction.signzy.app",
        "apiVersion": "v2",
        "callbackUrl": "https://foundry.finternetlab.io/api/v1/credential/callback/signzy",
        "failureRedirectPath": "https://foundry.finternetlab.io/dashboard/?kyc=failure",
        "journeyLinkValidity": 3600,
        "successRedirectPath": "https://foundry.finternetlab.io/dashboard/?kyc=succes",
        "journeySessionExpiry": 600,
        "journeyEndpoint": "/api/v3/otk-service/get-journey",
        "timeout": 30000,
        "retryAttempts": 3

    }'::JSONB,
    '{
        "apiKey": "44ahJYxr982JGbd8dfRG6Rz7oLEQl5Ee"
    }'::JSONB,
    '{
        "supportsCallback": true,
        "supportsPolling": true,
        "multiCountry": true,
        "selfieVerification": true,
        "livenessCheck": true
    }'::JSONB,
    'active'
) ON CONFLICT (provider_key, flow_id) DO UPDATE SET
    provider_name = EXCLUDED.provider_name,
    provider_type = EXCLUDED.provider_type,
    country = EXCLUDED.country,
    config = EXCLUDED.config,
    credentials = EXCLUDED.credentials,
    features = EXCLUDED.features,
    status = EXCLUDED.status,
    updated_at = NOW();

-- Verification
SELECT '=== Integration Providers ===' AS section;
SELECT provider_key, provider_name, provider_type, flow_id, country, status
FROM integration_providers ORDER BY provider_key, country NULLS LAST;

-- Sumsub Global KYC Flow --
INSERT INTO integration_providers (
    provider_key, provider_name, provider_type, flow_id, country, config, credentials, features, status
) VALUES (
    'sumsub',
    'Sumsub Global KYC',
    'credential_provider',
    'id-and-liveness',
    NULL,
    '{
        "baseUrl": "https://api.sumsub.com",
        "levelName": "id-and-liveness",
        "webSdkUrl": "https://foundry.finternetlab.io/kyc/sumsub",
        "callbackUrl": "https://foundry.finternetlab.io/api/v1/credential/callback/sumsub",
        "accessTokenTtlSecs": 600,
        "journeyLinkValidity": 3600,
        "successRedirectPath": "https://foundry.finternetlab.io/credential-callback",
        "failureRedirectPath": "https://foundry.finternetlab.io/credential-callback?result=failure"
    }'::JSONB,
    '{
        "appToken": "sbx:yWrDWcjuPb5YZYDqQESUJbfS.4KtdFY07E5BT6ot2nTP2UCKBP9dkCLM1",
        "secretKey": "JX5NXxpeDnunt4Umf9dttwN5NVRBnmPH",
        "webhookSecretKey": "YOUR_SUMSUB_WEBHOOK_SECRET"
    }'::JSONB,
    '{
        "multiCountry": true,
        "livenessCheck": true,
        "supportsPolling": false,
        "supportsCallback": true,
        "selfieVerification": true
    }'::JSONB,
    'active'
) ON CONFLICT (provider_key, flow_id) DO UPDATE SET
    provider_name       = EXCLUDED.provider_name,
    config              = EXCLUDED.config,
    credentials         = EXCLUDED.credentials,
    features            = EXCLUDED.features,
    updated_at          = NOW();

-- Verification
SELECT '=== Integration Providers ===' AS section;
SELECT provider_key, provider_name, provider_type, flow_id, country, status
FROM integration_providers ORDER BY provider_key, country NULLS LAST;

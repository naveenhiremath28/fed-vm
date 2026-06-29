#!/bin/bash
set -e

# =============================================================================
# REGISTER USERS VIA API
# =============================================================================
# This script registers users (token managers + test users) via the API
# instead of direct database inserts. This ensures proper account creation
# flow including Keycloak user provisioning.
#
# Usage: ./scripts/seed/register-users-via-api.sh
#
# Prerequisites:
#   - API server running (make start-dev)
#   - Mock mode enabled (OTP verification uses "123456")
#
# Flow per user:
#   1. POST /v1/account/login (send OTP)
#   2. POST /v1/account/login (verify OTP with "123456")
#   3. POST /v1/account/create (create account with token)
#   4. POST /v1/account/get (print profile)
#   5. POST /v1/account/logout
# =============================================================================

# Configuration
API_URL="${API_URL:-http://localhost:3000}"
DEVELOPER_TOKEN="${DEVELOPER_TOKEN:-dev_pk_test_token}"
MOCK_OTP="123456"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper function to generate UUID
generate_uuid() {
    if command -v uuidgen &> /dev/null; then
        uuidgen | tr '[:upper:]' '[:lower:]'
    else
        cat /proc/sys/kernel/random/uuid 2>/dev/null || echo "$(date +%s)-$$-$RANDOM"
    fi
}

# Helper function to get current timestamp
get_timestamp() {
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

# Step 1: Send OTP
send_otp() {
    local username="$1"
    local msg_id=$(generate_uuid)
    local ts=$(get_timestamp)

    local payload=$(cat <<EOF
{
    "context": {
        "id": "api.account.login",
        "version": "1.0",
        "ts": "$ts",
        "msgId": "$msg_id",
        "developerToken": "$DEVELOPER_TOKEN"
    },
    "payload": {
        "username": "$username"
    }
}
EOF
)

    local response=$(curl -sf -X POST "${API_URL}/v1/account/login" \
        -H "Content-Type: application/json" \
        -d "$payload" 2>/dev/null)

    local status=$(echo "$response" | jq -r '.context.status // "unknown"')
    if [ "$status" = "successful" ]; then
        return 0
    else
        echo "$response"
        return 1
    fi
}

# Step 2: Verify OTP and get token
verify_otp() {
    local username="$1"
    local msg_id=$(generate_uuid)
    local ts=$(get_timestamp)

    local payload=$(cat <<EOF
{
    "context": {
        "id": "api.account.login",
        "version": "1.0",
        "ts": "$ts",
        "msgId": "$msg_id",
        "developerToken": "$DEVELOPER_TOKEN"
    },
    "payload": {
        "username": "$username",
        "otp": "$MOCK_OTP"
    }
}
EOF
)

    local response=$(curl -sf -X POST "${API_URL}/v1/account/login" \
        -H "Content-Type: application/json" \
        -d "$payload" 2>/dev/null)

    local status=$(echo "$response" | jq -r '.context.status // "unknown"')
    if [ "$status" = "successful" ]; then
        echo "$response" | jq -r '.response.accessToken'
        return 0
    else
        echo "ERROR: $response" >&2
        return 1
    fi
}

# Step 3: Create account
create_account() {
    local token="$1"
    local address="$2"
    local name="$3"
    local entity_type="$4"
    local msg_id=$(generate_uuid)
    local ts=$(get_timestamp)

    local payload=$(cat <<EOF
{
    "context": {
        "id": "api.account.create",
        "version": "1.0",
        "ts": "$ts",
        "msgId": "$msg_id",
        "developerToken": "$DEVELOPER_TOKEN",
        "authorization": "Bearer $token"
    },
    "payload": {
        "address": "$address",
        "name": "$name",
        "entityType": "$entity_type"
    }
}
EOF
)

    local response=$(curl -sf -X POST "${API_URL}/v1/account/create" \
        -H "Content-Type: application/json" \
        -d "$payload" 2>/dev/null)

    local status=$(echo "$response" | jq -r '.context.status // "unknown"')
    if [ "$status" = "successful" ]; then
        echo "$response" | jq -r '.response.accessToken // empty'
        return 0
    else
        local error_code=$(echo "$response" | jq -r '.context.error.code // "unknown"')
        if [ "$error_code" = "IDENTIFIER_TAKEN" ]; then
            echo "EXISTING"
            return 0
        fi
        echo "ERROR: $response" >&2
        return 1
    fi
}

# Step 4: Get account profile
get_profile() {
    local token="$1"
    local msg_id=$(generate_uuid)
    local ts=$(get_timestamp)

    local payload=$(cat <<EOF
{
    "context": {
        "id": "api.account.get",
        "version": "1.0",
        "ts": "$ts",
        "msgId": "$msg_id",
        "developerToken": "$DEVELOPER_TOKEN",
        "authorization": "Bearer $token"
    },
    "payload": {}
}
EOF
)

    local response=$(curl -sf -X POST "${API_URL}/v1/account/get" \
        -H "Content-Type: application/json" \
        -d "$payload" 2>/dev/null)

    local status=$(echo "$response" | jq -r '.context.status // "unknown"')
    if [ "$status" = "successful" ]; then
        echo "$response" | jq '.response'
        return 0
    else
        echo "$response" >&2
        return 1
    fi
}

# Step 5: Logout
logout() {
    local token="$1"
    local msg_id=$(generate_uuid)
    local ts=$(get_timestamp)

    local payload=$(cat <<EOF
{
    "context": {
        "id": "api.account.logout",
        "version": "1.0",
        "ts": "$ts",
        "msgId": "$msg_id",
        "developerToken": "$DEVELOPER_TOKEN",
        "authorization": "Bearer $token"
    },
    "payload": {}
}
EOF
)

    curl -sf -X POST "${API_URL}/v1/account/logout" \
        -H "Content-Type: application/json" \
        -d "$payload" > /dev/null 2>&1
}

# Main registration function
register_user() {
    local email="$1"
    local address="$2"
    local name="$3"
    local entity_type="$4"

    echo -e "${BLUE}Registering:${NC} $address ($name)"

    # Step 1: Send OTP
    if ! send_otp "$email"; then
        echo -e "  ${RED}Failed to send OTP${NC}"
        return 1
    fi
    echo -e "  ${GREEN}OTP sent${NC}"

    # Step 2: Verify OTP
    local token=$(verify_otp "$email")
    if [ -z "$token" ] || [[ "$token" == ERROR* ]]; then
        echo -e "  ${RED}Failed to verify OTP${NC}"
        return 1
    fi
    echo -e "  ${GREEN}OTP verified${NC}"

    # Step 3: Create account
    local result=$(create_account "$token" "$address" "$name" "$entity_type")
    if [ "$result" = "EXISTING" ]; then
        echo -e "  ${YELLOW}Account already exists${NC}"
        logout "$token"
        return 0
    elif [ -z "$result" ] || [[ "$result" == ERROR* ]]; then
        echo -e "  ${RED}Failed to create account${NC}"
        return 1
    fi
    echo -e "  ${GREEN}Account created${NC}"

    # Use new token from create response if available
    if [ -n "$result" ] && [ "$result" != "null" ]; then
        token="$result"
    fi

    # Step 4: Get profile
    local profile=$(get_profile "$token")
    if [ -n "$profile" ]; then
        echo -e "  ${GREEN}Profile:${NC}"
        echo "$profile" | jq -c '{address, name, entityType, did}'
    fi

    # Step 5: Logout
    logout "$token"
    echo -e "  ${GREEN}Logged out${NC}"
    echo ""

    return 0
}

# =============================================================================
# USER DATA
# =============================================================================

echo ""
echo "=========================================="
echo "  REGISTERING TOKEN MANAGERS (BUSINESS)"
echo "=========================================="
echo ""

# Token Managers - Fungible Tokens
register_user "treasury@circle.com" "circle-treasury" "Circle Treasury" "BUSINESS"
register_user "treasurer@tether.io" "tether-treasury" "Tether Treasury" "BUSINESS"
register_user "treasury-eu@circle.com" "circle-treasury-eu" "Circle EU Treasury" "BUSINESS"
register_user "digital-assets@hsbc.co.uk" "digital-assets" "HSBC Digital Assets" "BUSINESS"
register_user "digital-rupee@hdfc.co.in" "digital-rupee" "HDFC Digital Rupee" "BUSINESS"
register_user "treasury@nfh.io" "nfh-treasury" "NFH Treasury" "BUSINESS"

# Token Managers - NFTs
register_user "curator@opensea.io" "opensea-curator" "OpenSea Art Curator" "BUSINESS"
register_user "admin@realassets.io" "realassets-admin" "RealAssets Registry" "BUSINESS"

echo ""
echo "=========================================="
echo "  REGISTERING TEST USERS (Individual)"
echo "=========================================="
echo ""

# US-based users
register_user "ravi.mula@finternetlab.io" "alice" "Alice Johnson" "Individual"
register_user "ravinder.kumar@finternetlab.io" "bob" "Bob Smith" "Individual"
register_user "naveen.hiremath@finternetlab.io" "charlie" "Charlie Brown" "Individual"
register_user "likhita.vadapally@finternetlab.io" "diana" "Diana Prince" "Individual"
register_user "vineet.nair@finternetlab.io" "edward" "Edward Norton" "Individual"

# EU-based users
register_user "franz@example.de" "franz" "Franz Mueller" "Individual"
register_user "krutika.phirangi@finternetlab.io" "greta" "Greta Lindberg" "Individual"
register_user "henri@example.fr" "henri" "Henri Dupont" "Individual"

# UK-based users
register_user "ian@example.co.uk" "ian" "Ian Williams" "Individual"
register_user "jane@example.co.uk" "jane" "Jane Austen" "Individual"
register_user "kevin@example.co.uk" "kevin" "Kevin Hart" "Individual"

# India-based users
register_user "lakshmi@example.co.in" "lakshmi" "Lakshmi Sharma" "Individual"
register_user "mohan@example.co.in" "mohan" "Mohan Patel" "Individual"
register_user "neha@example.co.in" "neha" "Neha Gupta" "Individual"
register_user "om@example.co.in" "om" "Om Prakash" "Individual"

echo ""
echo "=========================================="
echo "  REGISTRATION COMPLETE"
echo "=========================================="
echo ""
echo "Users registered via API. Accounts are now available in:"
echo "  - PostgreSQL (accounts table)"
echo "  - Keycloak (finternet realm)"
echo ""

#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 || ( "$1" != staging && "$1" != production ) ]]; then
  echo "Usage: $0 staging|production" >&2
  exit 2
fi

: "${TEST_EMAIL:?Set TEST_EMAIL to the Cognito test email}"
: "${TEST_PASSWORD:?Set TEST_PASSWORD to the Cognito test password}"

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ENVIRONMENT_DIR="$SCRIPT_DIR/environments/$1"

# Use only the selected environment's state. Never discover targets by name.
WORKSPACE=$(terraform -chdir="$ENVIRONMENT_DIR" workspace show)
if [[ "$WORKSPACE" != default ]]; then
  echo "Use the default Terraform workspace in $ENVIRONMENT_DIR." >&2
  exit 1
fi
DEPLOYED_ENVIRONMENT=$(terraform -chdir="$ENVIRONMENT_DIR" output -raw environment)
if [[ "$DEPLOYED_ENVIRONMENT" != "$1" ]]; then
  echo "Terraform state does not match the requested environment." >&2
  exit 1
fi
REGION=$(terraform -chdir="$ENVIRONMENT_DIR" output -raw region)
USER_POOL_ID=$(terraform -chdir="$ENVIRONMENT_DIR" output -raw user_pool_id)
CLIENT_ID=$(terraform -chdir="$ENVIRONMENT_DIR" output -raw user_pool_client_id)
API_GATEWAY_URL=$(terraform -chdir="$ENVIRONMENT_DIR" output -raw api_gateway_url)

printf 'Environment: %s\nAPI Gateway: %s\nCognito user pool: %s\n' "$1" "$API_GATEWAY_URL" "$USER_POOL_ID"

# Reusing an existing test user is expected; other AWS failures must stop the script.
if USER_STATUS=$(aws --region "$REGION" cognito-idp admin-get-user \
  --user-pool-id "$USER_POOL_ID" --username "$TEST_EMAIL" \
  --query UserStatus --output text 2>&1); then
  :
elif [[ "$USER_STATUS" == *"(UserNotFoundException)"* ]]; then
  aws --region "$REGION" cognito-idp sign-up \
    --client-id "$CLIENT_ID" --username "$TEST_EMAIL" \
    --password "$TEST_PASSWORD" \
    --user-attributes "Name=email,Value=$TEST_EMAIL" > /dev/null
  USER_STATUS=UNCONFIRMED
else
  printf '%s\n' "$USER_STATUS" >&2
  exit 1
fi

if [[ "$USER_STATUS" == UNCONFIRMED ]]; then
  aws --region "$REGION" cognito-idp admin-confirm-sign-up \
    --user-pool-id "$USER_POOL_ID" --username "$TEST_EMAIL"
elif [[ "$USER_STATUS" != CONFIRMED ]]; then
  printf 'Test user has unsupported status: %s\n' "$USER_STATUS" >&2
  exit 1
fi

# JSON preserves passwords containing punctuation used by AWS CLI shorthand syntax.
AUTH_PARAMETERS=$(python3 -c 'import json, os; print(json.dumps({"USERNAME": os.environ["TEST_EMAIL"], "PASSWORD": os.environ["TEST_PASSWORD"]}))')
AUTH_OUTPUT=$(aws --region "$REGION" cognito-idp initiate-auth \
  --auth-flow USER_PASSWORD_AUTH --client-id "$CLIENT_ID" \
  --auth-parameters "$AUTH_PARAMETERS" --output json)

# This local helper prints tokens for manual API testing; do not run it in CI logs.
python3 -c '
import json, sys
result = json.load(sys.stdin).get("AuthenticationResult", {})
if not result.get("IdToken") or not result.get("AccessToken"):
    sys.exit("Authentication did not return tokens; check the Cognito user status.")
print("JWT ID TOKEN:")
print(result["IdToken"])
print("JWT ACCESS TOKEN:")
print(result["AccessToken"])
' <<< "$AUTH_OUTPUT"

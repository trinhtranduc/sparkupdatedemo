#!/bin/bash
# Helper script để import Sparkle EdDSA private key

set -e

if [ -z "$SPARKLE_EDDSA_PRIVATE_KEY" ]; then
  echo "❌ Error: SPARKLE_EDDSA_PRIVATE_KEY secret not set"
  exit 1
fi

KEYCHAIN_PATH="${KEYCHAIN_PATH:-$RUNNER_TEMP/build.keychain}"
SPARKLE_SERVICE_NAME="https://sparkle-project.org"

# Setup keychain
security unlock-keychain -p "" "$KEYCHAIN_PATH"
security list-keychains -s "$KEYCHAIN_PATH"
security default-keychain -s "$KEYCHAIN_PATH"
security set-keychain-settings -t 3600 -u "$KEYCHAIN_PATH"

# Import key
echo "Adding EdDSA private key to keychain..."
security delete-generic-password -a "ed25519" -s "$SPARKLE_SERVICE_NAME" "$KEYCHAIN_PATH" 2>&1 || true

security add-generic-password \
  -a "ed25519" \
  -s "$SPARKLE_SERVICE_NAME" \
  -w "$SPARKLE_EDDSA_PRIVATE_KEY" \
  -U \
  -T /usr/bin/security \
  -T /usr/bin/codesign \
  "$KEYCHAIN_PATH"

# Verify
TEST_KEY=$(security find-generic-password -a "ed25519" -s "$SPARKLE_SERVICE_NAME" -w "$KEYCHAIN_PATH" 2>&1)
if [[ "$TEST_KEY" =~ "could not be found" ]] || [[ "$TEST_KEY" =~ "SecKeychainSearchCopyNext" ]]; then
  echo "❌ Error: Could not retrieve key from keychain"
  exit 1
fi

echo "✅ EdDSA key imported (length: ${#TEST_KEY} characters)"


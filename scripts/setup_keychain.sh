#!/bin/bash
# Helper script để setup keychain cho CI/CD

set -e

KEYCHAIN_PATH="${KEYCHAIN_PATH:-$RUNNER_TEMP/build.keychain}"

# Unlock và setup keychain
security unlock-keychain -p "" "$KEYCHAIN_PATH"
security list-keychains -s "$KEYCHAIN_PATH"
security default-keychain -s "$KEYCHAIN_PATH"
security set-keychain-settings -t 3600 -u "$KEYCHAIN_PATH"

echo "✅ Keychain setup complete: $KEYCHAIN_PATH"


#!/bin/bash
# Helper script để import Developer ID certificate

set -e

if [ -z "$CERTIFICATE_P12_DATA" ] || [ -z "$CERTIFICATE_PASSWORD" ]; then
  echo "❌ Error: CERTIFICATE_P12_DATA and CERTIFICATE_PASSWORD must be set"
  exit 1
fi

KEYCHAIN_PATH="$RUNNER_TEMP/build.keychain"

# Tạo keychain
mkdir -p /tmp/certs
echo "$CERTIFICATE_P12_DATA" | base64 --decode > /tmp/certs/certificate.p12

security create-keychain -p "" "$KEYCHAIN_PATH"
security list-keychains -s "$KEYCHAIN_PATH"
security default-keychain -s "$KEYCHAIN_PATH"
security unlock-keychain -p "" "$KEYCHAIN_PATH"
security set-keychain-settings -t 3600 -u "$KEYCHAIN_PATH"

# Import certificate
security import /tmp/certs/certificate.p12 -k "$KEYCHAIN_PATH" -P "$CERTIFICATE_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "" "$KEYCHAIN_PATH"

# Verify
echo "Available certificates:"
security find-identity -v -p codesigning "$KEYCHAIN_PATH"

# Cleanup
rm -rf /tmp/certs

echo "KEYCHAIN_PATH=$KEYCHAIN_PATH" >> $GITHUB_ENV
echo "✅ Certificate imported successfully"


#!/bin/bash
# Helper script để deploy appcast.xml và DMG file lên Vercel

set -e

VERSION="$1"
VERCEL_PROJECT_NAME="${VERCEL_PROJECT_NAME:-sparkupdatedemo-updates}"

if [ -z "$VERSION" ]; then
  echo "Usage: $0 <version> [vercel_project_name]"
  echo "   Or set VERCEL_PROJECT_NAME environment variable"
  exit 1
fi

# Đường dẫn file appcast.xml và DMG sau khi build
APPCAST_FILE="build/$VERSION/updates/appcast.xml"
DMG_FILE="build/$VERSION/updates/sparkupdatedemo-$VERSION.dmg"

# Kiểm tra file có tồn tại không
if [ ! -f "$APPCAST_FILE" ]; then
  echo "❌ Error: appcast.xml not found at $APPCAST_FILE"
  exit 1
fi

if [ ! -f "$DMG_FILE" ]; then
  echo "❌ Error: DMG file not found at $DMG_FILE"
  exit 1
fi

echo "📄 Found appcast.xml at: $APPCAST_FILE"
echo "📦 Found DMG file at: $DMG_FILE"

# Tạo thư mục public tạm thời để deploy
TEMP_PUBLIC_DIR="${RUNNER_TEMP:-/tmp}/vercel_public_$$"
mkdir -p "$TEMP_PUBLIC_DIR"

echo "📁 Creating public directory for Vercel deployment..."
cp "$APPCAST_FILE" "$TEMP_PUBLIC_DIR/appcast.xml"
cp "$DMG_FILE" "$TEMP_PUBLIC_DIR/sparkupdatedemo-$VERSION.dmg"

# Kiểm tra Vercel CLI có được cài đặt không
if ! command -v vercel &> /dev/null; then
  echo "⚠️  Vercel CLI not found. Installing..."
  npm install -g vercel
fi

# Deploy lên Vercel
echo "🚀 Deploying to Vercel..."
cd "$TEMP_PUBLIC_DIR"

# Sử dụng Vercel CLI để deploy
# --yes: auto-confirm
# --prod: deploy to production
# --name: project name
vercel deploy --yes --prod --name "$VERCEL_PROJECT_NAME" 2>&1 | tee /tmp/vercel_deploy.log

# Extract deployment URL từ output
DEPLOYMENT_URL=$(grep -oP 'https://[^\s]+\.vercel\.app' /tmp/vercel_deploy.log | head -1)

if [ -z "$DEPLOYMENT_URL" ]; then
  echo "❌ Error: Could not extract deployment URL from Vercel output"
  cat /tmp/vercel_deploy.log
  exit 1
fi

echo "✅ Successfully deployed to Vercel"
echo "✅ Deployment URL: $DEPLOYMENT_URL"
echo "✅ Appcast URL: $DEPLOYMENT_URL/appcast.xml"
echo "✅ DMG URL: $DEPLOYMENT_URL/sparkupdatedemo-$VERSION.dmg"

# Cleanup
rm -rf "$TEMP_PUBLIC_DIR"
rm -f /tmp/vercel_deploy.log

# Export URLs để script khác có thể dùng
export VERCEL_APPCAST_URL="$DEPLOYMENT_URL/appcast.xml"
export VERCEL_DMG_URL="$DEPLOYMENT_URL/sparkupdatedemo-$VERSION.dmg"

echo ""
echo "📝 Note: Update SUFeedURL in Info.plist to: $DEPLOYMENT_URL/appcast.xml"
echo "📝 Note: Update appcast.xml DMG URL to: $DEPLOYMENT_URL/sparkupdatedemo-$VERSION.dmg"


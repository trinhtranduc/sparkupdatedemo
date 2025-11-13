#!/bin/bash
# Helper script để update appcast.xml với public URL

set -e

VERSION="$1"
TAG_NAME="$2"
REPO="$3"
DEPLOY_TARGET="${4:-github-pages}"  # github-pages hoặc vercel

if [ -z "$VERSION" ] || [ -z "$TAG_NAME" ] || [ -z "$REPO" ]; then
  echo "Usage: $0 <version> <tag_name> <repo> [deploy_target]"
  echo "   deploy_target: github-pages (default) hoặc vercel"
  exit 1
fi

APPCAST_FILE="build/$VERSION/updates/appcast.xml"

# Extract repo owner and name from REPO (format: owner/repo)
REPO_OWNER=$(echo "$REPO" | cut -d'/' -f1)
REPO_NAME=$(echo "$REPO" | cut -d'/' -f2)

# Chọn URL dựa trên deploy target
if [ "$DEPLOY_TARGET" = "vercel" ]; then
  # Sử dụng Vercel URL nếu có environment variable, nếu không dùng default
  VERCEL_URL="${VERCEL_DEPLOYMENT_URL:-https://sparkupdatedemo-updates.vercel.app}"
  DMG_URL="${VERCEL_URL}/sparkupdatedemo-${VERSION}.dmg"
  echo "📝 Using Vercel URL: $DMG_URL"
else
  # Sử dụng GitHub Pages URL (default)
  DMG_URL="https://${REPO_OWNER}.github.io/${REPO_NAME}/sparkupdatedemo-${VERSION}.dmg"
  echo "📝 Using GitHub Pages URL: $DMG_URL"
fi

if [ ! -f "$APPCAST_FILE" ]; then
  echo "❌ Error: appcast.xml not found at $APPCAST_FILE"
  exit 1
fi

echo "📝 Updating appcast.xml with $DEPLOY_TARGET URL"
echo "   Old URL pattern: any URL containing 'sparkupdatedemo-$VERSION.dmg'"
echo "   New URL: $DMG_URL"

# Update URL - replace any URL containing sparkupdatedemo-VERSION.dmg
# Pattern: url="...sparkupdatedemo-VERSION.dmg" -> url="DMG_URL"
if [[ "$OSTYPE" == "darwin"* ]]; then
  # macOS sed syntax
  sed -i '' "s|url=\"[^\"]*sparkupdatedemo-$VERSION\.dmg\"|url=\"$DMG_URL\"|g" "$APPCAST_FILE"
else
  # Linux sed syntax
  sed -i "s|url=\"[^\"]*sparkupdatedemo-$VERSION\.dmg\"|url=\"$DMG_URL\"|g" "$APPCAST_FILE"
fi

echo "✅ Updated appcast.xml with URL: $DMG_URL"
echo ""
echo "📄 Updated appcast.xml content:"
cat "$APPCAST_FILE"


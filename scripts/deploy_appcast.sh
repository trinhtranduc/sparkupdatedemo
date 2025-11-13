#!/bin/bash
# Helper script để deploy appcast.xml và DMG file lên GitHub Pages (gh-pages branch, root)

set -e

VERSION="$1"
REPO_OWNER="$2"
REPO_NAME="$3"

if [ -z "$VERSION" ] || [ -z "$REPO_OWNER" ] || [ -z "$REPO_NAME" ]; then
  echo "Usage: $0 <version> <repo_owner> <repo_name>"
  exit 1
fi

# Setup Git
git config user.name "github-actions[bot]"
git config user.email "github-actions[bot]@users.noreply.github.com"

# Đường dẫn file appcast.xml và DMG sau khi build
APPCAST_FILE="build/$VERSION/updates/appcast.xml"
DMG_FILE="build/$VERSION/updates/sparkupdatedemo-$VERSION.dmg"

# Kiểm tra file có tồn tại không
if [ ! -f "$APPCAST_FILE" ]; then
  echo "❌ Error: appcast.xml not found at $APPCAST_FILE"
  echo "   Current branch: $(git branch --show-current)"
  echo "   Current directory: $(pwd)"
  echo "   Files in build/$VERSION/updates/:"
  ls -la "build/$VERSION/updates/" 2>/dev/null || echo "   Directory does not exist"
  exit 1
fi

if [ ! -f "$DMG_FILE" ]; then
  echo "❌ Error: DMG file not found at $DMG_FILE"
  echo "   Current branch: $(git branch --show-current)"
  echo "   Current directory: $(pwd)"
  echo "   Files in build/$VERSION/updates/:"
  ls -la "build/$VERSION/updates/" 2>/dev/null || echo "   Directory does not exist"
  exit 1
fi

echo "📄 Found appcast.xml at: $APPCAST_FILE"
echo "   File size: $(stat -f%z "$APPCAST_FILE" 2>/dev/null || stat -c%s "$APPCAST_FILE" 2>/dev/null) bytes"
echo "📦 Found DMG file at: $DMG_FILE"
echo "   File size: $(stat -f%z "$DMG_FILE" 2>/dev/null || stat -c%s "$DMG_FILE" 2>/dev/null) bytes"

# Lưu file vào temp directory TRƯỚC KHI checkout (vì build/ có thể không còn sau khi checkout)
# Sử dụng RUNNER_TEMP nếu có (GitHub Actions) hoặc /tmp
TEMP_DIR="${RUNNER_TEMP:-/tmp}"
TEMP_APPCAST="$TEMP_DIR/appcast_${VERSION}_$$.xml"
TEMP_DMG="$TEMP_DIR/sparkupdatedemo_${VERSION}_$$.dmg"

echo "💾 Saving appcast.xml to temporary location: $TEMP_APPCAST"
cp "$APPCAST_FILE" "$TEMP_APPCAST"

echo "💾 Saving DMG file to temporary location: $TEMP_DMG"
cp "$DMG_FILE" "$TEMP_DMG"

# Verify copy thành công
if [ ! -f "$TEMP_APPCAST" ] || [ ! -f "$TEMP_DMG" ]; then
  echo "❌ Error: Failed to copy files to temporary location"
  exit 1
fi

echo "✅ Successfully saved files to temporary location"

# Lưu branch hiện tại
CURRENT_BRANCH=$(git branch --show-current)
echo "📍 Current branch: $CURRENT_BRANCH"

# Stash hoặc reset các thay đổi local để có thể checkout
echo "💾 Stashing local changes (if any)..."
git stash push -m "Auto-stash before deploying to gh-pages" 2>/dev/null || true

# Fetch và checkout gh-pages branch
echo "📥 Fetching gh-pages branch..."
git fetch origin gh-pages:gh-pages 2>/dev/null || true

# Checkout hoặc tạo gh-pages branch
if git show-ref --verify --quiet refs/heads/gh-pages; then
  echo "📦 Checking out existing gh-pages branch"
  git checkout gh-pages 2>/dev/null || git checkout -f gh-pages
  # Xóa tất cả file cũ (trừ .git) TRƯỚC KHI copy files mới
  echo "🧹 Cleaning up old files..."
  git rm -rfq . 2>/dev/null || true
  git clean -fdq
  # Đảm bảo không có .gitignore nào có thể ignore DMG files
  rm -f .gitignore
else
  echo "📦 Creating new orphan gh-pages branch"
  git checkout --orphan gh-pages
  git rm -rfq . 2>/dev/null || true
  # Đảm bảo không có .gitignore
  rm -f .gitignore
fi

# Copy appcast.xml và DMG file từ temp vào root của gh-pages branch
# (SAU KHI đã clean, để không bị xóa)
echo "📋 Copying appcast.xml from temporary location..."
if [ ! -f "$TEMP_APPCAST" ]; then
  echo "❌ Error: Temporary appcast.xml not found at $TEMP_APPCAST"
  exit 1
fi
cp "$TEMP_APPCAST" appcast.xml

echo "📦 Copying DMG file from temporary location..."
if [ ! -f "$TEMP_DMG" ]; then
  echo "❌ Error: Temporary DMG file not found at $TEMP_DMG"
  exit 1
fi
cp "$TEMP_DMG" "sparkupdatedemo-$VERSION.dmg"

echo "✅ Copied appcast.xml and DMG file to gh-pages root"

# Verify files exist before committing
echo "🔍 Verifying files before commit..."
ls -lh appcast.xml "sparkupdatedemo-$VERSION.dmg" 2>/dev/null || {
  echo "❌ Error: Files not found after copy"
  ls -la
  exit 1
}

# Commit và push lên gh-pages branch
echo "💾 Committing changes to gh-pages branch..."

# Add files explicitly (force add to ensure they are tracked)
echo "📝 Adding files to git..."
git add -f appcast.xml
git add -f "sparkupdatedemo-$VERSION.dmg"

# Show what will be committed
echo "📋 Files to be committed:"
git status --short

# Verify files are staged
if ! git diff --cached --name-only | grep -q "appcast.xml"; then
  echo "⚠️  Warning: appcast.xml not staged"
fi
if ! git diff --cached --name-only | grep -q "sparkupdatedemo-$VERSION.dmg"; then
  echo "⚠️  Warning: DMG file not staged"
  echo "   Trying to add again..."
  git add -f "sparkupdatedemo-$VERSION.dmg"
  git status --short
fi

git commit -m "Deploy appcast.xml and DMG for version $VERSION" || {
  echo "⚠️  No changes to commit (files may already be up to date)"
  # Check if files exist but are identical
  if [ -f "appcast.xml" ] && [ -f "sparkupdatedemo-$VERSION.dmg" ]; then
    echo "   Files exist but may be identical to previous commit"
  fi
  exit 0
}

echo "📤 Pushing to gh-pages branch..."
git push origin gh-pages

# Verify push succeeded
echo "✅ Push completed. Verifying files on remote..."
git ls-remote --heads origin gh-pages

# Cleanup temp files
rm -f "$TEMP_APPCAST" "$TEMP_DMG"

# Quay lại branch gốc và restore stash
if [ -n "$CURRENT_BRANCH" ] && [ "$CURRENT_BRANCH" != "gh-pages" ]; then
  echo "🔄 Returning to original branch: $CURRENT_BRANCH"
  git checkout "$CURRENT_BRANCH" 2>/dev/null || true
  # Restore stash nếu có
  echo "📦 Restoring stashed changes (if any)..."
  git stash pop 2>/dev/null || true
fi

echo "✅ Successfully deployed to GitHub Pages"
echo "✅ Appcast URL: https://$REPO_OWNER.github.io/$REPO_NAME/appcast.xml"
echo "✅ DMG URL: https://$REPO_OWNER.github.io/$REPO_NAME/sparkupdatedemo-$VERSION.dmg"
echo ""
echo "📝 Note: Make sure GitHub Pages is configured to deploy from 'gh-pages' branch, '/ (root)' folder"

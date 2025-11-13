# Sparkle Update Demo - macOS App Release Process

Ứng dụng macOS demo sử dụng Sparkle framework để tự động cập nhật. Tài liệu này mô tả quy trình release từ đầu đến cuối, bao gồm setup GitHub Pages và CI/CD.

## 📋 Mục lục

- [Tổng quan quy trình](#tổng-quan-quy-trình)
- [Yêu cầu hệ thống](#yêu-cầu-hệ-thống)
- [Cấu hình ban đầu từ đầu](#cấu-hình-ban-đầu-từ-đầu)
- [Setup GitHub Pages](#setup-github-pages)
- [Quy trình release thủ công](#quy-trình-release-thủ-công)
- [Quy trình CI/CD tự động](#quy-trình-cicd-tự-động)
- [Cấu trúc thư mục build](#cấu-trúc-thư-mục-build)
- [Troubleshooting](#troubleshooting)

---

## 🎯 Tổng quan quy trình

Quy trình release bao gồm các bước chính:

1. **Setup ban đầu** - Cấu hình Apple Developer, Sparkle keys, GitHub Pages
2. **Set version** - Cập nhật version trong Xcode project
3. **Build & Notarize** - Tạo `.app` → notarize → tạo `.dmg` → notarize
4. **Sign EdDSA** - Ký DMG bằng EdDSA key cho Sparkle
5. **Upload DMG** - Upload file DMG lên GitHub Releases
6. **Update appcast.xml** - Cập nhật appcast với đường dẫn public của DMG
7. **Deploy appcast.xml** - Deploy lên GitHub Pages để app có thể check update
8. **Test** - Cài đặt và test trên máy macOS local

Sau đó, khi có version mới, lặp lại từ bước 2-7 (bỏ qua bước 8).

---

## 🔧 Yêu cầu hệ thống

### Bắt buộc

- **macOS** (để build và notarize) - Cần macOS vì chỉ có trên macOS mới có thể build và notarize app
- **Xcode** với Developer ID certificate đã cài đặt - Cần để build app và codesign
- **Apple Developer Account** với quyền notarization - Cần để notarize app (Apple yêu cầu)
- **Ruby** (để chạy build script) - Script build được viết bằng Ruby
- **Sparkle framework** (đã được thêm vào project qua SwiftPM) - Framework để tự động update

### Tùy chọn (cho CI/CD)

- **GitHub Actions** runner với macOS - Để tự động hóa quy trình
- **GitHub Personal Access Token** (PAT) - Tự động có sẵn trong GitHub Actions

---

## ⚙️ Cấu hình ban đầu từ đầu

### Bước 1: Cấu hình Apple Developer Account

#### 1.1. Tạo App-Specific Password

Apple yêu cầu App-Specific Password để notarize app từ command line:

1. Vào [Apple ID Account Page](https://appleid.apple.com/)
2. **Sign-In and Security** → **App-Specific Passwords**
3. Click **Generate an app-specific password**
4. Label: `Fastlane Notarization`
5. Copy password (ví dụ: `nzxe-pxge-enfj-xbyb`)

**Tại sao cần:** Apple yêu cầu 2FA khi notarize, và app-specific password là cách an toàn để authenticate từ script.

#### 1.2. Kiểm tra Developer ID Certificate

Certificate cần được cài đặt trong Keychain:

```bash
# Liệt kê tất cả Developer ID certificates
security find-identity -v -p codesigning
```

Bạn cần thấy certificate dạng:
```
Developer ID Application: Your Company Name (TEAM_ID)
```

**Nếu chưa có:**
1. Vào [Apple Developer Portal](https://developer.apple.com/account/)
2. **Certificates, Identifiers & Profiles** → **Certificates**
3. Tạo certificate mới: **Developer ID Application**
4. Download và double-click để cài vào Keychain

#### 1.3. Cấu hình trong Script

Script `scripts/build_and_notarize.rb` cần các biến môi trường:

```ruby
ENV["FASTLANE_USER"] = "your-email@example.com"  # Apple ID email
ENV["FASTLANE_APPLE_APPLICATION_SPECIFIC_PASSWORD"] = "nzxe-pxge-enfj-xbyb"  # App-specific password
ENV["SIGNING_IDENTIFIER"] = "Developer ID Application: Your Company (TEAM_ID)"  # Certificate name
ENV["TEAM_ID"] = "TEAM_ID"  # Team ID từ Apple Developer
```

**Cách cấu hình:**
- Option 1: Chỉnh sửa trực tiếp trong `scripts/build_and_notarize.rb`
- Option 2: Export trong shell trước khi chạy:
  ```bash
  export FASTLANE_USER="your-email@example.com"
  export FASTLANE_APPLE_APPLICATION_SPECIFIC_PASSWORD="nzxe-pxge-enfj-xbyb"
  export SIGNING_IDENTIFIER="Developer ID Application: Your Company (TEAM_ID)"
  export TEAM_ID="TEAM_ID"
  ```

### Bước 2: Cấu hình Sparkle EdDSA Key

Sparkle sử dụng EdDSA key pair để ký và xác thực các bản cập nhật. Đây là cơ chế bảo mật để đảm bảo file DMG không bị giả mạo.

#### 2.1. Kiểm tra Public Key trong Info.plist

Public key đã được embed trong app để verify updates:

```xml
<key>SUPublicEDKey</key>
<string>rRvDXHmg7LCyIeVOXnB9hQF00SkG5Ni79yPBGjxEVvM=</string>
```

**Tại sao cần:** Public key được embed trong app để verify EdDSA signature của DMG file. Nếu signature không khớp, Sparkle sẽ từ chối update.

#### 2.2. Kiểm tra Private Key trong Keychain

Private key được lưu trong macOS Keychain để ký DMG:

```bash
# Kiểm tra xem private key có trong keychain không
security find-generic-password -a "ed25519" -s "Sparkle" 2>&1
```

**Nếu có output:** Private key đã có → Bỏ qua bước 2.3

**Nếu không có:** Cần tạo mới → Xem bước 2.3

#### 2.3. Tạo EdDSA Key Pair mới (nếu chưa có)

**Lưu ý:** Nếu tạo key mới, bạn cần cập nhật public key trong `Info.plist`!

1. **Build project một lần để có Sparkle tools:**
   ```bash
   cd sparkupdatedemo
   xcodebuild -project sparkupdatedemo.xcodeproj -scheme sparkupdatedemo -configuration Release
   ```

2. **Tìm Sparkle generate_keys tool:**
   ```bash
   find . -name "generate_keys" -type f 2>/dev/null
   # Thường ở: build/*/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
   ```

3. **Chạy generate_keys:**
   ```bash
   ./build/0.9/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
   ```

   Tool sẽ:
   - Tạo private key và lưu vào keychain (account: "ed25519", service: "Sparkle")
   - Hiển thị public key (base64) - **Copy public key này!**

4. **Cập nhật Public Key trong Info.plist:**
   - Mở `sparkupdatedemo/sparkupdatedemo/Info.plist`
   - Thay giá trị `SUPublicEDKey` bằng public key mới

#### 2.4. Export Private Key cho GitHub Actions (nếu dùng CI/CD)

Nếu bạn dùng GitHub Actions, cần export private key để thêm vào Secrets:

```bash
# Lấy private key từ keychain (base64 format)
PRIVATE_KEY=$(security find-generic-password -a "ed25519" -s "Sparkle" -w)
echo "$PRIVATE_KEY"
```

**Lưu ý:** 
- Giữ key này an toàn, không commit vào git!
- Key này sẽ được thêm vào GitHub Secrets (xem phần CI/CD)

### Bước 3: Cấu hình Appcast URL trong Info.plist

Appcast URL là nơi app sẽ check update. URL này phải trỏ đến file `appcast.xml` công khai trên GitHub Pages.

#### 3.1. Xác định GitHub Pages URL

GitHub Pages URL có format:
```
https://{username}.github.io/{repository-name}/appcast.xml
```

**Ví dụ:**
- Username: `markany-inc`
- Repository: `sparkupdatedemo`
- URL: `https://markany-inc.github.io/sparkupdatedemo/appcast.xml`

#### 3.2. Cập nhật Info.plist

Mở `sparkupdatedemo/sparkupdatedemo/Info.plist` và cập nhật:

```xml
<key>SUFeedURL</key>
<string>https://markany-inc.github.io/sparkupdatedemo/appcast.xml</string>
```

**Lưu ý quan trọng:**
- URL phải là GitHub Pages URL (`.github.io`), không phải GitHub repository URL
- URL phải accessible công khai (không cần authentication)
- File `appcast.xml` sẽ được deploy lên `gh-pages` branch (xem phần GitHub Pages)

---

## 🌐 Setup GitHub Pages

GitHub Pages được dùng để host file `appcast.xml` công khai. Đây là nơi app sẽ check update.

### Bước 1: Enable GitHub Pages

1. **Vào repository trên GitHub:**
   - URL: `https://github.com/markany-inc/sparkupdatedemo` (thay bằng repo của bạn)

2. **Vào Settings:**
   - Click tab **Settings** (ở menu trên cùng)

3. **Vào phần Pages:**
   - Scroll xuống sidebar bên trái, click **Pages**

4. **Cấu hình Source:**
   - **Source**: Chọn `Deploy from a branch`
   - **Branch**: 
     - Chọn `gh-pages`
     - Folder: `/ (root)`
   - Click **Save**

5. **Chờ vài phút:**
   - GitHub Pages cần vài phút để build và deploy
   - Sau khi enable, bạn sẽ thấy message: "Your site is published at `https://markany-inc.github.io/sparkupdatedemo/`"

**Tại sao cần:** GitHub Pages cho phép host file `appcast.xml` công khai với URL cố định. App sẽ download file này để check version mới.

### Bước 2: Verify GitHub Pages hoạt động

Sau vài phút, test URL:

```bash
# Kiểm tra file có accessible không
curl https://markany-inc.github.io/sparkupdatedemo/appcast.xml
```

**Nếu thấy 404:** 
- Đợi thêm vài phút (GitHub Pages cần thời gian build)
- Kiểm tra branch `gh-pages` đã có file `appcast.xml` chưa (sẽ có sau khi deploy lần đầu)

**Nếu thấy XML content:** GitHub Pages đã hoạt động! ✅

### Bước 3: Hiểu về Flow

Khi app check update:

```
User's App
   ↓
Check SUFeedURL (GitHub Pages)
   ↓
Download appcast.xml
   ↓
Parse version, compare với current version
   ↓
Nếu có update → Download DMG từ GitHub Releases
   ↓
Verify EdDSA signature
   ↓
Install update
```

**Lưu ý:**
- `appcast.xml` được host trên GitHub Pages (URL cố định)
- DMG file được host trên GitHub Releases (URL động theo version)
- EdDSA signature đảm bảo file không bị giả mạo

---

## 📝 Quy trình release thủ công

### Bước 1: Set version cho project

Version cần được cập nhật trong Xcode project để Sparkle biết version hiện tại.

#### Cách 1: Qua Xcode UI

1. Mở Xcode project
2. Chọn project trong Navigator
3. Chọn target `sparkupdatedemo`
4. Tab **General** → **Identity** → **Version**: `0.9` (ví dụ)
5. Save

#### Cách 2: Qua project.pbxproj

Chỉnh sửa trực tiếp trong `sparkupdatedemo/sparkupdatedemo.xcodeproj/project.pbxproj`:

```
MARKETING_VERSION = 0.9;
```

**Tại sao cần:** Script sẽ đọc version từ `MARKETING_VERSION` để tạo tên file và appcast.

### Bước 2: Build, Notarize .app và .dmg

Chạy script build:

```bash
cd /Users/mac/Source-Code/sparkupdatedemo
ruby scripts/build_and_notarize.rb
```

**Script sẽ tự động:**

1. ✅ **Archive project** với `xcodebuild` - Tạo xcarchive file
2. ✅ **Export .app bundle** - Extract app từ archive
3. ✅ **Codesign .app** với Developer ID - Ký app với certificate
4. ✅ **Notarize .app bundle** - Upload → wait → staple (Apple verify app)
5. ✅ **Tạo DMG** từ `.app` - Package app vào DMG file
6. ✅ **Codesign DMG** - Ký DMG với certificate
7. ✅ **Notarize DMG** - Upload → wait → staple (Apple verify DMG)
8. ✅ **Copy DMG** vào `build/{version}/updates/` - Chuẩn bị cho Sparkle
9. ✅ **Ký EdDSA** với Sparkle `generate_appcast` - Tạo EdDSA signature

**Kết quả:** Tất cả artifacts nằm trong `build/{version}/`:
- `build/0.9/sparkupdatedemo.app` - App đã notarize
- `build/0.9/sparkupdatedemo.dmg` - DMG đã notarize
- `build/0.9/updates/sparkupdatedemo-0.9.dmg` - DMG đã ký EdDSA
- `build/0.9/updates/appcast.xml` - Appcast file

**Thời gian:** Quá trình này mất khoảng 10-20 phút (tùy thuộc vào tốc độ notarization của Apple).

### Bước 3: Sign với EdDSA key (đã tự động)

Nếu Sparkle `generate_appcast` được tìm thấy, bước này đã được thực hiện tự động ở bước 2.

**Nếu không tự động**, bạn cần chạy thủ công:

```bash
# Tìm generate_appcast trong DerivedData sau khi build
./build/0.9/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast \
  build/0.9/updates
```

**Tại sao cần:** EdDSA signature đảm bảo file DMG không bị giả mạo. App sẽ verify signature trước khi install.

### Bước 4: Upload DMG lên GitHub Releases

DMG file cần được upload lên GitHub Releases để user có thể download.

#### Option A: Sử dụng GitHub CLI (Khuyến nghị)

```bash
# Cài đặt GitHub CLI nếu chưa có
brew install gh

# Login
gh auth login

# Tạo release và upload DMG
gh release create v0.9 \
  build/0.9/updates/sparkupdatedemo-0.9.dmg \
  --title "Version 0.9" \
  --notes "Release notes here"
```

**Tại sao dùng GitHub CLI:** Nhanh và tự động, không cần mở browser.

#### Option B: Sử dụng GitHub Web UI

1. Vào repository trên GitHub
2. **Releases** → **Draft a new release**
3. Tag: `v0.9`, Title: `Version 0.9`
4. Upload file: `build/0.9/updates/sparkupdatedemo-0.9.dmg`
5. Publish release

**Lưu ý:** URL của DMG sẽ là:
```
https://github.com/markany-inc/sparkupdatedemo/releases/download/v0.9/sparkupdatedemo-0.9.dmg
```

### Bước 5: Update appcast.xml với public URL

Sau khi upload DMG, bạn cần cập nhật `appcast.xml` với URL công khai của DMG.

#### Nếu dùng GitHub Releases:

URL sẽ có dạng:
```
https://github.com/markany-inc/sparkupdatedemo/releases/download/v0.9/sparkupdatedemo-0.9.dmg
```

**Cách 1: Sử dụng script (Khuyến nghị):**

```bash
bash scripts/update_appcast_url.sh "0.9" "v0.9" "markany-inc/sparkupdatedemo"
```

Script sẽ tự động cập nhật URL trong `appcast.xml`.

**Cách 2: Chỉnh sửa thủ công:**

Mở `build/0.9/updates/appcast.xml` và cập nhật:

```xml
<enclosure 
  url="https://github.com/markany-inc/sparkupdatedemo/releases/download/v0.9/sparkupdatedemo-0.9.dmg"
  length="979783" 
  type="application/octet-stream" 
  sparkle:edSignature="..."/>
```

**Tại sao cần:** Appcast chứa thông tin về version mới và URL để download DMG. App sẽ đọc file này để biết có update không.

### Bước 6: Deploy appcast.xml lên GitHub Pages

File `appcast.xml` cần được host công khai tại URL đã cấu hình trong `Info.plist`:
```
https://markany-inc.github.io/sparkupdatedemo/appcast.xml
```

**Cách deploy:**

#### Option A: Sử dụng script (Khuyến nghị)

```bash
bash scripts/deploy_appcast.sh "0.9" "markany-inc" "sparkupdatedemo"
```

Script sẽ:
1. Checkout hoặc tạo `gh-pages` branch
2. Copy `appcast.xml` vào root
3. Commit và push lên `gh-pages` branch
4. GitHub Pages tự động update

#### Option B: Deploy thủ công

```bash
# Checkout hoặc tạo gh-pages branch
git fetch origin gh-pages:gh-pages 2>/dev/null || true
git checkout gh-pages || git checkout -b gh-pages

# Copy appcast.xml vào root
cp build/0.9/updates/appcast.xml appcast.xml

# Commit và push
git add appcast.xml
git commit -m "Update appcast.xml for version 0.9"
git push origin gh-pages

# Quay lại main branch
git checkout main
```

**Tại sao cần:** App sẽ download `appcast.xml` từ GitHub Pages để check update. File này phải accessible công khai.

### Bước 7: Verify và Test

#### 7.1. Verify appcast.xml accessible

```bash
# Kiểm tra file có accessible không
curl https://markany-inc.github.io/sparkupdatedemo/appcast.xml

# Kiểm tra content
curl https://markany-inc.github.io/sparkupdatedemo/appcast.xml | xmllint --format -
```

**Nếu thấy XML content:** ✅ GitHub Pages đã hoạt động!

#### 7.2. Test trong App

1. **Cài đặt app version cũ:**
   - Mở `build/0.9/sparkupdatedemo.dmg`
   - Kéo app vào Applications
   - Chạy app

2. **Test update flow:**
   - Trong app, click "Check for Updates" (nếu có)
   - Hoặc đợi Sparkle tự động check
   - Verify app có thể download và install update

3. **Test với version mới:**
   - Tăng version lên `0.10`
   - Lặp lại quy trình từ bước 1-6
   - Verify app có thể update từ `0.9` → `0.10`

---

## 🤖 Quy trình CI/CD tự động

GitHub Actions sẽ tự động hóa toàn bộ quy trình khi bạn publish release trên GitHub.

### Bước 1: Cấu hình GitHub Secrets

GitHub Secrets được dùng để lưu trữ thông tin nhạy cảm (credentials, keys) mà không commit vào git.

#### 1.1. Vào GitHub Repository Settings

1. Vào repository: `https://github.com/markany-inc/sparkupdatedemo`
2. Click **Settings** → **Secrets and variables** → **Actions**
3. Click **New repository secret**

#### 1.2. Thêm các Secrets sau

**Apple Developer Credentials:**

- **Name:** `APPLE_ID`
  - **Value:** `ttran@markany.com` (hoặc Apple ID của bạn)
  - **Tại sao:** Cần để authenticate với Apple khi notarize

- **Name:** `APPLE_APP_SPECIFIC_PASSWORD`
  - **Value:** `nzxe-pxge-enfj-xbyb` (app-specific password từ bước 1.1)
  - **Tại sao:** Apple yêu cầu app-specific password để notarize từ CI/CD

- **Name:** `SIGNING_IDENTIFIER`
  - **Value:** `Developer ID Application: MarkAny Inc. (9N6VX5RKP7)` (tên certificate)
  - **Tại sao:** Cần để codesign app và DMG

- **Name:** `TEAM_ID`
  - **Value:** `9N6VX5RKP7` (Team ID từ Apple Developer)
  - **Tại sao:** Cần để identify team khi notarize

**Certificate (P12 format):**

- **Name:** `CERTIFICATE_P12_DATA`
  - **Value:** Base64 encoded P12 certificate file
  - **Cách tạo:**
    ```bash
    # Export certificate từ Keychain
    security find-identity -v -p codesigning
    # Note certificate name, ví dụ: "Developer ID Application: MarkAny Inc. (9N6VX5RKP7)"
    
    # Export P12
    security export -k ~/Library/Keychains/login.keychain-db \
      -t identities -f pkcs12 -P "password" \
      -o certificate.p12 \
      "Developer ID Application: MarkAny Inc. (9N6VX5RKP7)"
    
    # Base64 encode
    base64 -i certificate.p12 -o certificate.p12.base64
    cat certificate.p12.base64  # Copy nội dung này
    ```
  - **Tại sao:** Cần để import certificate vào keychain trên CI/CD runner

- **Name:** `CERTIFICATE_PASSWORD`
  - **Value:** Password bạn dùng khi export P12 (ví dụ: `password`)
  - **Tại sao:** Cần để decrypt P12 file khi import

**Sparkle EdDSA Private Key:**

- **Name:** `SPARKLE_EDDSA_PRIVATE_KEY`
  - **Value:** Private key (base64 string) từ bước 2.4
  - **Cách lấy:**
    ```bash
    security find-generic-password -a "ed25519" -s "Sparkle" -w
    ```
  - **Tại sao:** Cần để ký DMG với EdDSA signature trên CI/CD runner

**Lưu ý:** 
- `GITHUB_TOKEN` tự động có sẵn trong GitHub Actions, không cần thêm
- Không commit secrets vào git!
- Secrets chỉ visible cho repository admins

### Bước 2: Workflow File

Workflow file đã được tạo tại `.github/workflows/release.yml`. File này sẽ:

1. Trigger khi publish release trên GitHub
2. Import certificate và EdDSA key vào keychain
3. Build và notarize app và DMG
4. Ký EdDSA cho DMG
5. Upload DMG lên GitHub Releases
6. Update và deploy `appcast.xml` lên `gh-pages` branch

**Workflow trigger:**
- Khi push tag `v*` (ví dụ: `v0.9`)
- Khi publish release (không phải draft)

### Bước 3: Trigger Release

Khi bạn muốn release version mới:

#### 3.1. Cập nhật version trong Xcode

1. Mở Xcode
2. Cập nhật **Marketing Version** (ví dụ: `0.10`)
3. Save

#### 3.2. Commit và push

```bash
git add sparkupdatedemo/sparkupdatedemo.xcodeproj/project.pbxproj
git commit -m "Bump version to 0.10"
git push
```

#### 3.3. Tạo tag

```bash
git tag v0.10
git push origin v0.10
```

**Tại sao cần tag:** Tag được dùng để identify version và trigger workflow.

#### 3.4. Tạo Release trên GitHub

1. Vào repository → **Releases** → **Draft a new release**
2. Chọn tag: `v0.10`
3. Đặt title: `Version 0.10`
4. Viết release notes
5. Click **Publish release** (không phải "Save draft")

**Lưu ý quan trọng:** 
- Workflow chỉ trigger khi **Publish release**, không trigger khi tạo draft
- Nếu bạn tạo draft, workflow sẽ không chạy

#### 3.5. GitHub Actions tự động chạy

Sau khi publish release, GitHub Actions sẽ tự động:

1. ✅ **Checkout code** - Lấy source code
2. ✅ **Setup Xcode** - Cài đặt Xcode trên runner
3. ✅ **Import Certificate** - Import Developer ID certificate vào keychain
4. ✅ **Import EdDSA Key** - Import Sparkle EdDSA private key vào keychain
5. ✅ **Extract version** - Đọc version từ tag (ví dụ: `v0.10` → `0.10`)
6. ✅ **Update MARKETING_VERSION** - Cập nhật version trong project.pbxproj
7. ✅ **Build and Notarize** - Build app, notarize, tạo DMG, notarize DMG
8. ✅ **Upload artifacts** - Lưu DMG và appcast.xml làm artifacts
9. ✅ **Create GitHub Release** - Upload DMG vào release đã tạo
10. ✅ **Update appcast.xml** - Cập nhật URL với GitHub Releases URL
11. ✅ **Deploy appcast.xml** - Deploy lên `gh-pages` branch
12. ✅ **Cleanup** - Xóa keychain tạm

**Thời gian:** Quá trình này mất khoảng 15-25 phút (tùy thuộc vào tốc độ notarization).

#### 3.6. Verify Release

Sau khi workflow hoàn thành:

1. **Kiểm tra GitHub Release:**
   - Vào **Releases** → Xem release `v0.10`
   - Verify DMG file đã được upload

2. **Kiểm tra GitHub Pages:**
   ```bash
   curl https://markany-inc.github.io/sparkupdatedemo/appcast.xml
   ```
   - Verify `appcast.xml` có URL đúng và version mới

3. **Kiểm tra Workflow Logs:**
   - Vào **Actions** → Click workflow run mới nhất
   - Verify tất cả steps đều thành công (green checkmarks)

---

## 📁 Cấu trúc thư mục build

Sau khi chạy script, cấu trúc thư mục sẽ như sau:

```
build/
└── 0.9/                          # Version folder
    ├── DerivedData/              # Xcode derived data (SwiftPM packages, etc.)
    ├── sparkupdatedemo.xcarchive # Xcode archive
    ├── sparkupdatedemo.app       # Notarized app bundle
    ├── sparkupdatedemo-app.zip   # Zip for notarization (temporary, có thể xóa)
    ├── sparkupdatedemo.dmg       # Notarized DMG
    ├── sparkupdatedemo-dmg.zip  # Zip for notarization (temporary, có thể xóa)
    └── updates/                  # Sparkle updates folder
        ├── sparkupdatedemo-0.9.dmg  # DMG với EdDSA signature (dùng để upload)
        └── appcast.xml              # Appcast file (dùng để deploy lên GitHub Pages)
```

**Lợi ích của cấu trúc này:**
- Mỗi version có thư mục riêng, dễ quản lý
- Có thể re-sign EdDSA cho version cũ nếu cần
- Không bị conflict giữa các version
- Có thể giữ lại artifacts để reference sau này

---

## 🔍 Troubleshooting

### Lỗi: "Could not resolve package dependencies"

**Nguyên nhân:** Xcode không thể clone Sparkle từ GitHub (network issue).

**Giải pháp:**
- Kiểm tra kết nối internet
- Đảm bảo GitHub không bị block
- Thử build lại trong Xcode để cache dependencies
- Kiểm tra SwiftPM có thể access GitHub không

### Lỗi: "Codesigning needs an installed Developer ID certificate"

**Nguyên nhân:** Certificate chưa được cài đặt hoặc không khớp với `SIGNING_IDENTIFIER`.

**Giải pháp:**
```bash
# Liệt kê certificates
security find-identity -v -p codesigning

# Đảm bảo có "Developer ID Application: MarkAny Inc. (9N6VX5RKP7)"
# Nếu không có, download từ Apple Developer Portal và cài vào Keychain
```

### Lỗi: "Notarization returned 'Invalid'"

**Nguyên nhân:** 
- App-specific password sai
- Team ID không khớp
- Code signing có vấn đề
- App có malware hoặc vi phạm Apple guidelines

**Giải pháp:**
- Kiểm tra lại credentials trong script hoặc GitHub Secrets
- Xem chi tiết lỗi trong `logURL` từ notarization response:
  ```bash
  xcrun notarytool log <submission-id> --apple-id <apple-id> --password <app-specific-password> --team-id <team-id>
  ```
- Đảm bảo app đã được codesign đúng trước khi notarize
- Kiểm tra app không có malware hoặc vi phạm guidelines

### Lỗi: "Sparkle generate_appcast tool not found"

**Nguyên nhân:** Sparkle chưa được build hoặc đường dẫn sai.

**Giải pháp:**
- Build project một lần trong Xcode để Sparkle được download
- Hoặc set `SPARKLE_GENERATE_APPCAST_OVERRIDE` environment variable:
  ```bash
  export SPARKLE_GENERATE_APPCAST_OVERRIDE="/path/to/generate_appcast"
  ```

### Lỗi: "Could not find MARKETING_VERSION"

**Nguyên nhân:** Version chưa được set trong Xcode project.

**Giải pháp:**
- Mở Xcode và set Marketing Version
- Hoặc thêm `CFBundleShortVersionString` vào `Info.plist`:
  ```xml
  <key>CFBundleShortVersionString</key>
  <string>0.9</string>
  ```

### Lỗi: "404 File not found" khi truy cập GitHub Pages

**Nguyên nhân:** GitHub Pages chưa được enable hoặc `appcast.xml` chưa được deploy.

**Giải pháp:**
1. Kiểm tra GitHub Pages đã được enable chưa:
   - Vào **Settings** → **Pages**
   - Verify Source: `gh-pages` branch, Folder: `/ (root)`

2. Kiểm tra `gh-pages` branch có file `appcast.xml` chưa:
   - Switch branch sang `gh-pages`
   - Verify file `appcast.xml` ở root

3. Chờ vài phút: GitHub Pages cần thời gian để build

4. Test URL:
   ```bash
   curl https://markany-inc.github.io/sparkupdatedemo/appcast.xml
   ```

### Lỗi: "Private key for account ed25519 not found" (trên CI/CD)

**Nguyên nhân:** Private key chưa được import vào keychain trên runner.

**Giải pháp:**
1. Kiểm tra secret `SPARKLE_EDDSA_PRIVATE_KEY` đã được thêm chưa
2. Kiểm tra workflow step "Import Sparkle EdDSA Private Key" có chạy không
3. Verify key format (phải là base64 string, không có line breaks)
4. Xem workflow logs để tìm lỗi chi tiết

### Lỗi: "Could not sign ... due to lack of private EdDSA key"

**Nguyên nhân:** Key không khớp hoặc format sai.

**Giải pháp:**
1. Verify private key khớp với public key trong `Info.plist`
2. Kiểm tra key format (base64, không có line breaks, spaces)
3. Test key trên máy local trước:
   ```bash
   # Export key
   PRIVATE_KEY=$(security find-generic-password -a "ed25519" -s "Sparkle" -w)
   echo "$PRIVATE_KEY" > /tmp/test_key.txt
   
   # Test với generate_appcast
   export SPARKLE_EDDSA_PRIVATE_KEY_PATH=/tmp/test_key.txt
   ./generate_appcast /path/to/updates
   ```

### Lỗi: Workflow không trigger khi publish release

**Nguyên nhân:** 
- Workflow file chưa được commit vào repository
- Trigger condition không đúng
- Release được tạo như draft thay vì publish

**Giải pháp:**
1. Kiểm tra file `.github/workflows/release.yml` đã được commit chưa
2. Verify trigger condition trong workflow:
   ```yaml
   on:
     release:
       types: [published]  # Phải là "published", không phải "created"
   ```
3. Đảm bảo bạn click **Publish release**, không phải "Save draft"

### Lỗi: "An error occurred while downloading the update"

**Nguyên nhân:** 
- File DMG chưa được upload lên GitHub Releases (404)
- EdDSA signature không khớp với file DMG thực tế
- File DMG được upload không phải là file đã được ký EdDSA
- File size trong appcast.xml không khớp với file thực tế
- Network issue hoặc GitHub rate limiting

**Giải pháp:**

1. **Kiểm tra file DMG có tồn tại trên GitHub Releases:**
   ```bash
   curl -I "https://github.com/markany-inc/sparkupdatedemo/releases/download/v0.10/sparkupdatedemo-0.10.dmg"
   ```
   - Nếu trả về 404: File chưa được upload → Upload file DMG lên GitHub Releases
   - Nếu trả về 200: File tồn tại → Kiểm tra các bước tiếp theo

2. **Kiểm tra EdDSA signature:**
   - File DMG phải là file đã được ký EdDSA (từ `build/0.10/updates/sparkupdatedemo-0.10.dmg`)
   - Không upload file DMG từ `build/0.10/sparkupdatedemo.dmg` (file này chưa được ký EdDSA)
   - Signature trong appcast.xml phải khớp với file DMG

3. **Kiểm tra file size:**
   ```bash
   # Download file và kiểm tra size
   curl -L "https://github.com/markany-inc/sparkupdatedemo/releases/download/v0.10/sparkupdatedemo-0.10.dmg" -o /tmp/test.dmg
   ls -lh /tmp/test.dmg
   ```
   - So sánh với `length` trong appcast.xml
   - Nếu không khớp: Re-generate appcast.xml với file DMG đúng

4. **Kiểm tra EdDSA signature verification:**
   - Public key trong `Info.plist` (`SUPublicEDKey`) phải khớp với private key dùng để ký
   - Nếu không khớp: Re-sign DMG với đúng key pair

5. **Kiểm tra Console logs:**
   - Mở Console app trên macOS
   - Filter: `Sparkle` hoặc tên app
   - Xem error messages chi tiết

6. **Re-generate appcast.xml:**
   ```bash
   # Nếu file DMG đã được ký EdDSA đúng
   ./generate_appcast build/0.10/updates
   # Sau đó deploy lại appcast.xml lên gh-pages
   ```

**Lưu ý quan trọng:**
- Luôn upload file DMG từ `build/{version}/updates/` (đã được ký EdDSA)
- Không upload file DMG từ `build/{version}/` (chưa được ký EdDSA)
- Đảm bảo file DMG được upload trước khi deploy appcast.xml

---

## 📚 Tài liệu tham khảo

- [Sparkle Documentation](https://sparkle-project.org/documentation/)
- [Apple Notarization Guide](https://developer.apple.com/documentation/security/notarizing_macos_software_before_distribution)
- [GitHub Actions for macOS](https://docs.github.com/en/actions/using-workflows/workflow-syntax-for-github-actions#jobsjob_idruns-on)
- [GitHub Pages Documentation](https://docs.github.com/en/pages)
- [Fastlane Documentation](https://docs.fastlane.tools/)

---

## ✅ Checklist Setup Ban Đầu

Trước khi release lần đầu, đảm bảo:

- [ ] Apple Developer Account đã được setup
- [ ] App-Specific Password đã được tạo
- [ ] Developer ID Certificate đã được cài vào Keychain
- [ ] Sparkle EdDSA key pair đã được tạo (hoặc đã có)
- [ ] Public key đã được thêm vào `Info.plist`
- [ ] Private key đã được export (nếu dùng CI/CD)
- [ ] `SUFeedURL` trong `Info.plist` đã được cập nhật với GitHub Pages URL
- [ ] GitHub Pages đã được enable
- [ ] GitHub Secrets đã được thêm (nếu dùng CI/CD)
- [ ] Workflow file `.github/workflows/release.yml` đã được commit

---

## ✅ Checklist Release

Mỗi lần release, đảm bảo:

- [ ] Version đã được cập nhật trong Xcode project
- [ ] Build và notarize thành công
- [ ] DMG đã được upload lên GitHub Releases
- [ ] `appcast.xml` đã được cập nhật với URL đúng
- [ ] `appcast.xml` đã được deploy lên `gh-pages` branch
- [ ] GitHub Pages URL accessible: `curl https://.../appcast.xml`
- [ ] Test update flow trong app

---

**Lưu ý:** Đây là tài liệu demo. Trong production, hãy:
- Bảo mật credentials (không commit vào git)
- Sử dụng GitHub Secrets cho CI/CD
- Test kỹ quy trình update trước khi release
- Backup EdDSA private key ở nơi an toàn
- Monitor GitHub Actions workflow để đảm bảo release thành công

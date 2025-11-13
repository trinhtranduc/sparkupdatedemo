# 📦 Quy trình Release: PKG cho Initial Install, DMG cho Updates

Tài liệu này mô tả quy trình release với:
- **Initial Install**: User download `.pkg` file từ trang download của bạn
- **Auto Updates**: App tự động update từ GitHub Releases qua Sparkle (`.dmg` file)

---

## 🎯 Tổng quan

### Quy trình hoạt động

1. **User lần đầu cài đặt:**
   - Download `.pkg` từ trang download của bạn
   - Cài đặt app (cần quyền admin)
   - App được embed với Sparkle framework

2. **User update tự động:**
   - App check `appcast.xml` từ GitHub
   - Nếu có version mới, download `.dmg` từ GitHub Releases
   - Sparkle tự động install update (không cần quyền admin)

### Tại sao dùng cách này?

- ✅ `.pkg` cho initial install: Quen thuộc với user, có thể cài vào `/Applications` tự động
- ✅ `.dmg` cho updates: Không cần quyền admin, Sparkle tự động handle
- ✅ EdDSA signing: Đảm bảo security cho cả hai loại file

---

## 🔧 Yêu cầu

### Bắt buộc

- EdDSA key pair (đã có trong `Info.plist`)
- Script build `.dmg` (đã có: `scripts/build_and_notarize.rb`)
- Script build và ký `.pkg` (cần tạo)

### EdDSA Key

Public key đã được cấu hình trong `Info.plist`:
```xml
<key>SUPublicEDKey</key>
<string>rRvDXHmg7LCyIeVOXnB9hQF00SkG5Ni79yPBGjxEVvM=</string>
```

Private key tương ứng cần được lưu an toàn để ký cả `.pkg` và `.dmg`.

---

## 📝 Quy trình Release

### Bước 1: Set Version

Cập nhật **Marketing Version** trong Xcode:
- Mở Xcode → Project Settings → General → Version
- Hoặc chỉnh trong `project.pbxproj`: `MARKETING_VERSION = 0.10;`

### Bước 2: Build và Notarize (CI/CD hoặc Manual)

#### Option A: Sử dụng CI/CD (Khuyến nghị)

1. **Commit version change:**
   ```bash
   git add sparkupdatedemo/sparkupdatedemo.xcodeproj/project.pbxproj
   git commit -m "Bump version to 0.10"
   git push
   ```

2. **Tạo tag (nếu chưa có):**
   ```bash
   git tag v0.10
   git push origin v0.10
   ```

3. **Tạo Release trên GitHub:**
   - Vào **Releases** → **Draft a new release**
   - Chọn tag: `v0.10`
   - Click **Publish release**
   - GitHub Actions sẽ tự động build `.dmg`, ký EdDSA, và upload lên release

#### Option B: Build Manual

```bash
ruby scripts/build_and_notarize.rb
```

Kết quả:
- `build/0.10/sparkupdatedemo.app` - App đã notarize
- `build/0.10/sparkupdatedemo.dmg` - DMG đã notarize và ký EdDSA
- `build/0.10/updates/appcast.xml` - Appcast file

### Bước 3: Tạo và Ký PKG cho Initial Install

#### 3.1. Tạo PKG từ .app

```bash
# Sử dụng pkgbuild
pkgbuild --root build/0.10/sparkupdatedemo.app \
  --identifier com.trinhtran.sparkupdatedemo \
  --install-location /Applications \
  --version 0.10 \
  build/0.10/sparkupdatedemo-0.10.pkg
```

Hoặc sử dụng `productbuild` cho installer phức tạp hơn:

```bash
# Tạo distribution.xml (xem phần dưới)
productbuild --distribution distribution.xml \
  --package-path build/0.10 \
  --resources Resources \
  build/0.10/sparkupdatedemo-0.10.pkg
```

#### 3.2. Ký PKG với Developer ID

```bash
productsign --sign "Developer ID Installer: MarkAny Inc. (9N6VX5RKP7)" \
  build/0.10/sparkupdatedemo-0.10.pkg \
  build/0.10/sparkupdatedemo-0.10-signed.pkg
```

#### 3.3. Notarize PKG

```bash
# Zip PKG
ditto -c -k build/0.10/sparkupdatedemo-0.10-signed.pkg \
  build/0.10/sparkupdatedemo-0.10-signed.pkg.zip

# Submit notarization
xcrun notarytool submit \
  build/0.10/sparkupdatedemo-0.10-signed.pkg.zip \
  --apple-id ttran@markany.com \
  --team-id 9N6VX5RKP7 \
  --password nzxe-pxge-enfj-xbyb \
  --wait

# Staple
xcrun stapler staple build/0.10/sparkupdatedemo-0.10-signed.pkg
```

#### 3.4. Ký EdDSA cho PKG (Quan trọng!)

```bash
# Tìm Sparkle sign_update tool
SIGN_UPDATE="./build/0.10/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update"

# Ký PKG với EdDSA
$SIGN_UPDATE build/0.10/sparkupdatedemo-0.10-signed.pkg
```

**Lưu ý:** 
- EdDSA key phải khớp với public key trong `Info.plist`
- Nếu không ký EdDSA, Sparkle sẽ không trust updates từ `.dmg`

### Bước 4: Upload Files

#### 4.1. Upload PKG lên trang download của bạn

Upload `sparkupdatedemo-0.10-signed.pkg` lên trang download của bạn.

#### 4.2. DMG đã được upload tự động (nếu dùng CI/CD)

Nếu dùng CI/CD, DMG đã được upload lên GitHub Releases tự động.

Nếu build manual, upload DMG lên GitHub Releases:
```bash
gh release upload v0.10 \
  build/0.10/updates/sparkupdatedemo-0.10.dmg \
  --clobber
```

### Bước 5: Verify Appcast.xml

Kiểm tra `appcast.xml` đã được deploy lên `gh-pages`:
- URL: `https://github.com/trinhtranduc/sparkupdatedemo/appcast.xml`
- Đảm bảo URL trong `appcast.xml` trỏ đến GitHub Releases:
  ```xml
  <enclosure 
    url="https://github.com/trinhtranduc/sparkupdatedemo/releases/download/v0.10/sparkupdatedemo-0.10.dmg"
    .../>
  ```

---

## 🔐 Security Checklist

Trước khi release, đảm bảo:

- [ ] `.pkg` đã được ký với Developer ID Installer certificate
- [ ] `.pkg` đã được notarize
- [ ] `.pkg` đã được ký EdDSA (quan trọng!)
- [ ] `.dmg` đã được ký với Developer ID Application certificate
- [ ] `.dmg` đã được notarize
- [ ] `.dmg` đã được ký EdDSA
- [ ] Public key trong `Info.plist` khớp với private key dùng để ký
- [ ] `appcast.xml` có URL đúng và accessible
- [ ] Version format nhất quán giữa `.pkg` và `.dmg`

---

## 🛠️ Script Helper (Tùy chọn)

Bạn có thể tạo script `scripts/build_pkg.rb` để tự động hóa bước 3:

```ruby
#!/usr/bin/env ruby
# Script để build, sign, notarize, và ký EdDSA cho PKG

require "fileutils"
require "open3"

# ... (implementation)
```

---

## 📋 Distribution.xml Template

Nếu dùng `productbuild`, tạo file `distribution.xml`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="1">
    <title>Sparkle Update Demo</title>
    <organization>com.trinhtran</organization>
    <domains enable_localSystem="true"/>
    <options customize="never" require-scripts="false" rootVolumeOnly="true"/>
    <pkg-ref id="com.trinhtran.sparkupdatedemo"/>
    <choices-outline>
        <line choice="com.trinhtran.sparkupdatedemo"/>
    </choices-outline>
    <choice id="com.trinhtran.sparkupdatedemo" visible="false">
        <pkg-ref id="com.trinhtran.sparkupdatedemo"/>
    </choice>
    <pkg-ref id="com.trinhtran.sparkupdatedemo" version="0.10" onConclusion="none">sparkupdatedemo-0.10.pkg</pkg-ref>
</installer-gui-script>
```

---

## 🧪 Testing

### Test Initial Install

1. Download `.pkg` từ trang download
2. Cài đặt app
3. Verify app chạy được
4. Check Sparkle framework đã được embed

### Test Auto Update

1. Tăng version lên (ví dụ: 0.11)
2. Build và release `.dmg` mới
3. Update `appcast.xml`
4. Mở app version 0.10
5. App sẽ tự động check và prompt update
6. Verify update thành công

---

## ❓ FAQ

### Q: Tại sao cần ký EdDSA cho PKG?

**A:** Sparkle sử dụng EdDSA signature để verify updates. Nếu initial install (`.pkg`) không có EdDSA signature, Sparkle có thể không trust updates từ `.dmg`.

### Q: Có thể dùng `.dmg` cho cả initial và updates không?

**A:** Có! Đơn giản hơn và ít lỗi hơn. Nhưng nếu bạn muốn dùng `.pkg` cho initial install, quy trình này vẫn hoạt động tốt.

### Q: PKG và DMG có cần cùng version không?

**A:** Không nhất thiết, nhưng nên giữ nhất quán để tránh confusion. Version trong PKG nên <= version trong DMG đầu tiên.

### Q: Làm sao biết EdDSA key đã khớp?

**A:** 
- Public key trong `Info.plist`: `rRvDXHmg7LCyIeVOXnB9hQF00SkG5Ni79yPBGjxEVvM=`
- Private key dùng để ký phải là cặp của public key này
- Test: Ký một file và verify với public key

---

## 📚 Tài liệu tham khảo

- [Sparkle Documentation](https://sparkle-project.org/documentation/)
- [Apple Code Signing Guide](https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/)
- [PKG Build Guide](https://developer.apple.com/library/archive/documentation/DeveloperTools/Conceptual/SoftwareDistribution/)

---

## 🚀 Next Steps

1. ✅ Tạo script `build_pkg.rb` để tự động hóa
2. ✅ Test quy trình với version 0.10
3. ✅ Setup trang download để host PKG files
4. ✅ Monitor Sparkle updates trong production

---

**Lưu ý:** Đây là quy trình phức tạp. Nếu có thể, nên cân nhắc dùng `.dmg` cho cả initial install và updates để đơn giản hóa quy trình.


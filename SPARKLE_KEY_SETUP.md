# 🔐 Hướng dẫn Setup Sparkle EdDSA Private Key cho GitHub Actions

Tài liệu này hướng dẫn cách export Sparkle EdDSA private key và thêm vào GitHub Secrets để GitHub Actions có thể ký DMG files.

---

## 🎯 Vấn đề

Sparkle cần EdDSA private key để ký các file DMG. Trên GitHub Actions runner, keychain không có sẵn private key này, nên cần:

1. Export private key từ máy Mac của bạn (hoặc tạo mới nếu chưa có)
2. Thêm vào GitHub Secrets
3. Workflow sẽ tự động import vào keychain trên runner

---

## 📝 Bước 1: Kiểm tra EdDSA Key hiện tại

### Public Key (đã có trong `Info.plist`):
```xml
<key>SUPublicEDKey</key>
<string>rRvDXHmg7LCyIeVOXnB9hQF00SkG5Ni79yPBGjxEVvM=</string>
```

### Kiểm tra Private Key trong Keychain:

```bash
# Kiểm tra xem private key có trong keychain không
security find-generic-password -a "ed25519" -s "Sparkle" 2>&1
```

**Nếu có output:** Private key đã có trong keychain → Chuyển sang Bước 2

**Nếu không có:** Cần tạo mới key pair → Xem Bước 1.1

---

## 📝 Bước 1.1: Tạo EdDSA Key Pair mới (nếu chưa có)

Nếu bạn chưa có private key, cần tạo mới. **Lưu ý:** Nếu tạo mới, bạn cần cập nhật public key trong `Info.plist`!

### 1.1.1. Tìm Sparkle generate_keys tool:

```bash
# Tìm tool generate_keys (thường ở trong DerivedData sau khi build)
find . -name "generate_keys" -type f 2>/dev/null
```

Hoặc build project một lần để có Sparkle artifacts:
```bash
xcodebuild -project sparkupdatedemo/sparkupdatedemo.xcodeproj -scheme sparkupdatedemo -configuration Release
```

### 1.1.2. Chạy generate_keys:

```bash
# Ví dụ: nếu tool ở đây
./build/0.9/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
```

Tool này sẽ:
- Tạo private key và lưu vào keychain (account: "ed25519", service: "Sparkle")
- Hiển thị public key (base64) - **Copy public key này!**

### 1.1.3. Cập nhật Public Key trong Info.plist:

Nếu bạn tạo key mới, cần cập nhật `SUPublicEDKey` trong `Info.plist` với public key mới.

---

## 📝 Bước 2: Export Private Key từ Keychain

Có 2 cách để export private key:

### Cách 1: Export từ Keychain (Khuyến nghị)

Sparkle lưu private key trong keychain với:
- **Service:** `Sparkle`
- **Account:** `ed25519`

**Lưu ý:** Keychain không cho phép export trực tiếp generic password. Chúng ta cần dùng cách khác.

### Cách 2: Sử dụng Sparkle tool để export

Nếu bạn đã có Sparkle tool, có thể export key:

```bash
# Tìm Sparkle binary
SPARKLE_BIN="./build/0.9/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin"

# Export private key (nếu tool hỗ trợ)
# Thường Sparkle không có tool export, nên cần cách khác
```

### Cách 3: Tạo lại key và lưu vào file (Nếu cần)

Nếu bạn cần tạo lại key và lưu vào file để export:

1. **Tạo key mới và lưu vào file:**
   ```bash
   # Tạo thư mục tạm
   mkdir -p ~/sparkle_keys
   cd ~/sparkle_keys
   
   # Chạy generate_keys (sẽ lưu vào keychain)
   /path/to/generate_keys
   
   # Export từ keychain (nếu có tool)
   # Hoặc tạo script để extract
   ```

2. **Extract private key từ keychain:**
   ```bash
   # Lấy password từ keychain
   security find-generic-password -a "ed25519" -s "Sparkle" -w
   ```
   
   Output này là private key (base64 format).

---

## 📝 Bước 3: Lấy Private Key từ Keychain

### 3.1. Extract Private Key:

```bash
# Lấy private key từ keychain (base64 format)
PRIVATE_KEY=$(security find-generic-password -a "ed25519" -s "Sparkle" -w)

# Kiểm tra key
echo "$PRIVATE_KEY"
```

**Lưu ý:** 
- Output này là private key ở dạng base64
- Đây chính là giá trị cần thêm vào GitHub Secrets
- Giữ key này an toàn, không commit vào git!

### 3.2. Verify Private Key khớp với Public Key:

Để đảm bảo private key khớp với public key trong `Info.plist`, bạn có thể:

1. **Test với generate_appcast:**
   ```bash
   # Tạo file tạm chứa private key
   echo "$PRIVATE_KEY" > /tmp/ed25519_private_key.txt
   
   # Test ký DMG (nếu có)
   export SPARKLE_EDDSA_PRIVATE_KEY_PATH=/tmp/ed25519_private_key.txt
   ./generate_appcast /path/to/updates
   ```

2. **Hoặc đơn giản:** Nếu key đã hoạt động trên máy local, thì đúng rồi.

---

## 📝 Bước 4: Thêm vào GitHub Secrets

### 4.1. Vào GitHub Repository Settings:

1. Mở repository: `https://github.com/markany-inc/sparkupdatedemo`
2. Click **Settings** → **Secrets and variables** → **Actions**
3. Click **New repository secret**

### 4.2. Thêm Secret `SPARKLE_EDDSA_PRIVATE_KEY`:

- **Name:** `SPARKLE_EDDSA_PRIVATE_KEY`
- **Value:** Paste giá trị private key (base64 string) từ Bước 3.1
  - Ví dụ: `rRvDXHmg7LCyIeVOXnB9hQF00SkG5Ni79yPBGjxEVvM=...` (chuỗi base64 dài)
- Click **Add secret**

**Lưu ý:**
- Tên secret: `SPARKLE_EDDSA_PRIVATE_KEY` (không phải `SPARKLE_EDDSA_PRIVATE_KEY_PATH`)
- Value là nội dung key (base64), không phải đường dẫn file
- Giữ key này bí mật, không chia sẻ!

---

## 📝 Bước 5: Cập nhật Workflow

Workflow đã được cập nhật để import EdDSA key vào keychain. Xem file `.github/workflows/release.yml`:

```yaml
- name: Import Sparkle EdDSA Private Key
  env:
    SPARKLE_EDDSA_PRIVATE_KEY: ${{ secrets.SPARKLE_EDDSA_PRIVATE_KEY }}
  run: |
    # Import private key vào keychain
    # Sparkle sẽ tự động tìm key trong keychain với account "ed25519"
    ...
```

---

## ✅ Verify Setup

Sau khi thêm secret, workflow sẽ:

1. Import EdDSA private key vào keychain trên runner
2. Sparkle `generate_appcast` sẽ tìm thấy key
3. DMG sẽ được ký với EdDSA signature
4. `appcast.xml` sẽ chứa EdDSA signature

---

## 🔒 Security Best Practices

1. ✅ **Không commit private key vào git**
2. ✅ **Chỉ thêm vào GitHub Secrets**
3. ✅ **Giữ private key an toàn trên máy local**
4. ✅ **Không chia sẻ private key**
5. ✅ **Rotate key nếu bị lộ**

---

## 🆘 Troubleshooting

### Lỗi: "Private key for account ed25519 not found"

**Nguyên nhân:** Private key chưa được import vào keychain trên runner.

**Giải pháp:**
1. Kiểm tra secret `SPARKLE_EDDSA_PRIVATE_KEY` đã được thêm chưa
2. Kiểm tra workflow step "Import Sparkle EdDSA Private Key" có chạy không
3. Verify key format (phải là base64 string)

### Lỗi: "Could not sign ... due to lack of private EdDSA key"

**Nguyên nhân:** Key không khớp hoặc format sai.

**Giải pháp:**
1. Verify private key khớp với public key trong `Info.plist`
2. Kiểm tra key format (base64, không có line breaks)
3. Test key trên máy local trước

---

## 📚 Tài liệu tham khảo

- [Sparkle Documentation - EdDSA Signing](https://sparkle-project.org/documentation/eddsa-signing/)
- [Sparkle generate_appcast Tool](https://sparkle-project.org/documentation/publishing/)


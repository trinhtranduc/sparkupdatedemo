# 🔐 Giải thích về Sparkle EdDSA Private Key

Tài liệu này giải thích chi tiết về EdDSA private key của Sparkle: khi nào được tạo, khi nào được sử dụng, và cách verify.

---

## 📋 Tổng quan

### EdDSA Key Pair

Sparkle sử dụng **EdDSA (Ed25519)** key pair để:
- **Public Key**: Được embed trong app (`Info.plist` → `SUPublicEDKey`) để verify updates
- **Private Key**: Được dùng để ký DMG files khi tạo `appcast.xml`

### Key trong Keychain Access

Khi bạn mở Keychain Access và tìm "Sparkle", bạn sẽ thấy:
- **Name**: "Private key for signing Sparkle updates"
- **Account**: `ed25519`
- **Where/Service**: `https://sparkle-project.org` (hoặc `Sparkle`)
- **Kind**: `private key`

---

## 🕐 Khi nào EdDSA Key được tạo?

### 1. Lần đầu setup Sparkle

EdDSA key được tạo khi bạn:

**Cách 1: Chạy Sparkle `generate_keys` tool**
```bash
# Tìm tool (sau khi build project)
find . -name "generate_keys" -type f

# Chạy tool
./build/0.9/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
```

Tool này sẽ:
- Tạo EdDSA key pair (private + public)
- Lưu **private key** vào macOS Keychain với:
  - Account: `ed25519`
  - Service: `https://sparkle-project.org` hoặc `Sparkle`
- Hiển thị **public key** (base64) - bạn cần copy và thêm vào `Info.plist`

**Cách 2: Sparkle tự động tạo khi cần**

Một số trường hợp Sparkle có thể tự động tạo key khi:
- Lần đầu chạy `generate_appcast` và không tìm thấy key trong keychain
- Hoặc khi setup Sparkle framework lần đầu

### 2. Thời điểm tạo key của bạn

Từ Keychain Access, bạn thấy key được **Modified: "Yesterday, 17:15"**, nghĩa là:
- Key đã được tạo hoặc cập nhật vào hôm qua lúc 17:15
- Có thể là lần đầu bạn setup Sparkle hoặc chạy `generate_keys`

---

## 🔑 Khi nào EdDSA Private Key được sử dụng?

### 1. Khi tạo `appcast.xml`

Private key được dùng khi chạy `generate_appcast`:

```bash
./generate_appcast /path/to/updates
```

Quá trình:
1. `generate_appcast` tìm private key trong keychain (account: `ed25519`)
2. Ký DMG file với EdDSA signature
3. Tạo `appcast.xml` với EdDSA signature embedded

### 2. Trong CI/CD (GitHub Actions)

Trên GitHub Actions runner:
- Keychain không có sẵn private key
- Cần import private key vào keychain trước khi chạy `generate_appcast`
- Workflow sẽ tự động import từ GitHub Secrets

### 3. Khi user update app

**KHÔNG** dùng private key! Chỉ dùng public key:
- App đọc `SUPublicEDKey` từ `Info.plist`
- Verify EdDSA signature trong `appcast.xml`
- Đảm bảo update file (DMG) chưa bị modify

---

## ✅ Verify Key có đúng không?

### 1. Kiểm tra Public Key trong Info.plist

```xml
<key>SUPublicEDKey</key>
<string>rRvDXHmg7LCyIeVOXnB9hQF00SkG5Ni79yPBGjxEVvM=</string>
```

### 2. Kiểm tra Private Key trong Keychain

```bash
# Thử với service name khác nhau
security find-generic-password -a "ed25519" -s "Sparkle" -w
security find-generic-password -a "ed25519" -s "https://sparkle-project.org" -w
```

### 3. Test ký DMG

```bash
# Tạo test DMG
# Chạy generate_appcast
./generate_appcast /path/to/test/updates

# Nếu thành công → Key đúng
# Nếu lỗi "Private key not found" → Key không khớp hoặc không có
```

### 4. Verify EdDSA Signature trong appcast.xml

Sau khi tạo `appcast.xml`, kiểm tra có EdDSA signature:

```xml
<enclosure 
  url="..."
  edSignature="..."  <!-- EdDSA signature -->
  .../>
```

---

## 🔄 Quy trình hoàn chỉnh

### Setup lần đầu:

1. **Tạo key pair:**
   ```bash
   ./generate_keys
   ```

2. **Copy public key** và thêm vào `Info.plist`:
   ```xml
   <key>SUPublicEDKey</key>
   <string>PUBLIC_KEY_HERE</string>
   ```

3. **Private key** tự động lưu vào keychain

### Release mỗi version:

1. **Build app và tạo DMG**
2. **Ký DMG với EdDSA** (dùng private key):
   ```bash
   ./generate_appcast /path/to/updates
   ```
3. **Upload DMG** lên GitHub Releases
4. **Deploy appcast.xml** lên GitHub Pages

### User update:

1. **App check** `appcast.xml` từ GitHub Pages
2. **Verify EdDSA signature** (dùng public key từ `Info.plist`)
3. **Download và install** DMG nếu signature hợp lệ

---

## 🎯 Trả lời câu hỏi của bạn

### 1. Key có đúng không?

**Có!** Key trong Keychain Access của bạn:
- ✅ Name: "Private key for signing Sparkle updates" → Đúng
- ✅ Account: `ed25519` → Đúng
- ✅ Where: `https://sparkle-project.org` → Đúng
- ✅ Modified: "Yesterday, 17:15" → Key đã được tạo/cập nhật

**Cần verify:** Private key này có khớp với public key trong `Info.plist` không?

### 2. Khi nào dùng EdDSA Private Key?

**Chỉ dùng khi:**
- ✅ Ký DMG files (khi chạy `generate_appcast`)
- ✅ Tạo `appcast.xml` với EdDSA signature
- ✅ Trong CI/CD để sign updates

**KHÔNG dùng khi:**
- ❌ User download và install app
- ❌ App verify updates (dùng public key)
- ❌ Bất kỳ lúc nào khác

### 3. Key sinh ra từ khi nào?

**Key được tạo:**
- **Lần đầu:** Khi bạn chạy `generate_keys` tool
- **Thời điểm:** "Yesterday, 17:15" (theo Keychain Access)
- **Cách tạo:** Sparkle `generate_keys` tool tạo EdDSA key pair và lưu vào keychain

**Lưu ý:**
- Key chỉ được tạo **1 lần** (trừ khi bạn tạo mới)
- Nếu tạo key mới → Cần cập nhật public key trong `Info.plist`
- Private key phải khớp với public key trong `Info.plist`

---

## 📝 Export Private Key cho GitHub Secrets

Để export private key từ keychain:

```bash
# Thử với service name khác nhau
PRIVATE_KEY=$(security find-generic-password -a "ed25519" -s "https://sparkle-project.org" -w 2>&1)

# Hoặc tìm tất cả key với account "ed25519"
security dump-keychain login.keychain | grep -A 5 "ed25519"
```

Sau đó thêm vào GitHub Secrets:
- **Name:** `SPARKLE_EDDSA_PRIVATE_KEY`
- **Value:** Private key (base64 string)

---

## 🔒 Security Notes

1. ✅ **Private key chỉ dùng để ký** - Không dùng để verify
2. ✅ **Public key embed trong app** - User có thể thấy
3. ✅ **Private key phải bí mật** - Không commit vào git
4. ✅ **Một key pair cho một app** - Không dùng chung key


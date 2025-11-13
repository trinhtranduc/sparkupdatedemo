# 🔐 Hướng dẫn Setup Certificate cho GitHub Actions

Tài liệu này hướng dẫn cách export Developer ID certificate và thêm vào GitHub Secrets để GitHub Actions có thể build và sign app.

---

## 🎯 Vấn đề

GitHub Actions runner không có Developer ID certificate mặc định. Để build và sign app trên CI/CD, bạn cần:

1. Export certificate từ máy Mac của bạn
2. Thêm vào GitHub Secrets
3. Workflow sẽ tự động import vào keychain trên runner

---

## 📝 Bước 1: Export Certificate từ Keychain

### Trên máy Mac của bạn:

1. **Mở Keychain Access:**
   ```bash
   open /Applications/Utilities/Keychain\ Access.app
   ```

2. **Tìm certificate:**
   - Chọn **"login"** keychain (hoặc "System")
   - Tìm certificate: **"Developer ID Application: MarkAny Inc. (9N6VX5RKP7)"**
   - Hoặc search: `Developer ID Application`

3. **Export certificate:**
   - Right-click certificate → **Export "Developer ID Application..."**
   - Format: **Personal Information Exchange (.p12)**
   - Đặt tên: `certificate.p12`
   - **Quan trọng:** Đặt password khi export (nhớ password này!)

4. **Verify file đã được tạo:**
   ```bash
   ls -lh ~/Desktop/certificate.p12
   ```

---

## 📝 Bước 2: Convert Certificate sang Base64

Certificate cần được encode base64 để lưu vào GitHub Secrets:

```bash
# Convert certificate.p12 sang base64
base64 -i ~/Desktop/certificate.p12 -o certificate_base64.txt

# Xem nội dung (copy toàn bộ)
cat certificate_base64.txt
```

**Lưu ý:** 
- Copy toàn bộ nội dung (một dòng dài)
- Không có line breaks
- Giữ file này an toàn

---

## 📝 Bước 3: Thêm vào GitHub Secrets

1. **Vào GitHub repository:**
   - Settings → Secrets and variables → Actions

2. **Thêm secret `CERTIFICATE_P12_DATA`:**
   - Name: `CERTIFICATE_P12_DATA`
   - Value: Paste toàn bộ nội dung từ `certificate_base64.txt`
   - Click **Add secret**

3. **Thêm secret `CERTIFICATE_PASSWORD`:**
   - Name: `CERTIFICATE_PASSWORD`
   - Value: Password bạn đã đặt khi export certificate
   - Click **Add secret**

---

## 🔍 Verify Certificate

Sau khi thêm secrets, workflow sẽ tự động:

1. Decode certificate từ base64
2. Tạo keychain mới trên runner
3. Import certificate vào keychain
4. Verify certificate đã được import

Bạn có thể xem logs trong workflow run để verify:
```
security find-identity -v -p codesigning build.keychain
```

Output sẽ hiển thị:
```
1) ABC123... "Developer ID Application: MarkAny Inc. (9N6VX5RKP7)"
```

---

## ⚠️ Lưu ý bảo mật

1. **Không commit certificate vào git:**
   - Certificate file (`.p12`) phải được giữ bí mật
   - Chỉ lưu trong GitHub Secrets

2. **Rotate certificate định kỳ:**
   - Apple khuyến nghị rotate certificate mỗi năm
   - Khi rotate, cập nhật lại GitHub Secrets

3. **Backup certificate:**
   - Lưu certificate ở nơi an toàn (encrypted)
   - Có thể cần để restore sau này

---

## 🧪 Test

Sau khi setup, test bằng cách:

1. **Trigger workflow:**
   - Push tag mới hoặc publish release
   - Xem workflow run trong Actions tab

2. **Kiểm tra logs:**
   - Step "Import Developer ID Certificate" phải thành công
   - Không có lỗi "No certificate found"

3. **Verify build:**
   - Build step phải thành công
   - App phải được codesign đúng

---

## 🔧 Troubleshooting

### Lỗi: "No certificate found"

**Nguyên nhân:**
- Certificate chưa được import vào keychain
- Certificate không khớp với `SIGNING_IDENTIFIER`

**Giải pháp:**
- Kiểm tra `CERTIFICATE_P12_DATA` có đúng không
- Kiểm tra `CERTIFICATE_PASSWORD` có đúng không
- Verify certificate name trong logs

### Lỗi: "Certificate expired"

**Nguyên nhân:**
- Certificate đã hết hạn

**Giải pháp:**
- Tạo certificate mới từ Apple Developer Portal
- Export và thêm lại vào GitHub Secrets

### Lỗi: "Invalid password"

**Nguyên nhân:**
- Password khi export không khớp với `CERTIFICATE_PASSWORD`

**Giải pháp:**
- Export lại certificate với password mới
- Cập nhật `CERTIFICATE_PASSWORD` trong GitHub Secrets

---

## 📚 Tài liệu tham khảo

- [Apple Code Signing Guide](https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/)
- [GitHub Actions Secrets](https://docs.github.com/en/actions/security-guides/encrypted-secrets)
- [Export Certificate from Keychain](https://developer.apple.com/help/account/manage-certificates/export-your-signing-certificate/)

---

## ✅ Checklist

Trước khi chạy workflow, đảm bảo:

- [ ] Certificate đã được export từ Keychain Access
- [ ] Certificate đã được convert sang base64
- [ ] `CERTIFICATE_P12_DATA` đã được thêm vào GitHub Secrets
- [ ] `CERTIFICATE_PASSWORD` đã được thêm vào GitHub Secrets
- [ ] Certificate name khớp với `SIGNING_IDENTIFIER` trong workflow
- [ ] Certificate chưa hết hạn

---

**Lưu ý:** Certificate là thông tin nhạy cảm. Không chia sẻ hoặc commit vào git. Chỉ lưu trong GitHub Secrets.


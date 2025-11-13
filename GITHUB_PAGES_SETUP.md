# 🌐 GitHub Pages Setup cho Sparkle Appcast

Tài liệu này giải thích vai trò của GitHub Pages trong quy trình Sparkle auto-update.

---

## 🎯 Vai trò của GitHub Pages

### GitHub Pages là gì?

GitHub Pages là dịch vụ hosting tĩnh miễn phí của GitHub, cho phép bạn host website hoặc files công khai từ repository.

### Vai trò trong Sparkle Process

GitHub Pages được dùng để **host file `appcast.xml` công khai**:

1. **App check update:**
   - App đọc `SUFeedURL` từ `Info.plist`
   - URL này trỏ đến `appcast.xml` trên GitHub Pages
   - App download `appcast.xml` để check version mới

2. **Appcast.xml chứa gì:**
   - Version mới nhất
   - URL của DMG file trên GitHub Releases
   - EdDSA signature để verify file
   - Release notes, minimum system version, etc.

3. **Flow hoàn chỉnh:**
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

---

## 📍 URL Structure

### GitHub Pages URL Format

```
https://{username}.github.io/{repository-name}/appcast.xml
```

**Ví dụ:**
- Username: `trinhtranduc`
- Repository: `sparkupdatedemo`
- URL: `https://trinhtranduc.github.io/sparkupdatedemo/appcast.xml`

### Cấu hình trong Info.plist

```xml
<key>SUFeedURL</key>
<string>https://trinhtranduc.github.io/sparkupdatedemo/appcast.xml</string>
```

**⚠️ Lưu ý:**
- URL phải là GitHub Pages URL (`.github.io`), không phải GitHub repository URL
- File `appcast.xml` phải nằm ở root của `gh-pages` branch
- URL phải accessible công khai (không cần authentication)

---

## 🔧 Setup GitHub Pages

### Bước 1: Enable GitHub Pages

1. Vào repository trên GitHub
2. **Settings** → **Pages**
3. **Source**: Chọn `gh-pages` branch
4. **Folder**: `/ (root)`
5. Click **Save**

### Bước 2: Workflow tự động deploy

Workflow đã được cấu hình để tự động deploy `appcast.xml` lên `gh-pages` branch:

```yaml
- name: Deploy appcast.xml to gh-pages
  run: |
    # Clone gh-pages branch
    git fetch origin gh-pages:gh-pages || true
    git checkout gh-pages || git checkout -b gh-pages
    
    # Copy appcast.xml vào root
    cp "$APPCAST_FILE" appcast.xml
    
    # Commit và push
    git add appcast.xml
    git commit -m "Update appcast.xml for version $VERSION"
    git push origin gh-pages
```

**Khi nào deploy?**
- Mỗi khi publish release trên GitHub
- Workflow tự động chạy và deploy `appcast.xml` mới

### Bước 3: Verify

Sau khi deploy, kiểm tra:
- URL: `https://trinhtranduc.github.io/sparkupdatedemo/appcast.xml`
- File phải accessible và hiển thị nội dung XML

---

## 📁 Cấu trúc gh-pages Branch

```
gh-pages/
└── appcast.xml    # File appcast chính
```

**Lưu ý:**
- Chỉ cần file `appcast.xml` ở root
- Không cần file khác (nhưng có thể thêm nếu muốn)
- Workflow tự động tạo branch nếu chưa có

---

## 🔄 Quy trình hoàn chỉnh

### Khi publish release mới:

1. **User publish release trên GitHub**
   - Tag: `v0.10`
   - Title: `Version 0.10`

2. **GitHub Actions workflow trigger:**
   - Build và notarize `.app` và `.dmg`
   - Ký EdDSA cho `.dmg`
   - Upload `.dmg` lên GitHub Releases
   - Update `appcast.xml` với URL mới
   - Deploy `appcast.xml` lên `gh-pages` branch

3. **GitHub Pages tự động update:**
   - File `appcast.xml` mới được serve tại URL
   - Thường mất vài giây đến vài phút để update

4. **User's app check update:**
   - App download `appcast.xml` từ GitHub Pages
   - So sánh version
   - Nếu có update → Download `.dmg` từ GitHub Releases

---

## 🧪 Testing

### Test GitHub Pages URL

```bash
# Kiểm tra file có accessible không
curl https://trinhtranduc.github.io/sparkupdatedemo/appcast.xml

# Kiểm tra content
curl https://trinhtranduc.github.io/sparkupdatedemo/appcast.xml | xmllint --format -
```

### Test trong App

1. Build app với `SUFeedURL` trỏ đến GitHub Pages
2. Cài đặt app
3. Mở app và check update
4. Verify app có thể download `appcast.xml` thành công

---

## ❓ FAQ

### Q: Tại sao không dùng GitHub Releases để host appcast.xml?

**A:** 
- GitHub Releases không có URL trực tiếp đến file
- GitHub Pages cho phép URL cố định và dễ nhớ
- GitHub Pages phù hợp cho static content như XML

### Q: Có thể dùng custom domain không?

**A:** Có! Bạn có thể:
1. Setup custom domain trong GitHub Pages settings
2. Update `SUFeedURL` trong `Info.plist` với custom domain
3. Ví dụ: `https://updates.yourdomain.com/appcast.xml`

### Q: File appcast.xml có cần HTTPS không?

**A:** 
- **Khuyến nghị:** Có, dùng HTTPS để bảo mật
- GitHub Pages tự động cung cấp HTTPS
- Sparkle sẽ verify certificate

### Q: Làm sao biết GitHub Pages đã hoạt động?

**A:**
1. Vào repository → **Settings** → **Pages**
2. Xem status: "Your site is published at..."
3. Click URL để verify
4. Hoặc dùng `curl` để test

### Q: Nếu gh-pages branch chưa tồn tại?

**A:** 
- Workflow sẽ tự động tạo branch `gh-pages` khi deploy lần đầu
- Không cần tạo thủ công

### Q: Có thể host appcast.xml ở nơi khác không?

**A:** Có! Bạn có thể host ở:
- Vercel
- Netlify
- AWS S3 + CloudFront
- Bất kỳ static hosting nào

Chỉ cần:
- Update `SUFeedURL` trong `Info.plist`
- Đảm bảo URL accessible công khai
- File phải có HTTPS (khuyến nghị)

---

## 🔐 Security

### Best Practices

1. **HTTPS only:**
   - GitHub Pages tự động cung cấp HTTPS
   - Không dùng HTTP

2. **EdDSA Signing:**
   - Mọi file (DMG, PKG) phải được ký EdDSA
   - Sparkle sẽ verify signature trước khi install

3. **Public Key:**
   - Public key trong `Info.plist` phải khớp với private key
   - Không commit private key vào git

---

## 📚 Tài liệu tham khảo

- [GitHub Pages Documentation](https://docs.github.com/en/pages)
- [Sparkle Appcast Documentation](https://sparkle-project.org/documentation/publishing/)
- [Custom Domain Setup](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site)

---

## ✅ Checklist

Trước khi release, đảm bảo:

- [ ] GitHub Pages đã được enable
- [ ] Source branch: `gh-pages`
- [ ] URL trong `Info.plist` đúng format: `https://{username}.github.io/{repo}/appcast.xml`
- [ ] Test URL accessible: `curl https://.../appcast.xml`
- [ ] Workflow đã deploy `appcast.xml` lên `gh-pages`
- [ ] File `appcast.xml` có nội dung đúng và URL DMG hợp lệ

---

**Lưu ý:** GitHub Pages URL format là `{username}.github.io/{repo}`, không phải `github.com/{username}/{repo}`. Đây là điểm quan trọng để app có thể download `appcast.xml` thành công.


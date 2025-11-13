# 🔧 Enable GitHub Pages cho Appcast

## Vấn đề

Nếu bạn thấy lỗi **404 File not found** khi truy cập:
```
https://markany-inc.github.io/sparkupdatedemo/appcast.xml
```

Có thể GitHub Pages chưa được enable hoặc chưa được cấu hình đúng.

---

## ✅ Cách Enable GitHub Pages

### Bước 1: Vào Settings

1. Vào repository trên GitHub: `https://github.com/markany-inc/sparkupdatedemo`
2. Click tab **Settings** (ở menu trên cùng)
3. Scroll xuống phần **Pages** (ở sidebar bên trái)

### Bước 2: Cấu hình Source

1. **Source**: Chọn `Deploy from a branch`
2. **Branch**: 
   - Chọn `gh-pages`
   - Folder: `/ (root)`
3. Click **Save**

### Bước 3: Chờ vài phút

- GitHub Pages cần vài phút để build và deploy
- Sau khi enable, bạn sẽ thấy message: "Your site is published at `https://markany-inc.github.io/sparkupdatedemo/`"

### Bước 4: Verify

Sau vài phút, test URL:
```bash
curl https://markany-inc.github.io/sparkupdatedemo/appcast.xml
```

Hoặc mở trong browser:
```
https://markany-inc.github.io/sparkupdatedemo/appcast.xml
```

---

## 🔍 Kiểm tra appcast.xml đã được deploy chưa

### Kiểm tra trên GitHub

1. Vào repository → Switch branch sang `gh-pages`
2. Kiểm tra xem có file `appcast.xml` ở root không
3. Click vào file để xem nội dung

### Kiểm tra URL trong appcast.xml

URL của DMG file phải là GitHub Releases URL, không phải GitHub Pages URL:

**✅ Đúng:**
```xml
<enclosure url="https://github.com/markany-inc/sparkupdatedemo/releases/download/v0.9/sparkupdatedemo-0.9.dmg" .../>
```

**❌ Sai:**
```xml
<enclosure url="https://markany-inc.github.io/sparkupdatedemo/sparkupdatedemo-0.9.dmg" .../>
```

---

## 🛠️ Fix appcast.xml nếu URL sai

Nếu URL trong `appcast.xml` sai, bạn có thể fix thủ công:

### Option 1: Chạy script update

```bash
bash scripts/update_appcast_url.sh "0.9" "v0.9" "markany-inc/sparkupdatedemo"
bash scripts/deploy_appcast.sh "0.9" "markany-inc" "sparkupdatedemo"
```

### Option 2: Fix thủ công trên gh-pages branch

```bash
git checkout gh-pages
# Edit appcast.xml, thay URL thành GitHub Releases URL
git add appcast.xml
git commit -m "Fix DMG URL in appcast.xml"
git push origin gh-pages
```

---

## 📋 Checklist

Trước khi release, đảm bảo:

- [ ] GitHub Pages đã được enable
- [ ] Source branch: `gh-pages`
- [ ] Folder: `/ (root)`
- [ ] File `appcast.xml` có trong `gh-pages` branch
- [ ] URL trong `appcast.xml` trỏ đến GitHub Releases (không phải GitHub Pages)
- [ ] Test URL accessible: `curl https://markany-inc.github.io/sparkupdatedemo/appcast.xml`

---

## 🚨 Troubleshooting

### Vẫn thấy 404 sau khi enable

1. **Chờ vài phút**: GitHub Pages cần thời gian để build
2. **Kiểm tra branch**: Đảm bảo `gh-pages` branch có file `appcast.xml`
3. **Kiểm tra URL**: URL phải là `{username}.github.io/{repo}/appcast.xml`
4. **Clear cache**: Thử mở URL trong incognito mode

### appcast.xml không được update sau khi deploy

1. Kiểm tra workflow log xem step "Update and deploy appcast" có chạy thành công không
2. Kiểm tra `gh-pages` branch có commit mới không
3. Nếu cần, chạy script deploy thủ công

---

## 📚 Tài liệu tham khảo

- [GitHub Pages Documentation](https://docs.github.com/en/pages)
- [Configuring a publishing source for your GitHub Pages site](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site)


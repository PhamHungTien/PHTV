# Hướng Dẫn Cài Đặt PHTV

PHTV là bộ gõ tiếng Việt native cho macOS. Tài liệu này hướng dẫn cài đặt, cấp quyền, cấu hình ban đầu và xử lý các lỗi thường gặp.

[Trang chủ](../README.md) • [FAQ](FAQ.md) • [Báo lỗi](https://github.com/PhamHungTien/PHTV/issues)

---

## Mục Lục

- [Yêu cầu hệ thống](#yêu-cầu-hệ-thống)
- [Chuẩn bị trước khi cài đặt](#chuẩn-bị-trước-khi-cài-đặt)
- [Cài đặt](#cài-đặt)
- [Cấp quyền macOS](#cấp-quyền-macos)
- [Cấu hình ban đầu](#cấu-hình-ban-đầu)
- [Xử lý sự cố](#xử-lý-sự-cố)

---

## Yêu Cầu Hệ Thống

| Yêu cầu | Chi tiết |
| --- | --- |
| **macOS** | 14.0 Sonoma trở lên |
| **CPU** | Có DMG riêng cho Intel và Apple Silicon |
| **Dung lượng** | Khoảng 50 MB |
| **Quyền macOS** | Một quyền: Trợ năng (macOS 26 trở xuống), Device Control and Data Access (macOS 27.0–27.2) hoặc System & App Protection Override (macOS 27.3+) |
| **Build từ source** | Xcode mới nhất, Swift 6 |

Engine gõ tiếng Việt chạy offline trên máy và không gửi nội dung bạn gõ trong ứng dụng khác ra máy chủ. Sparkle và khu GIF/Sticker có kết nối mạng; xem [Quyền riêng tư](PRIVACY.md).

---

## Chuẩn Bị Trước Khi Cài Đặt

Để tránh macOS tự sửa chữ trước hoặc sau khi PHTV xử lý tiếng Việt, hãy tắt các tính năng tự động sửa lỗi của hệ thống:

1. Mở **System Settings > Keyboard > Edit Input Sources...**.
2. Tắt các mục sau:
   - **Correct spelling automatically**
   - **Capitalize words automatically**
   - **Show inline predictive text**
   - **Add period with double-space**
   - **Use smart quotes and dashes**

<div align="center">
<img src="images/setup/Input_Source_System_Settings.png" alt="Input Source settings" width="70%">
</div>

---

## Cài Đặt

### Homebrew

Khuyên dùng nếu bạn đã có Homebrew:

```bash
brew install --cask phtv
```

Cập nhật thủ công khi cần:

```bash
brew upgrade --cask --greedy phtv
```

Gỡ cài đặt:

```bash
brew uninstall --cask phtv
```

Gỡ sạch cả cấu hình:

```bash
brew uninstall --zap --cask phtv
```

### Chuyển từ tap Homebrew cũ

PHTV đã chuyển từ `phamhungtien/tap` sang `homebrew/cask` chính thức.
Tap cũ giữ thông tin migration để Homebrew nhận ra đích mới khi cập nhật.

```bash
brew update
brew info --cask phtv
```

Dòng `From` trỏ tới `Homebrew/homebrew-cask` xác nhận cask chính thức có sẵn;
không chứng minh nguồn của bản đã cài đã đổi. Nếu bạn cài từ tap cũ và chưa
chuyển thủ công, thoát PHTV rồi thực hiện:

```bash
brew uninstall --cask phamhungtien/tap/phtv
brew install --cask homebrew/cask/phtv
```

Không dùng `--zap` khi chuyển để giữ cấu hình, macro và dữ liệu PHTV.
Sau khi cài thành công, có thể gỡ tap cũ nếu không dùng package khác trong tap:

```bash
brew untap phamhungtien/tap
```

Nếu macOS yêu cầu lại quyền sau khi thay ứng dụng, cấp quyền cho PHTV trong
System Settings như hướng dẫn bên dưới. Nếu lệnh cài chưa tìm thấy cask mới,
đợi API Homebrew cập nhật; không gỡ bản đang dùng trước khi kiểm tra được
`brew info --cask homebrew/cask/phtv`.

### Tải DMG

1. Mở [phamhungtien.com/PHTV](https://phamhungtien.com/PHTV/) hoặc [GitHub Releases](https://github.com/PhamHungTien/PHTV/releases/latest).
2. Tải file `.dmg` mới nhất.
3. Mở DMG và kéo `PHTV.app` vào thư mục `Applications`.
4. Mở PHTV từ Launchpad, Spotlight hoặc `/Applications`.

Nếu bạn mở PHTV ngay trong DMG, PHTV sẽ hỏi để tự chuyển vào `Applications` rồi
mở lại từ đó.

### Build Từ Source

```bash
git clone https://github.com/PhamHungTien/PHTV.git
cd PHTV
xcodebuild -project Apps/macOS/PHTV.xcodeproj \
  -scheme PHTV \
  -configuration Debug \
  -destination 'platform=macOS' \
  build
```

Chạy test:

```bash
xcodebuild test -project Apps/macOS/PHTV.xcodeproj \
  -scheme PHTV \
  -configuration Testing \
  -destination 'platform=macOS'
```

Project hiện chỉ còn app target `PHTV` và test target `PHEngineTests`. Không còn target InputMethodKit riêng.

Ưu tiên `scripts/dev.swift test` để dùng cấu hình test cô lập. Không ép test sang
`Debug`, vì bản chạy tương tác và test host phải dùng domain dữ liệu riêng.

---

## Cấp Quyền macOS

PHTV chỉ cần một quyền để bắt phím và gửi chữ đã xử lý vào ứng dụng bạn đang dùng. Tên hiển thị là **Trợ năng** trên macOS 26 trở xuống, **Device Control and Data Access** trên macOS 27.0–27.2 và **System & App Protection Override** trên macOS 27.3 trở lên.

| Quyền | Vị trí | Mục đích |
| --- | --- | --- |
| **Trợ năng / Device Control and Data Access / System & App Protection Override** | `System Settings > Privacy & Security` (tên mục thay đổi theo phiên bản macOS) | Cho phép PHTV dùng active event tap, tương tác với ô nhập liệu và commit chữ. |

PHTV chỉ báo sẵn sàng sau khi quyền đã được cấp và event tap production đã tạo, enable thành công.

Mở PHTV, tới bước **Cho phép PHTV gõ tiếng Việt** và bấm **Mở Cài đặt hệ thống**. PHTV mở đúng mục và đặt một bảng hướng dẫn cạnh cửa sổ đó. Bảng này tự chuyển sang bước tiếp theo khi bạn bấm, và tự đóng khi gõ được.

### macOS 27.3 trở lên

| 1. Bấm dấu **+** rồi chọn **PHTV** | 2. Bấm nút bên trái |
| --- | --- |
| ![Menu dấu +, PHTV nằm dưới dòng Đã yêu cầu gần đây](images/permission/macos-27.3-step-1.png) | ![Nút Ghi đè biện pháp bảo vệ hệ thống ở bên trái](images/permission/macos-27.3-step-2.png) |
| PHTV nằm dưới dòng “Đã yêu cầu gần đây”. Không thấy thì bấm “Chọn ứng dụng…”. Nếu macOS mở cửa sổ chọn tệp, chọn PHTV trong thư mục Ứng dụng rồi bấm “Mở”. | Bấm **Ghi đè biện pháp bảo vệ hệ thống**. Đừng bấm nút **Chọn ứng dụng** sáng màu ở bên phải, vì bộ gõ cần hoạt động trong mọi ứng dụng. |

| 3. Bấm **OK** ở cả 5 mục | 4. Chạm Touch ID hoặc nhập mật khẩu |
| --- | --- |
| ![Năm mục đã bấm OK và nút Cho phép ở dưới cùng](images/permission/macos-27.3-step-3.png) | ![Bảng xác nhận bằng Touch ID](images/permission/macos-27.3-step-4.png) |
| Cuộn xuống để thấy hết, rồi bấm **Cho phép Ghi đè biện pháp bảo vệ hệ thống & ứng dụng** ở dưới cùng. | Xong là gõ được ngay, không cần mở lại PHTV. |

macOS hiện cùng một lời cảnh báo cho mọi công cụ bàn phím. PHTV chỉ dùng quyền này để nhận phím và sửa chữ ở ô bạn đang gõ, xử lý ngay trên máy, không lưu và không gửi phím bạn gõ đi đâu.

**Lỡ bấm “Chọn ứng dụng”?** PHTV có tên trong danh sách nhưng gõ không ra dấu, vì macOS chỉ cho nó vài ứng dụng. Bấm **ⓘ** cạnh PHTV, bật **Điều khiển toàn bộ máy Mac và tất cả các ứng dụng của bạn** rồi bấm **OK** ở từng mục.

### macOS 27.2 trở xuống

<img src="images/permission/macos-switch.png" alt="Công tắc cạnh PHTV trong danh sách Trợ năng" width="480">

1. Bật công tắc cạnh **PHTV** trong danh sách **Device Control and Data Access** (macOS 27.0–27.2) hoặc **Trợ năng** (macOS 26 trở xuống). Chưa thấy PHTV thì kéo biểu tượng PHTV từ bảng hướng dẫn thả vào danh sách.
2. Chạm Touch ID hoặc nhập mật khẩu nếu macOS hỏi.

### Đã bật mà PHTV vẫn báo thiếu quyền

macOS có thể còn giữ quyền của một bản PHTV cũ. Ở bước cấp quyền trong PHTV, bấm **Đã bật mà PHTV vẫn báo thiếu quyền?** để xoá quyền cũ của PHTV rồi cấp lại từ đầu. PHTV không tự xoá quyền khi bạn chưa bấm.

---

## Cấu Hình Ban Đầu

Sau khi cấp quyền, bấm chữ **V** hoặc **E** trên thanh menu để mở menu nhanh hoặc Cài đặt.

| Mục | Gợi ý |
| --- | --- |
| **Ngôn ngữ** | Chọn **Tiếng Việt**. Thanh menu hiện chữ **V**. |
| **Kiểu gõ** | Chọn Telex, VNI hoặc Simple Telex trong Cài đặt. |
| **Phím chuyển Việt/Anh** | Mặc định là **Control + Shift**, có thể đổi trong trang Phím tắt. |
| **Bảng mã** | Dùng Unicode cho hầu hết ứng dụng hiện đại. |
| **Gõ tắt** | Thêm chữ viết tắt của bạn trong trang Gõ tắt. |
| **Tự khôi phục từ tiếng Anh** | Trong trang Bộ gõ, mặc định chỉ khôi phục từ tiếng Anh. |
| **PHTV Picker** | Mở emoji, GIF và sticker bằng phím tắt, đặt trong trang Emoji & GIF. |
| **Clipboard** | Bật lịch sử và đặt phím tắt trong trang Clipboard. |

Khi chuyển máy, xem [Nhập/xuất và sao lưu](BACKUP.md): bản 3.6.2 đã
bao gồm Clipboard và file đã cache. Chuyển riêng file ngoài PHTV chưa cache,
cấp quyền macOS trên máy đích và kiểm tra cảnh báo Login Items/phím tắt.

---

## Xử Lý Sự Cố

### PHTV không gõ được tiếng Việt

Kiểm tra theo thứ tự:

1. Thanh menu đang hiện chữ **V**, không phải **E**.
2. PHTV có quyền gõ. Khi thiếu quyền, menu của PHTV có dòng **Cấp quyền để gõ tiếng Việt…**; bấm vào đó và làm theo [hướng dẫn cấp quyền](#cấp-quyền-macos).
3. Tắt các tính năng tự sửa chữ của macOS trong Keyboard settings.
4. Thử gõ trong Notes hoặc TextEdit để loại trừ lỗi riêng của ứng dụng đang dùng.

### macOS báo "PHTV is damaged" hoặc "can't be opened"

Nếu bạn tải app ngoài App Store và macOS giữ quarantine flag, thử:

```bash
xattr -cr /Applications/PHTV.app
```

Sau đó right-click `PHTV.app` và chọn **Open**.

### Phím tắt không hoạt động

1. Kiểm tra app hiện tại có chiếm phím tắt đó không.
2. Mở **System Settings > Keyboard > Keyboard Shortcuts** để tìm xung đột.
3. Đổi phím trong **PHTV > Settings > Phím tắt**.
4. Đảm bảo quyền nhập liệu duy nhất của PHTV đã bật; nếu trạng thái vẫn là đang khởi tạo, bấm Thử lại hoặc mở lại PHTV.

### Gõ bị lặp hoặc xuất hiện ký tự lạ

Nguyên nhân thường gặp là macOS hoặc ứng dụng đích tự sửa chữ cùng lúc với PHTV. Hãy tắt các mục tự sửa trong [Chuẩn bị trước khi cài đặt](#chuẩn-bị-trước-khi-cài-đặt), sau đó thử lại trong Notes/TextEdit.

### Reset cấu hình

Thoát PHTV rồi chạy:

```bash
rm -f ~/Library/Preferences/com.phamhungtien.phtv.plist
rm -f ~/Library/Preferences/com.phamhungtien.phtv.debug.plist
killall cfprefsd
```

Mở lại PHTV và cấu hình từ đầu.

### Báo lỗi

Khi tạo issue, vui lòng gửi:

- Phiên bản PHTV.
- Phiên bản macOS và chip máy.
- Trạng thái quyền nhập liệu và event tap trong màn hình Báo lỗi của PHTV.
- Ứng dụng đang gõ khi lỗi xảy ra.
- Các bước tái hiện lỗi.

[Tạo issue trên GitHub](https://github.com/PhamHungTien/PHTV/issues/new)

---

[Trang chủ](../README.md) • [FAQ](FAQ.md)

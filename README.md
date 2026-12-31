<div align="center">

<img src="docs/images/icon.png" alt="PHTV Icon" width="128" height="128">

# PHTV — Precision Hybrid Typing Vietnamese

### Bộ gõ tiếng Việt hiện đại cho macOS

[![License: AGPL v3](https://img.shields.io/badge/License-AGPLv3-blue.svg)](https://www.gnu.org/licenses/agpl-3.0)
[![CI Status](https://img.shields.io/github/actions/workflow/status/PhamHungTien/PHTV/ci.yml?branch=main&label=CI)](../../actions/workflows/ci.yml)
[![macOS 14+](https://img.shields.io/badge/macOS-14+-blue.svg)](https://www.apple.com/macos/)
[![Architectures](https://img.shields.io/badge/Intel%20%2B%20Apple%20Silicon-supported-red.svg)](https://support.apple.com/en-us/HT211814)
[![Swift 6.0+](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![GitHub release](https://img.shields.io/github/v/release/PhamHungTien/PHTV)](../../releases/latest)
[![Auto-update](https://img.shields.io/badge/Auto--update-Sparkle-green.svg)](https://sparkle-project.org/)
[![GitHub stars](https://img.shields.io/github/stars/PhamHungTien/PHTV)](../../stargazers)
[![Sponsor](https://img.shields.io/badge/❤️_Sponsor-PHTV-ea4aaa?style=flat&logo=github-sponsors)](https://phamhungtien.com/PHTV/#donate)

[**Tải về**](https://phamhungtien.com/PHTV/) | [**Tài liệu**](docs/INSTALL.md) | [**Báo lỗi**](https://github.com/PhamHungTien/PHTV/issues) | [**FAQ**](docs/FAQ.md) | [**Ủng hộ**](https://phamhungtien.com/PHTV/#donate)

</div>

---

## Giới thiệu

**PHTV (Precision Hybrid Typing Vietnamese)** là bộ gõ tiếng Việt **nhanh và riêng tư** cho macOS 14+. Ứng dụng chạy như một menu bar app native bằng Swift/SwiftUI, bắt phím bằng CGEvent tap và xử lý tiếng Việt trực tiếp trên máy.

**Tự động cập nhật** - Nhận phiên bản mới ngay khi ra mắt với Sparkle framework. Không cần tải lại thủ công.

## 🚀 Quick Start

```bash
# Cài đặt bằng Homebrew
brew install --cask phtv

# Mở ứng dụng
open /Applications/PHTV.app
```

**Quan trọng:** Trước khi sử dụng, bạn nên tắt các tính năng tự động sửa lỗi của macOS (Correct spelling, Capitalize words, inline predictive text,...) trong **System Settings > Keyboard > Edit Input Sources** để tránh xung đột. Xem [hướng dẫn chi tiết](docs/INSTALL.md#chuẩn-bị-trước-khi-cài-đặt).

**Sau khi cài:**
1. Mở PHTV. Màn hình thiết lập có hình chỉ từng bước để macOS cho phép PHTV gõ; bấm **Mở Cài đặt hệ thống** thì bảng hướng dẫn đi theo bạn tới khi xong. Từ macOS 27.3 có bốn bước, xem [hình bên dưới](#cấp-quyền-từ-macos-273).
2. Bấm chữ **E** trên thanh menu, chọn **Tiếng Việt**. Biểu tượng đổi thành chữ **V**.
3. Nhấn **Control + Shift** để chuyển đổi Việt/Anh (có thể tùy chỉnh trong Settings).
4. Bắt đầu gõ.

## Video hướng dẫn

Xem [video hướng dẫn PHTV trên YouTube](https://www.youtube.com/watch?v=VaE4dZncBRs).

[![Xem video hướng dẫn PHTV trên YouTube](https://img.youtube.com/vi/VaE4dZncBRs/hqdefault.jpg)](https://www.youtube.com/watch?v=VaE4dZncBRs)

## Quyền & Riêng tư

PHTV chỉ cần đúng một quyền của macOS để hoạt động:

| Phiên bản macOS | Quyền cần cấp | Dùng để làm gì |
| --- | --- | --- |
| **macOS 27.3 trở lên** | **System & App Protection Override** | Cho phép PHTV nhận phím và đưa chữ đã xử lý vào ứng dụng đang dùng. |
| **macOS 27.0 – 27.2** | **Device Control and Data Access** | Cho phép PHTV nhận phím và đưa chữ đã xử lý vào ứng dụng đang dùng. |
| **macOS 26 trở xuống** | **Trợ năng** | Cho phép PHTV nhận phím và đưa chữ đã xử lý vào ứng dụng đang dùng. |

### Cấp quyền từ macOS 27.3

macOS 27.3 bỏ công tắc bật/tắt. Bạn tự thêm PHTV rồi xác nhận một lần:

| 1. Bấm dấu **+** rồi chọn **PHTV** | 2. Bấm nút bên trái |
| --- | --- |
| ![Menu dấu +, PHTV nằm dưới dòng Đã yêu cầu gần đây](docs/images/permission/macos-27.3-step-1.png) | ![Nút Ghi đè biện pháp bảo vệ hệ thống ở bên trái](docs/images/permission/macos-27.3-step-2.png) |
| PHTV nằm dưới dòng “Đã yêu cầu gần đây”. Không thấy thì bấm “Chọn ứng dụng…”. Nếu macOS mở cửa sổ chọn tệp, chọn PHTV trong thư mục Ứng dụng rồi bấm “Mở”. | Bấm **Ghi đè biện pháp bảo vệ hệ thống**. Đừng bấm nút **Chọn ứng dụng** sáng màu ở bên phải, vì bộ gõ cần hoạt động trong mọi ứng dụng. |

| 3. Bấm **OK** ở cả 5 mục | 4. Chạm Touch ID hoặc nhập mật khẩu |
| --- | --- |
| ![Năm mục đã bấm OK và nút Cho phép ở dưới cùng](docs/images/permission/macos-27.3-step-3.png) | ![Bảng xác nhận bằng Touch ID](docs/images/permission/macos-27.3-step-4.png) |
| Cuộn xuống để thấy hết, rồi bấm **Cho phép Ghi đè biện pháp bảo vệ hệ thống & ứng dụng** ở dưới cùng. | Xong là gõ được ngay, không cần mở lại PHTV. |

macOS hiện cùng một lời cảnh báo cho mọi công cụ bàn phím. PHTV chỉ dùng quyền này để nhận phím và sửa chữ ở ô bạn đang gõ, xử lý ngay trên máy, không lưu và không gửi phím bạn gõ đi đâu.

Engine xử lý dữ liệu gõ **offline trên máy** và không gửi nội dung bạn gõ trong ứng dụng khác ra máy chủ. Sparkle cần mạng để cập nhật; GIF/Sticker chỉ kết nối Klipy khi người dùng mở hoặc tìm nội dung. Xem đầy đủ tại [Quyền riêng tư](docs/PRIVACY.md).

## Tính năng

### Cốt lõi
- **Engine offline** - Telex/VNI, macro và từ điển chạy trực tiếp trên máy; tính năng mạng tùy chọn được công khai rõ
- **Telex, VNI, Simple Telex** - Đầy đủ các phương pháp gõ phổ biến
- **Nhiều bảng mã** - Unicode, TCVN3 (ABC), VNI Windows, Unicode tổ hợp, CP1258
- **Chuyển đổi bảng mã** - Đưa tài liệu cũ gõ bằng TCVN3, VNI về Unicode và ngược lại, tự nhận ra bảng mã của văn bản
- **Native macOS** - Giao diện SwiftUI hiện đại, hỗ trợ Dark Mode

### Gõ thông minh
- **Kiểm tra chính tả** - Tự động phát hiện từ sai chính tả
- **Chính tả hiện đại** - Hỗ trợ quy tắc "oà, uý" thay vì "òa, úy"
- **Gõ tắt nhanh (Quick Telex)** - cc→ch, gg→gi, kk→kh, nn→ng, qq→qu, pp→ph, tt→th
- **Phụ âm đầu/cuối nhanh** - f→ph, j→gi, w→qu (đầu) và g→ng, h→nh, k→ch (cuối)
- **Tự động viết hoa** - Viết hoa chữ cái đầu câu sau dấu chấm
- **Tự khôi phục từ tiếng Anh** - Gõ từ tiếng Anh mà không cần tắt tiếng Việt: "yesterday", "window" hiện đúng như bạn gõ ngay khi các chữ không còn ghép được thành tiếng Việt. Chọn “Không phải tiếng Việt” nếu muốn giữ cả tên riêng và thuật ngữ. [Cách hoạt động](docs/ENGINE.md#từ-nước-ngoài).

### Macro & Text Snippets
- **Gõ tắt thông minh** - Định nghĩa từ viết tắt tùy ý (VD: "btw" → "by the way")
- **Text Snippets** - Gõ tắt động với ngày, giờ, clipboard, random, counter
- **Tự động viết hoa macro** - "Btw" → "By the way", "BTW" → "BY THE WAY"
- **Hoạt động ở cả 2 chế độ** - Macro hoạt động cả khi gõ tiếng Việt và tiếng Anh
- **Import/Export** - Nhập xuất macro/danh mục, giữ nguyên snippet động, ID và metadata. Xem [phạm vi sao lưu](docs/BACKUP.md).
- **Danh mục** - Tổ chức macro theo nhóm với icon và màu sắc

### Lịch sử Clipboard
- **Lưu nội dung đã sao chép** - Tự động lưu văn bản, ảnh, đường dẫn file vào lịch sử
- **Dán nhanh bằng phím tắt** - Mặc định ⌃V (Control + V), tuỳ chỉnh trong Settings
- **Tìm kiếm** - Tìm nhanh trong danh sách nội dung đã sao chép
- **Giao diện Liquid Glass** - Đồng bộ với PHTV Picker, hỗ trợ kéo di chuyển
- **Tuỳ chỉnh** - Giới hạn số mục lưu (10–100), mặc định tắt

### PHTV Picker (Emoji & GIF)
- **Giao diện Liquid Glass** - Thiết kế hiện đại theo chuẩn Apple với hiệu ứng glass morphism
- **1,463 Emoji từ Unicode v17.0** - Đầy đủ emoji mới nhất với categories và tìm kiếm
- **GIF không giới hạn** - Tích hợp Klipy API với hàng ngàn GIF miễn phí
- **Tìm kiếm thông minh** - Tìm Emoji/GIF theo từ khóa tiếng Việt và tiếng Anh
- **Auto-paste** - Click là gửi ngay, không cần Cmd+V
- **Multi-format support** - Hoạt động với iMessage, Zalo, Messenger Web và các app khác
- **Auto cleanup** - Dọn file GIF/Sticker tạm sau khi dùng, kèm cơ chế dọn cache dự phòng
- **Ad-supported** - Miễn phí hoàn toàn nhờ quảng cáo từ Klipy
- **Minh bạch dữ liệu** - Từ khóa GIF/Sticker và sự kiện quảng cáo được gửi tới Klipy chỉ khi dùng khu nội dung trực tuyến
- **Hotkey tiện lợi** - Cmd+E (tùy chỉnh được) để mở nhanh

### Tương thích ứng dụng
- **Bố cục bàn phím đặc biệt** - Hỗ trợ Dvorak, Colemak, AZERTY…
- **Claude Code Support** - Tự nhận diện session Claude Code trong Terminal/IDE và áp timing profile ổn định hơn, không cần patch riêng
- **Safe Mode** - Tự động khôi phục khi Accessibility API gặp lỗi
- **Tiếng Anh theo ứng dụng** - Chọn Tự chuyển hoặc Khóa tiếng Anh riêng cho từng ứng dụng
- **Gửi từng phím** - Cho ứng dụng bị mất chữ hoặc lặp chữ lúc gõ
- **Nhớ bảng mã theo ứng dụng** - Tự động chuyển bảng mã phù hợp cho từng app

### Phím tắt & Điều khiển
- **Phím chuyển ngôn ngữ tùy chỉnh** - Control, Option, Command, Shift hoặc tổ hợp
- **Tạm tắt tiếng Việt** - Giữ phím để tạm thời gõ tiếng Anh
- **Khôi phục ký tự gốc** - Nhấn ESC để hoàn tác dấu (VD: "việt" → "viejet")
- **Ghi nhớ chế độ theo ứng dụng** - Khôi phục chế độ Việt/Anh đã dùng gần nhất trong từng ứng dụng

### Phát hiện bàn phím non-Latin
- **Tự động chuyển về English** - Khi dùng bàn phím Nhật, Trung, Hàn, A Rập, Thái, Hindi...
- **Khôi phục tự động** - Chuyển lại bàn phím Latin sẽ khôi phục chế độ tiếng Việt
- **Hỗ trợ đa dạng** - Japanese, Chinese, Korean, Arabic, Hebrew, Thai, Greek, Cyrillic, v.v.

### Hệ thống
- **Khởi động cùng macOS** - Tùy chọn chạy khi đăng nhập
- **Giao diện tiếng Việt hoặc tiếng Anh (English interface)** - Theo ngôn ngữ của macOS, hoặc chọn riêng trong **Cài đặt → Cài đặt chung → Ngôn ngữ · Language**, menu **Ngôn ngữ · Language** trên thanh menu, hay **Cài đặt hệ thống › Chung › Ngôn ngữ & Vùng › Ứng dụng**. Chỉ đổi chữ trên giao diện, không đổi cách gõ.
- **Hot Reload** - Thay đổi cài đặt không cần khởi động lại
- **Tự động cập nhật (Sparkle)** - Kiểm tra và cập nhật phiên bản mới tự động từ GitHub với EdDSA signing bảo mật
- **Import/Export cài đặt** - Sao lưu cài đặt, macro, quy tắc ứng dụng và dữ liệu Clipboard, gồm ảnh/file đã cache; kiểm tra và hoàn tác khi nhập lỗi. Xem [Nhập/xuất và sao lưu](docs/BACKUP.md).
- **Menu bar icon** - Hiển thị trạng thái Vi/En trên thanh menu
- **Trạng thái quyền rõ ràng** - Hiển thị đúng một quyền theo phiên bản macOS và chỉ báo readiness của bộ gõ riêng biệt
- **Báo lỗi thông minh** - Tự động thu thập log debug, thống kê lỗi, gửi qua GitHub/Email

## Screenshots

<div align="center">

### Thanh menu, PHTV Picker và lịch sử Clipboard

<table>
<tr>
<td width="20%" align="center">
<img src="docs/images/ui/menu.jpg" alt="Menu của PHTV mở dưới chữ V trên thanh menu" width="200">
<p><em>Menu dưới chữ V</em></p>
</td>
<td width="40%" align="center">
<img src="docs/images/ui/picker.jpg" alt="PHTV Picker mở cạnh đoạn văn đang gõ" width="380">
<p><em>PHTV Picker: emoji, GIF, sticker</em></p>
</td>
<td width="40%" align="center">
<img src="docs/images/ui/clipboard.jpg" alt="Lịch sử Clipboard mở cạnh đoạn văn đang gõ" width="380">
<p><em>Lịch sử Clipboard</em></p>
</td>
</tr>
</table>

### Cài đặt

<table>
<tr>
<td width="50%" align="center">
<img src="docs/images/ui/settings-typing.jpg" alt="Cài đặt, trang Bộ gõ" width="100%">
<p><em>Bộ gõ</em></p>
</td>
<td width="50%" align="center">
<img src="docs/images/ui/settings-shortcuts.jpg" alt="Cài đặt, trang Phím tắt" width="100%">
<p><em>Phím tắt</em></p>
</td>
</tr>
</table>

</div>

## Cài đặt

### Homebrew (khuyên dùng)

PHTV đã có trong [Homebrew Cask chính thức](https://formulae.brew.sh/cask/phtv), không cần thêm tap riêng.

```bash
brew install --cask phtv
```

> **Tự động cập nhật**: Sau khi cài, PHTV sẽ tự động kiểm tra và thông báo khi có phiên bản mới. Không cần `brew upgrade` thủ công.

**Cập nhật thủ công qua Homebrew (nếu muốn):**
```bash
brew upgrade --cask --greedy phtv
```

**Gỡ cài đặt:**
```bash
# Gỡ ứng dụng
brew uninstall --cask phtv

# Gỡ sạch (bao gồm cả settings)
brew uninstall --zap --cask phtv
```

### Tải trực tiếp

```bash
# Tải từ website
open https://phamhungtien.com/PHTV/

# Hoặc từ GitHub Releases
open https://github.com/PhamHungTien/PHTV/releases/latest
```

### Build từ source

```bash
git clone https://github.com/PhamHungTien/PHTV.git
cd PHTV/Apps/macOS
open PHTV.xcodeproj
# Build với Cmd+B, chạy với Cmd+R
```

Project hiện chỉ có app chính `PHTV` và test target `PHEngineTests`; không còn target InputMethodKit riêng. Khi chạy bản tự build, hãy cấp đúng một quyền cho bundle vừa build: **System & App Protection Override** trên macOS 27.3 trở lên, **Device Control and Data Access** trên macOS 27.0–27.2, hoặc **Trợ năng** trên macOS cũ hơn.

Xem chi tiết kiến trúc: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

### 🤖 CI/CD & Release Automation

PHTV sử dụng GitHub Actions để tự động build, sign, và release:
- ✅ **Full XCTest + coverage** trên runner macOS với Xcode stable
- ✅ **Static analysis + Thread Sanitizer** theo lịch và khi chạy thủ công
- ✅ **Release verify gate** trước khi dùng self-hosted runner để đóng gói
- ✅ **Code signing** với Developer ID Application certificate
- ✅ **Tạo DMG** với Applications shortcut
- ✅ **Sparkle signing** cho auto-update bảo mật
- ✅ **Auto-update Homebrew** formula và appcast.xml
- ✅ **Auto-increment build number** cho mỗi release

Xem chi tiết tại [.github/workflows/README.md](.github/workflows/README.md)

## Sử dụng

### Phím tắt mặc định

| Phím tắt | Chức năng |
| --- | --- |
| **Control + Shift** | Chuyển Việt/Anh (tùy chỉnh được) |
| **ESC** | Khôi phục ký tự gốc (hoàn tác dấu) |
| **Giữ Option** | Tạm tắt tiếng Việt (tùy chỉnh được) |
| **Control + V** | Mở Lịch sử Clipboard (tùy chỉnh được, mặc định tắt) |

### Menu Bar

Bấm chữ **V** (đang gõ tiếng Việt) hoặc **E** (tiếng Anh) trên thanh menu:

- Chuyển đổi phương pháp gõ (Telex/VNI/Simple Telex)
- Thay đổi bảng mã (Unicode/TCVN3/VNI Windows/Unicode Compound)
- Bật/tắt kiểm tra chính tả, gõ tắt
- Mở Cài đặt để chỉnh chi tiết

### Cài đặt chi tiết

| Tab | Nội dung |
| --- | --- |
| **Bộ gõ** | Kiểu gõ, bảng mã, chính tả, tự khôi phục từ tiếng Anh, viết hoa đầu câu, gõ nhanh, bố cục bàn phím |
| **Gõ tắt** | Danh sách gõ tắt và danh mục, nhập/xuất tệp, ứng dụng không dùng gõ tắt |
| **Ứng dụng** | Nhớ chế độ Việt/Anh và bảng mã theo ứng dụng, tiếng Anh theo ứng dụng, gửi từng phím |
| **Phím tắt** | Chuyển Việt/Anh, khôi phục ký tự gốc, tạm dừng gõ tiếng Việt |
| **Emoji & GIF** | PHTV Picker và phím tắt mở bảng chọn |
| **Clipboard** | Lịch sử, phím tắt, giới hạn lưu trữ và mục đã lưu |
| **Chuyển đổi bảng mã** | Chuyển văn bản hoặc Clipboard giữa TCVN3, VNI, Unicode; đổi chữ hoa, chữ thường, xoá dấu |
| **Lau bàn phím** | Tạm chặn phím để lau bàn phím |
| **Cài đặt chung** | Ngôn ngữ, khởi động cùng máy, thanh menu, cập nhật, sao lưu, gỡ ứng dụng |
| **Báo lỗi** | Gửi báo cáo lỗi qua GitHub hoặc email |
| **Thông tin** | Phiên bản, hướng dẫn, liên hệ, giấy phép, ủng hộ |

## Yêu cầu hệ thống

| Thành phần | Yêu cầu |
| --- | --- |
| **macOS** | 14.0+ (Sonoma trở lên) |
| **Kiến trúc** | DMG riêng cho Intel và Apple Silicon |
| **Xcode** | Phiên bản mới nhất (nếu build từ source) |
| **Quyền** | Đúng một quyền: System & App Protection Override (macOS 27.3+), Device Control and Data Access (macOS 27.0–27.2) hoặc Trợ năng (macOS cũ hơn) |

> **Lưu ý**: PHTV hỗ trợ cả Intel và Apple Silicon (M1/M2/M3/M4/...). Workflow phát hành tạo đúng DMG theo kiến trúc để giảm dung lượng tải.

## Công nghệ

### Core
- **Swift 6.0** + **SwiftUI** - Ứng dụng và toàn bộ local tooling đều viết bằng Swift
- **CGEvent API** - Event interception và xử lý bàn phím
- **Accessibility API** - Tương tác với ô nhập liệu và hỗ trợ các app đặc biệt
- **TCC monitoring** - Theo dõi, nhận diện và phục hồi trạng thái quyền macOS
- **NSUserDefaults** - Lưu trữ cấu hình local

### Distribution & Updates
- **Sparkle 2.11** - Framework auto-update với EdDSA signing
- **GitHub Actions** - CI/CD tự động build và release
- **Homebrew Cask** - Package manager cho macOS
- **DMG** - Disk image riêng theo kiến trúc với Applications symlink

## Tài liệu

### Người dùng
- **[Cài đặt](docs/INSTALL.md)** - Hướng dẫn cài đặt chi tiết
- **[FAQ](docs/FAQ.md)** - Các câu hỏi thường gặp
- **[Nhập/xuất và sao lưu](docs/BACKUP.md)** - Dữ liệu được hỗ trợ, khác biệt giữa hai luồng và giới hạn hiện tại
- **[Quyền riêng tư](docs/PRIVACY.md)** - Dữ liệu local, kết nối mạng và cách xóa dữ liệu

### Nhà phát triển
- **[GitHub Actions Workflows](.github/workflows/README.md)** - CI/CD, auto-update, và release automation
- **[Scripts](scripts/README.md)** - Local build/test, dictionary và release metadata tools
- **[Kiến trúc](docs/ARCHITECTURE.md)** - Thiết kế hệ thống, đường đi của một phím và cấu trúc mã nguồn
- **[Engine gõ tiếng Việt](docs/ENGINE.md)** - Nguồn gốc từ OpenKey, trạng thái, chính tả, từ nước ngoài, từ điển và cách sửa
- **[Kiểm thử](docs/TESTING.md)** - Full suite, gõ thử tự động, sanitizer và Definition of Done
- **[Phát hành](docs/RELEASING.md)** - Changelog, signing, Sparkle và rollback
- **[Ma trận tương thích](docs/COMPATIBILITY.md)** - Ứng dụng, cấu hình và bằng chứng kiểm thử
- **[Bảo trì kỹ thuật](docs/ENGINEERING.md)** - Quality gates và ngân sách nợ kỹ thuật
- **[Third-Party Notices](THIRD_PARTY_NOTICES.md)** - Dependency, dịch vụ và nguồn dữ liệu
- **[Contributing](CONTRIBUTING.md)** - Hướng dẫn đóng góp
- **[Security](SECURITY.md)** - Chính sách bảo mật

## Đóng góp

Mọi đóng góp đều được chào đón! Xem [CONTRIBUTING.md](CONTRIBUTING.md) để biết cách thức.

**Các cách đóng góp:**

- [Báo lỗi](https://github.com/PhamHungTien/PHTV/issues/new?template=bug_report.md)
- [Đề xuất tính năng](https://github.com/PhamHungTien/PHTV/issues/new?template=feature_request.md)
- Gửi Pull Request
- Cải thiện tài liệu

## Hỗ trợ & Liên hệ

- Email: contact@phamhungtien.com
- GitHub: [Issues](https://github.com/PhamHungTien/PHTV/issues) | [Discussions](https://github.com/PhamHungTien/PHTV/discussions)
- Website: [phamhungtien.com/PHTV](https://phamhungtien.com/PHTV/)
- Facebook: [PHTVInput](https://www.facebook.com/PHTVInput)
- LinkedIn: [Phạm Hùng Tiến](https://www.linkedin.com/in/ph%E1%BA%A1m-h%C3%B9ng-ti%E1%BA%BFn-a1b405327/)

## License & Credits

PHTV được phát hành dưới giấy phép **[GNU AGPL v3.0](LICENSE)**.

**Engine gõ tiếng Việt của PHTV được làm từ [OpenKey](https://github.com/tuyenvm/OpenKey)** của Mai Vũ Tuyên (GNU GPL v3), viết lại bằng Swift rồi phát triển tiếp. Phần nào là của OpenKey, phần nào là mới: [docs/ENGINE.md](docs/ENGINE.md#nguồn-gốc). Thành phần và dữ liệu khác: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

### Cảm ơn đặc biệt

- **[OpenKey](https://github.com/tuyenvm/OpenKey)** — Mai Vũ Tuyên — mã nguồn mở mà engine của PHTV được làm từ đó
- **[UniKey](https://unikey.org/)** — Phạm Kim Long — cách gõ Telex, VNI và quy tắc bỏ dấu quen thuộc với mọi người Việt

---

<div align="center">

### Nếu PHTV hữu ích, hãy cho dự án một star!

[![GitHub stars](https://img.shields.io/github/stars/PhamHungTien/PHTV?style=social)](../../stargazers)

**[Về đầu trang](#phtv)**

Made with love for Vietnamese macOS users

</div>

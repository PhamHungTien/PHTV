<div align="center">

# Hướng dẫn Đóng góp

**Cảm ơn bạn muốn đóng góp cho PHTV — Precision Hybrid Typing Vietnamese!**

[Trang chủ](README.md) • [Code of Conduct](CODE_OF_CONDUCT.md) • [Issues](https://github.com/PhamHungTien/PHTV/issues)

</div>

---

## 📜 Quy tắc ứng xử

Xem [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md). Bằng cách tham gia, bạn đồng ý tuân thủ các quy tắc.

## Bắt Đầu Nhanh

1. **Fork & Clone:**

   ```bash
   git clone https://github.com/YOUR_USERNAME/PHTV.git
   cd PHTV
   git remote add upstream https://github.com/PhamHungTien/PHTV.git
   ```

2. **Tạo branch mới:**

   ```bash
   git checkout -b feature/your-name
   ```

3. **Build & test:**

   ```bash
   scripts/dev.swift env-check
   scripts/dev.swift build
   scripts/dev.swift test
   ```

4. **Commit & push:**

   ```bash
   git add .
   git commit -m "feat: Mô tả tính năng"
   git push origin feature/your-name
   ```

5. **Tạo Pull Request** trên GitHub

## Báo Cáo Lỗi

Tạo [issue mới](https://github.com/PhamHungTien/PHTV/issues/new) với thông tin:

- Tiêu đề rõ ràng
- Cách tái hiện (bước chi tiết)
- Hành vi mong đợi vs thực tế
- Phiên bản macOS, ứng dụng/trang web gặp lỗi và phiên bản PHTV
- Trạng thái quyền **System & App Protection Override** (macOS 27.3+), **Device Control and Data Access** (macOS 27.0–27.2) hoặc **Trợ năng** (macOS cũ hơn), cùng trạng thái event tap nếu lỗi liên quan đến gõ phím
- Screenshot/video (nếu có)

## Đề Xuất Tính Năng

Tạo issue với nhãn `enhancement` bao gồm:

- Vấn đề bạn cố gắng giải quyết
- Giải pháp đề xuất
- Giải pháp thay thế

## Pull Request

- Rebase từ `upstream/main` trước khi push
- Commit message: `feat:` hoặc `fix:` + mô tả
- Liên kết issue nếu có
- Thêm test nếu cần

## Commit Message

Format: `<type>: <mô tả>`

- `feat:` - Tính năng mới
- `fix:` - Sửa lỗi
- `docs:` - Cập nhật tài liệu
- `style:` - Format code
- `refactor:` - Tái cấu trúc
- `test:` - Thêm test
- `chore:` - Công việc khác

## Hướng Dẫn Phát Triển

### Cấu trúc dự án

```
PHTV/
├── Apps/
│   └── macOS/                  # Ứng dụng Swift/SwiftUI đang phát hành
│       ├── PHTV/               # App, Engine, Input, UI và Resources
│       ├── Tests/              # XCTest regression tests
│       ├── Fixtures/           # Dữ liệu kiểm thử tĩnh
│       └── PHTV.xcodeproj/     # Xcode project
├── docs/                       # Tài liệu, kiến trúc, hình ảnh
├── scripts/                    # Local dev entrypoint và build tools
│   └── tools/                  # Build tools (generate_dict_binary.swift, etc.)
└── README.md
```

Bắt đầu từ [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Sửa cách gõ thì đọc thêm
[docs/ENGINE.md](docs/ENGINE.md): engine được làm từ OpenKey, và tài liệu này nói rõ
trạng thái, đường đi của phím, từ điển cùng những gì phải so lại sau khi sửa.

### Build và Test

> **Yêu cầu**: macOS 14.0+ và Xcode phiên bản mới nhất. Bản chạy thật cần đúng một quyền cho bundle đang test: **System & App Protection Override** trên macOS 27.3 trở lên, **Device Control and Data Access** trên macOS 27.0–27.2, hoặc **Trợ năng** trên macOS cũ hơn. Readiness nội bộ còn yêu cầu Accessibility/AX được tin cậy, tap của default session đang hoạt động và production tap đang được bật.

```bash
# Clone project
git clone https://github.com/PhamHungTien/PHTV.git
cd PHTV

# Kiểm tra môi trường local
scripts/dev.swift env-check

# Build Debug cho kiến trúc máy hiện tại
scripts/dev.swift build

# Run all XCTest tests
scripts/dev.swift test

# Run the tests of the typing engine
scripts/dev.swift engine-test

# Run the tests of the shortcuts
scripts/dev.swift hotkey-test

# Type into pretend apps, through the whole path of a key
scripts/dev.swift typing-test

# Validate appcasts, privacy manifest và release metadata
scripts/dev.swift metadata-check

# Release build và static analysis
scripts/dev.swift release-build
scripts/dev.swift analyze

# Clean build
scripts/dev.swift clean
```

### Chữ trên giao diện (tiếng Việt và tiếng Anh)

- Viết chữ tiếng Việt trong `L("…")`, giá trị thì chèn thẳng vào chuỗi:
  `L("Đã xoá \(count) mục")`. Không dùng `String(format:)`.
- Bản dịch nằm trong String Catalog
  `Apps/macOS/PHTV/Resources/Localization/Localizable.xcstrings` (ngôn ngữ
  nguồn là tiếng Việt). Mỗi lần build, Xcode tự thêm chuỗi mới vào đây; mở
  file trong Xcode và điền cột English. Chuỗi có số đếm thì dùng
  *Vary by Plural* cho tiếng Anh.
- Khoá chỉ biết lúc chạy (như `rawValue` của enum) dùng `L(key:)` và phải
  thêm tay vào catalog.
- `scripts/dev.swift metadata-check` báo lỗi nếu còn chuỗi `L("…")` chưa có
  tiếng Anh.

### Debugging

1. **Trong Xcode:**

   - Nhấn Cmd+R để run
   - Sử dụng breakpoints (Cmd+\)
   - View console output (Cmd+Shift+C)

2. **Logging:**
   ```swift
   PHTVLogger.shared.debug("Mô tả trạng thái không chứa nội dung người dùng")
   ```

   Không log phím gõ, nội dung clipboard/macro, từ khóa GIF/Sticker, API key hoặc URL có token. Dùng category và mức log phù hợp thay cho `print`/`NSLog` mới.

## Quy Tắc Code

### Swift Code Style

- Sử dụng 4 spaces cho indentation
- Dùng cấu hình `.editorconfig` và `.swift-format` cho file được sửa
- Tên biến và hàm: `camelCase`
- Tên class và struct: `PascalCase`
- Tên hằng số: `camelCase` hoặc `UPPER_CASE`
- Viết comment cho các hàm public
- Tệp có mã lấy từ dự án khác phải ghi nguồn, tác giả và giấy phép ở đầu tệp, và có
  tên trong `THIRD_PARTY_NOTICES.md`
- Mọi `@unchecked Sendable` phải giải thích lock/executor bảo vệ mutable state
- Cập nhật `THIRD_PARTY_NOTICES.md` và privacy docs khi thêm dependency/dịch vụ mạng
- Khi thêm cài đặt hoặc dữ liệu lưu trữ, rà soát phạm vi backup và cập nhật
  [BACKUP.md](docs/BACKUP.md); không mặc định rằng mọi khóa mới tự được xuất

**Ví dụ:**

```swift
/// Chuyển đổi giữa tiếng Việt và Anh
/// - Parameter enabled: Bật/tắt tiếng Việt
func toggleVietnameseMode(enabled: Bool) {
    // Logic ở đây
}
```

---

<div align="center">

## Cảm ơn đã đóng góp!

Mọi đóng góp, dù lớn hay nhỏ, đều được trân trọng và ghi nhận.

[![Contributors](https://img.shields.io/github/contributors/PhamHungTien/PHTV)](../../graphs/contributors)

**[⬆️ Về đầu trang](#-hướng-dẫn-đóng-góp)**

[Trang chủ](README.md) • [Cài đặt](docs/INSTALL.md) • [FAQ](docs/FAQ.md)

</div>

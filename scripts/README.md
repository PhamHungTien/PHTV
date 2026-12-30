# Công cụ phát triển PHTV

## Lệnh chính

Chạy từ thư mục gốc repository:

```bash
scripts/dev.swift env-check
scripts/dev.swift build
scripts/dev.swift test
scripts/dev.swift analyze
scripts/dev.swift metadata-check
scripts/dev.swift dict-check
scripts/dev.swift release-build
```

`scripts/dev.swift` ưu tiên `DEVELOPER_DIR`, sau đó dùng Xcode đang được
`xcode-select` chọn, `/Applications/Xcode.app`, hoặc bản `Xcode*.app` khả dụng.
Vì vậy Xcode beta có thể dùng mà không cần đổi thiết lập toàn hệ thống:

```bash
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer scripts/dev.swift test
DERIVED_DATA_PATH=/tmp/phtv-derived-data scripts/dev.swift build
```

Các lệnh `test`, `engine-test`, `hotkey-test` và `typing-test` dùng cùng cấu hình test không ký,
không chạy song song như CI. Cấu hình `Testing` dùng app host riêng với bundle ID
`com.phamhungtien.phtv.tests.host`, không dùng danh tính của bản Debug/Release.
Storage nằm trong `PHTVTestHome` dưới DerivedData; `UserDefaults` chỉ reset domain
test host. Không xóa thiết lập, dừng `cfprefsd` hoặc tự đóng PHTV người dùng.
Lệnh `xcodebuild test` tự dùng `Testing` từ scheme; không ép `-configuration Debug`.

`format` sửa định dạng Swift. `format-check` hiện là công cụ hỗ trợ cải tiến dần,
chưa phải CI gate cho toàn bộ mã nguồn cũ:

```bash
scripts/dev.swift format-check
scripts/dev.swift format
```

Để build và mở app bằng một lệnh, dùng:

```bash
scripts/build_and_run.swift run
scripts/build_and_run.swift debug
scripts/build_and_run.swift logs
scripts/build_and_run.swift verify
```

## Dictionary

Nguồn chuẩn được lưu tại:

- `docs/dictionary/en_words.txt`
- `docs/dictionary/vi_words.txt`
- `docs/dictionary/en_common.txt`: từ tiếng Anh thông dụng và mức thông dụng
  (3 cao nhất), ghi kèm vào `en_dict.bin`

Các lệnh bảo trì:

```bash
swift scripts/tools/generate_dict_binary.swift --check-sources
swift scripts/tools/generate_dict_binary.swift --strict-check-sources
swift scripts/tools/generate_dict_binary.swift --normalize-sources
swift scripts/tools/generate_dict_binary.swift
```

Hai file `.bin` sinh ra phải được commit cùng thay đổi nguồn. CI sẽ thất bại nếu
nguồn không hợp lệ hoặc binary đã cũ.

## Release notes và appcast

`CHANGELOG.md` là nguồn nội dung duy nhất. Công cụ Swift render Markdown cho
GitHub Release và HTML tương đương cho Sparkle:

```bash
scripts/tools/release_notes.swift latest
scripts/tools/release_notes.swift render --version 3.6.1 --format markdown
scripts/tools/release_notes.swift check --version 3.6.1 \
  --appcast docs/appcast.xml --appcast docs/appcast-intel.xml
scripts/tools/release_notes.swift sync-xcode-version \
  --project Apps/macOS/PHTV.xcodeproj/project.pbxproj \
  --version 3.6.1 --build 328
scripts/tools/release_notes.swift self-test
scripts/tools/repository_policy.swift check
```

Thông thường không cần tự sửa `<description>` trong appcast; workflow release sẽ
render và chèn nội dung trước khi publish. Lệnh đồng bộ Xcode cũng được workflow
gọi tự động sau khi appcast mới được tạo.

Ví dụ dùng version/build trong appcast tại lần rà soát 29/09/2026. Khi phát hành
tiếp, dùng version/build thật trong feed; không đồng bộ Xcode sang bản chưa có
appcast chỉ vì đã thêm mục changelog.

## Tự động hóa

CI và release được định nghĩa tại `.github/workflows/`. Script trong repository
chỉ cung cấp các primitive có thể chạy lại ở local; khóa ký và notarization vẫn
chỉ được dùng trong môi trường release được bảo vệ.

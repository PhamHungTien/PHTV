# Third-Party Notices

PHTV được phát hành theo GNU AGPL v3. Tài liệu này liệt kê các thành phần và
nguồn dữ liệu bên thứ ba quan trọng; giấy phép gốc của từng dự án vẫn được áp
dụng cho thành phần tương ứng.

## Engine gõ tiếng Việt

**[OpenKey](https://github.com/tuyenvm/OpenKey)** — © 2019 Mai Vũ Tuyên, GNU GPL v3.

Engine của PHTV được làm từ mã của OpenKey: engine, bảng tiếng Việt, gõ tắt, chuyển
Việt/Anh theo ứng dụng, chuyển mã và cách nhận, gửi phím trên macOS. Mã đó đã được
viết lại từ C++ và Objective-C++ sang Swift, tách thành nhiều phần và sửa nhiều từ
năm 2026. Tệp nào làm từ OpenKey thì đầu tệp ghi rõ. Các tệp chính:

- `Apps/macOS/PHTV/Engine/PHTVVietnameseEngine*.swift` (trừ `+AsTyped` và `+Capitals`),
  `PHTVVietnameseData.swift`, `PHTVMacroLookup.swift`
- `Apps/macOS/PHTV/Input/PHTVEventCallbackService.swift`,
  `PHTVCharacterOutputService.swift`, `PHTVKeyEventSenderService.swift`
- `Apps/macOS/PHTV/Context/PHTVSmartSwitchRuntimeService.swift`
- `Apps/macOS/PHTV/System/PHTVConvertToolTextConversionService.swift`

Toàn văn GNU GPL v3: <https://www.gnu.org/licenses/gpl-3.0.html>. Mục 13 của GPL v3
cho phép kết hợp mã theo giấy phép đó với mã theo GNU AGPL v3, là giấy phép của PHTV
([LICENSE](LICENSE)).

**[UniKey](https://unikey.org/)** — Phạm Kim Long. PHTV tham khảo cách gõ Telex, VNI
và quy tắc bỏ dấu mà UniKey đã làm cho quen thuộc.

Engine hoạt động ra sao và phần nào là mới: [docs/ENGINE.md](docs/ENGINE.md).

## Runtime

- [Sparkle](https://github.com/sparkle-project/Sparkle) — framework cập nhật
  macOS, giấy phép MIT. Phiên bản và revision được pin trong Xcode project và
  `Package.resolved`.

## Dữ liệu từ điển

- [SCOWL](http://wordlist.aspell.net) — danh sách từ tiếng Anh thông dụng trong
  `docs/dictionary/en_common.txt`, dùng để biết khi nào nên trả lại từ tiếng
  Anh. Copyright 2000-2016 by Kevin Atkinson; toàn văn bản quyền và giấy phép:
  [SCOWL_COPYRIGHT.txt](docs/dictionary/SCOWL_COPYRIGHT.txt).

## Nội dung và dịch vụ

- [Unicode Emoji](https://unicode.org/emoji/) — dữ liệu và tên emoji theo
  Unicode; sử dụng theo [Unicode License](https://www.unicode.org/license.txt).
- [Klipy](https://klipy.com/api-overview) — API GIF/Sticker và nội dung quảng
  cáo. Việc dùng dịch vụ tuân theo điều khoản, attribution và
  [chính sách riêng tư của Klipy](https://klipy.com/support/privacy-policy).

## Công cụ build/phát hành

- [create-dmg](https://github.com/create-dmg/create-dmg) — tạo ảnh đĩa cài đặt.
- GitHub-maintained Actions (`checkout`, `upload-artifact`,
  `download-artifact`) và các action được liệt kê trong workflow. Workflow pin
  commit SHA để giảm rủi ro thay đổi tag ngoài ý muốn.

Nếu thêm dependency, dataset hoặc dịch vụ mới, pull request phải cập nhật file
này, privacy documentation/manifest nếu có dữ liệu ra khỏi máy và lockfile tương
ứng trước khi merge.

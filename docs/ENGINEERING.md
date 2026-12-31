# Bảo trì kỹ thuật PHTV

Tài liệu này ghi những quality gate có thể kiểm chứng từ repository và giới hạn
nợ kỹ thuật. Nó không thay thế [kiến trúc](ARCHITECTURE.md) hay
[quy trình kiểm thử](TESTING.md).

## Quality gates

| Phạm vi | Pull request | Nightly | Release |
| --- | --- | --- | --- |
| Metadata, privacy manifest, appcast | Bắt buộc | — | Bắt buộc |
| Dictionary source và generated binary | Bắt buộc | — | Bắt buộc |
| Debug build | Bắt buộc | — | — |
| Toàn bộ XCTest | Bắt buộc, không retry | Regression concurrency + Thread Sanitizer | Bắt buộc, không retry |
| Static analysis | Khi cần tại local | Bắt buộc | Khuyến nghị local trước tag |
| Developer ID, notarization, Sparkle signature | — | — | Bắt buộc |

## Ngân sách nợ kỹ thuật

Các giới hạn sau nằm trong `scripts/tools/repository_policy.swift` và chỉ được
phép đi xuống:

- tối đa **316** lời gọi `NSLog` cũ; code mới dùng `PHTVLogger`/`os.Logger` và
  không ghi dữ liệu do người dùng cung cấp;
- tối đa **16** khai báo `@unchecked Sendable`; mọi mutable state trong nhóm này
  phải được bảo vệ bởi cùng một lock hoặc executor;
- **0** `nonisolated(unsafe)`;
- mọi GitHub Action bên ngoài phải pin full commit SHA;
- không có link tài liệu local bị hỏng.
- không có local tool `.py` hoặc `.sh`; tooling trong repository dùng Swift.

Các con số là trần chống hồi quy, không phải mục tiêu cuối. Khi sửa một khu vực,
nên chuyển log cũ sang category phù hợp và thay `@unchecked Sendable` bằng actor,
immutable value hoặc type Sendable thực sự nếu không ảnh hưởng hot path.

## File lớn và ranh giới module

Không tách file chỉ để giảm số dòng. Ưu tiên refactor khi có test hành vi và một
ranh giới rõ:

1. pure decision/policy type có input-output xác định;
2. service sở hữu một tài nguyên như event tap, AX cache hoặc panel;
3. view section độc lập chỉ nhận state/action cần thiết;
4. dataset generated tách khỏi logic runtime.

Đường xử lý phím (engine, `PHTVEventCallbackService`, gửi chữ) có thêm ba điều kiện:

- không hỏi Accessibility, đĩa hay tiến trình khác khi câu trả lời không đổi cách xử
  lý phím; hỏi rồi thì nhớ lại;
- quyết định nằm trong giá trị thuần (`PHTVHotkey`, `PHTVInputStrategyService`), để
  test thử được mọi tổ hợp;
- sau khi sửa, chạy `scripts/dev.swift typing-test` và xem lại số liệu của
  `PHTVCallbackLatencyMonitor`. Mỗi phím mất khoảng 0,05 ms trong test (Apple M3 Max).

Tài liệu của engine: [ENGINE.md](ENGINE.md).

## Biểu tượng ứng dụng

`Apps/macOS/PHTV.icon` là tệp Icon Composer duy nhất của biểu tượng: chữ P
(`Assets/P.svg`) và ngôi sao (`Assets/Star.svg`) là hai lớp vector cùng một màu
vàng trên nền gradient đỏ. Sửa biểu tượng bằng Icon Composer, giữ định dạng
`.icon` để macOS 26 trở lên dựng đủ các kiểu Default, Dark, Clear và Tinted;
Xcode tự sinh `.icns` cho macOS cũ hơn.

`docs/images/icon.png` (README, trang web, ảnh quảng bá) được xuất từ chính tệp
này, không vẽ tay:

```bash
"$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" \
  Apps/macOS/PHTV.icon --export-image --output-file docs/images/icon.png \
  --platform macOS --rendition Default --width 1024 --height 1024 --scale 1
```

## Dependency và dịch vụ mạng

- Commit lockfile cùng thay đổi dependency.
- Review release notes/license, chạy full suite và [thử tự cập nhật
  thật](RELEASING.md#khi-nâng-sparkle) trước khi nâng Sparkle.
- Cập nhật `THIRD_PARTY_NOTICES.md`, `docs/PRIVACY.md` và privacy manifest trước
  khi thêm endpoint, SDK hoặc data collection.
- Public client identifier trong app không được mô tả như secret. Secret dùng để
  ký/notarize chỉ nằm trong GitHub environment/repository secrets.

## Rà soát định kỳ

### Bất biến nhập/xuất dữ liệu

Từ 3.6.2, [sao lưu](BACKUP.md) dùng schema có phiên bản, registry khóa/giá trị,
codec riêng và journal hoàn tác cả file/preferences. Khi thêm cài đặt, cập nhật
registry/validator và test round-trip sang kho trống; khi thêm kho dữ liệu,
đưa nó vào snapshot/giao dịch hoặc ghi rõ lý do không di động. Không bỏ qua lỗi
nguồn, không dùng đường dẫn từ archive làm đích ghi, không báo thành công nếu
chưa commit. Kiểm thử lỗi I/O và phục hồi gián đoạn bằng dữ liệu cô lập.

Mỗi minor release nên kiểm tra dependency, tài liệu tương thích và privacy. Mỗi
major release nên rà lại entitlement, deployment target, supported macOS matrix,
toàn bộ `@unchecked Sendable` và khả năng phục hồi từ bản public trước qua Sparkle.

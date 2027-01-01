# PHTV macOS Architecture

## Tổng quan

PHTV là bộ gõ tiếng Việt cho macOS, được xây dựng bằng Swift. Ứng dụng chạy như một menu bar app native, dùng CGEvent tap để nhận phím, engine Swift để xử lý tiếng Việt và Accessibility/TCC để commit chữ ổn định vào ứng dụng đích.

Đây là kiến trúc của ứng dụng PHTV cho macOS trong `Apps/macOS/`.

Project hiện chỉ còn:

- `PHTV` — app chính.
- `PHEngineTests` — test target cho engine, runtime policy và các regression quan trọng.

Target InputMethodKit thử nghiệm đã được gỡ bỏ; PHTV không cài thêm input source riêng vào `~/Library/Input Methods`.

## Cấu trúc thư mục

```text
Apps/macOS/PHTV/
├── App/                      # AppDelegate và vòng đời ứng dụng
├── Engine/                   # Engine xử lý tiếng Việt và Swift bridge exports
├── Input/                    # EventTap, Hotkey, xử lý phím đầu vào
├── Context/                  # App context, Spotlight detection, Smart Switch
├── System/                   # Permission, TCC, Safe Mode, binary integrity
├── Manager/                  # PHTVManager (public API + extensions)
├── Data/                     # Persistence, API clients, database
├── Models/                   # Value types và domain models
├── Resources/                # Từ điển, localization, assets
├── Services/                 # Business logic độc lập với UI (ClipboardMonitor, ClipboardHotkeyManager, ...)
├── State/                    # Observable state objects (SwiftUI)
├── UI/                       # SwiftUI views và components
└── Utilities/                # Tiện ích dùng chung (logger, cache, constants)

Apps/macOS/Tests/                    # XCTest regression tests
scripts/tools/                # Build-time tools (generate_dict_binary.swift, etc.)
```

## Luồng xử lý sự kiện

Mỗi phím đứng chờ ở đây trước khi tới ứng dụng, trên luồng riêng của event tap.

```text
CGEventTap (luồng riêng com.phamhungtien.phtv.eventtap)
  └─► PHTVEventCallbackService.handle
        ├─ phím do PHTV tự gửi, mất quyền, đang lau bàn phím ──► cho qua / chặn
        ├─ ứng dụng nào nhận phím?       PHTVAppContextService, PHTVCompatibilityProfileResolver
        ├─ phím tắt của PHTV?            PHTVHotkey ──► PHTVRuntimeUIBridgeService (luồng chính)
        ├─ phím US tương ứng             PHTVKeyboardLayout
        ├─ tiếng Anh: gõ tắt, viết hoa   engineHandleEnglishMode, PHTVEnglishCapitals
        └─ tiếng Việt: engineHandleEvent ──► PHTVEngineHookSnapshot
              ├─ không đổi gì ──► phím đi qua
              └─ có thay đổi  ──► PHTVCharacterOutputService
                    ├─ PHTVInputStrategyService  chọn cách sửa cho ứng dụng và ô này
                    ├─ PHTVFocusedText           sửa qua Accessibility (Spotlight…)
                    └─ PHTVKeyEventSenderService gửi Backspace và chữ
```

Quy tắc của đường này:

- **Không phím nào chờ ứng dụng chỉ để đi qua.** Đang gõ ở ô nào thì
  `PHTVFocusedPlace` hỏi Accessibility ở luồng khác ngay từ phím đầu tiên, rồi nhớ câu
  trả lời tới khi con trỏ có thể đã đi nơi khác. Tới lúc cần sửa chữ thì câu trả lời
  thường đã có; chưa có thì phím đó chờ tối đa 60 ms (250 ms ở trình duyệt vừa đổi ô).
- **Không gõ ký tự tạm ở nơi không có gợi ý.** Ký tự đó (U+202F) làm phần gợi ý sau
  con trỏ biến mất trước Backspace đầu tiên, nhưng cũng là thêm một chữ hiện ra rồi
  xoá đi mỗi lần bỏ dấu. `PHTVInputStrategyService.deletion` chỉ dùng nó ở thanh địa
  chỉ, bảng tính và ô một dòng của ứng dụng thường.
- **Một bản chụp cài đặt cho mỗi phím** (`PHTVRuntimeSettings`), nên một phím không
  bao giờ thấy nửa chừng một thay đổi.
- **Mỗi sự kiện tự nói phím bổ trợ nào đang giữ.** PHTV không tự nhớ, vì có lúc nó
  không thấy phím được nhả ra (ô mật khẩu, chuyển người dùng).
- **Đổi tiến trình nhận phím là bắt đầu từ mới**, dù ứng dụng được đưa ra trước bằng
  cách nào.
- `PHTVCallbackLatencyMonitor` đo thời gian giữ mỗi phím: một nửa số phím, 99% và phím
  lâu nhất kèm tên ứng dụng. Số liệu nằm trong báo cáo lỗi.

## Các lớp kiến trúc

### Engine/

Bộ máy gõ tiếng Việt, làm từ engine của [OpenKey](https://github.com/tuyenvm/OpenKey).
Nhận mã phím, trả về số chữ cần xoá và những chữ cần gõ. Chỉ dùng Foundation, không gọi
vào lớp nào khác, nên bàn phím iPhone/iPad dùng chung được.

**[ENGINE.md](ENGINE.md)** mô tả nguồn gốc, trạng thái, đường đi của phím, chính tả, từ
nước ngoài, định dạng từ điển và cách sửa. `PHTVEngineSessionService` và
`PHTVEngineStartupDataService` là phần khởi động của app Mac. `MacroTransferCodec` và
`BackupError` cũng chỉ dùng Foundation.

### Input/

Nhận phím:

- `PHTVEventTapService` — tạo, bật, tắt, dựng lại event tap trên luồng riêng
- `PHTVEventCallbackService` — quyết định cho mỗi sự kiện, xem luồng ở trên
- `PHTVEventTapHealthService`, `PHTVEventTapWatchdogService` — nhận ra tap bị tắt hoặc
  phím đi vòng qua tap, rồi dựng lại
- `PHTVCallbackLatencyMonitor` — thời gian giữ mỗi phím
- `PHTVHotkey` — phím tắt của PHTV dưới dạng giá trị: cài đặt lưu ra sao, khi nào là đã
  bấm. `PHTVModifierPresses` theo dõi phím bổ trợ bấm một mình
- `PHTVKeyboardLayout` — phím trên bàn phím US viết ra cùng ký tự (Dvorak, Colemak, AZERTY…)
- `PHTVLayoutCompatibilityService` — tự bật hỗ trợ bố cục khác US ở lần chạy đầu
- `PHTVInjectedTextService` — nhận ra chữ do ứng dụng khác tự gõ vào, để giữ nguyên
- `PHTVEnglishCapitals` — viết hoa đầu câu khi gõ tiếng Anh

Gửi chữ:

- `PHTVInputStrategyService` — chọn cách sửa chữ, chỉ là quyết định, không gửi gì
- `PHTVCharacterOutputService` — làm trên màn hình những gì engine đã làm với từ
- `PHTVKeyEventSenderService` — tạo và gửi sự kiện phím
- `PHTVFocusedText` — đọc và sửa chữ ở con trỏ qua Accessibility
- `PHTVTextOutputEncoder` — giải mã chữ của engine và chia khối Unicode
- `PHTVTransientTextInsertionService` — chèn cả đoạn dài qua clipboard cho trình soạn
  thảo làm rơi chuỗi phím dài
- `PHTVTimingService` — khoảng nghỉ giữa các phím

Sống chung với bộ gõ khác:

- `PHTVInputSourceControl`, `PHTVInputSourceLanguageService` — đọc, chọn bàn phím và bộ
  gõ của macOS, nhận ra bàn phím không phải Latin
- `PHTVVietnameseInputMethodGuard` — không để bộ gõ tiếng Việt khác gõ cùng lúc với
  PHTV: bộ gõ được chọn sau cùng thì gõ
- `PHTVStandInPolicy`, `PHTVStandInTypist` — khi macOS giữ phím vì Secure Input, nhờ bộ
  gõ của macOS gõ thay rồi trả bàn phím lại
- `PHTVKeyboardPulse` — cho ứng dụng đang mở nhận bộ gõ mới ngay

### Context/

- `PHTVAppContextService` — ứng dụng nào nhận phím
- `PHTVAppDetectionService` — nhận dạng ứng dụng theo bundle ID, địa chỉ và tiêu đề
- `PHTVCompatibilityProfileResolver` — tất cả những gì cần biết về một ứng dụng, tra một
  lần rồi nhớ. Nhận ra cả các trình soạn mã làm từ VS Code
- `PHTVFocusedPlace` — đang gõ ở đâu: văn bản thường, thanh địa chỉ, ô tìm kiếm như
  Spotlight, terminal trong trình soạn mã, phiên Claude Code, bảng tính, code block
- `PHTVNotionCodeBlock` — dấu hiệu của code block trong Notion
- `PHTVTextFocusSessionService` — đổi ô nhập trong cùng ứng dụng (Final Cut Pro)
- `PHTVTypingPlaceInspector` — đang gõ ở ô thường, ô mật khẩu hay không rõ
- `PHTVSmartSwitchRuntimeService`, `…PersistenceService`, `…BridgeService` — nhớ
  Việt/Anh và bảng mã theo ứng dụng

### System/
- `PHTVTypingPermission.swift` — Nơi duy nhất trả lời PHTV có quyền gõ hay chưa (thiếu, chỉ vài ứng dụng, đủ)
- `PHTVKeyboardTapSelfTest.swift` — Gửi một phím có đánh dấu qua tap riêng để biết macOS có thật sự giao phím không
- `PHTVRecentPermissionRequest.swift` — Nhớ lần xin quyền gần nhất, để PHTV còn nằm trong menu + của macOS 27.3
- `PHTVSystemSettingsLabels.swift` — Đọc tên nút của System Settings theo ngôn ngữ máy
- `PHTVSystemSettingsWindowTracker.swift` — Nhận ra người dùng đang ở bước nào qua kích thước và vị trí cửa sổ
- `PHTVInstallLocation.swift` — Đề nghị chuyển PHTV ra khỏi DMG vào Applications
- `PHTVSheetQuitPolicy.swift` — Cho phép thoát PHTV khi một sheet đang mở
- `PHTVPermissionService.swift` — Kiểm tra AX trust và readiness của active event tap
- `PHTVTCCMaintenanceService.swift` — Query/reset TCC entry, restart `tccd` khi cần
- `PHTVTCCNotificationService.swift` — Lắng nghe thay đổi TCC và kích hoạt recovery
- `PHTVBinaryIntegrityService.swift` — Kiểm tra tính toàn vẹn binary
- `PHTVCacheStateService.swift` — Nhớ các câu trả lời của macOS mà một phím sẽ phải chờ
- `PHTVRuntimeUIBridgeService.swift` — Đưa quyết định từ luồng của event tap sang luồng chính
- `PHTVConvertToolTextConversionService.swift` — Convert bảng mã
- `PHTVAX.swift` — Đọc những gì ứng dụng khác nói về cửa sổ và ô nhập, có giới hạn thời gian chờ
- `PHTVAccessibilityService.swift` — Mở System Settings đúng mục
- `PHTVCliProfileService.swift` — Gõ vào terminal nhanh tới mức nào (Terminal, IDE, Claude Code)
- `PHTVSecureInputMonitor.swift`, `PHTVSecureInputService.swift` — Ứng dụng nào đang giữ Secure Input

### Manager/
`PHTVManager` là public API cho AppDelegate và Settings. Chia thành các extension:
- `PHTVManager+PublicAPI` — API công khai
- `PHTVManager+RuntimeState` — Runtime state bridge
- `PHTVManager+SettingsLoading` — Load settings
- `PHTVManager+SettingsToggles` — Toggle settings
- `PHTVManager+SystemUtilities` — Tiện ích hệ thống

### App/
AppDelegate được chia thành nhiều extension:
- `AppDelegate+Lifecycle` — applicationDidFinishLaunching, terminate
- `AppDelegate+Accessibility` — Runtime permission monitoring, event tap recovery, relaunch policy
- `AppDelegate+PermissionFlow` — Hỏi quyền khi thiếu; System Settings chỉ mở khi người dùng bấm
- `AppDelegate+InputSourceMonitoring` — Theo dõi input source
- `AppDelegate+AppMonitoring` — NSWorkspace notifications
- `PHTVTemporarySettings` — Giữ lựa chọn của người dùng khi quy tắc ứng dụng tạm đổi ngôn ngữ
- v.v.

### UI/
SwiftUI views nhận state từ `State/` và gọi action qua `Services/`.
`PermissionGuide/` là hướng dẫn cấp quyền: `PermissionGuideFlow` giữ các bước
theo phiên bản macOS, `PermissionGuideScene` vẽ hình, `PermissionGuidePanel` là
bảng đặt cạnh System Settings và `PermissionGuideController` đi theo người dùng.
`SystemSettingsView`/`MacroSettingsView` phụ trách hộp thoại và refresh runtime;
`SettingsBackupSchema`, `SettingsBackupService` và `MacroTransferCodec` sở hữu
validation, codec, sao lưu và giao dịch persistence có journal/rollback.

Cửa sổ Cài đặt chỉ mở khi có người mở PHTV. SwiftUI mặc định mở cửa sổ đầu tiên
mỗi lần ứng dụng khởi động, trừ lúc đăng nhập máy, nên scene của cửa sổ này dùng
`opensOnlyWhenAsked()` và PHTV tự quyết định:

- `PHTVLaunchReason` phân biệt người dùng tự mở, macOS mở lúc đăng nhập, và PHTV
  tự mở lại sau khi cập nhật hay được cấp quyền.
- Trước khi thoát để mở lại, PHTV để lại `PHTVRestartNote`: cửa sổ đang dùng thì
  lần chạy sau mở lại, còn không thì chạy lặng lẽ.
- PHTV đang chạy mà được mở lần nữa: cửa sổ hiện khi PHTV được đưa ra trước, không
  hiện khi bị mở trong nền (`open -g`).

## Khôi phục từ và persistence

`InputMethodState` lưu công tắc và `AutoRestoreEnglishMode`; manager đồng bộ
sang runtime. Mặc định là `englishOnly`. Chế độ `nonVietnamese` dùng từ điển
Việt để quyết định ở Space/dấu ngắt từ.

Từ nước ngoài hiện đúng như đã gõ ngay trong lúc gõ khi các phím không còn ghép
được thành tiếng Việt; từ còn ghép được thì đợi đến lúc hết từ. Cách quyết định
nằm ở [ENGINE.md](ENGINE.md#từ-nước-ngoài).

Backup `3.0` lấy registry từ defaults khởi tạo và bổ sung các cài đặt di động;
macro, quy tắc ứng dụng, Clipboard và dữ liệu ghi nhớ dùng các phần typed.
Ảnh/file cache được đóng gói, nhập tạo đường dẫn cache mới. Journal phục hồi
trước `AppState.shared` khi khởi động; ghi lỗi hoàn tác cả file và preferences.
Xuất riêng Gõ tắt giữ nguyên `MacroItem`. Vẫn đọc backup `1.0`/`2.0`.
Xem phạm vi và ranh giới tại [BACKUP.md](BACKUP.md).

## Runtime Permission Flow

PHTV chỉ cần một quyền macOS: **Trợ năng** trên macOS 26 trở xuống, **Device Control and Data Access** trên macOS 27.0–27.2 hoặc **System & App Protection Override** trên macOS 27.3+. Đây là cùng một Accessibility/AX TCC service. Mọi nơi hỏi quyền đều qua `PHTVTypingPermission`.

Từ macOS 27.3, `AXIsProcessTrusted()` trả lời đúng cả khi người dùng chỉ cho vài ứng dụng (“Choose Apps”): tap vẫn tạo được nhưng không nhận phím nào. `PHTVTypingPermission` vì thế hỏi thêm về quyền cho mọi ứng dụng. Câu trả lời “chỉ vài ứng dụng” chưa đủ để dừng gõ; PHTV chỉ tin khi `PHTVKeyboardTapSelfTest` cũng không nhận được phím hai lần liên tiếp.

macOS 27.3 không còn hộp thoại xin quyền, công tắc hay kéo thả. Lời gọi `AXIsProcessTrustedWithOptions` với tùy chọn prompt chỉ đưa PHTV vào mục “Recently Requested” của menu +. macOS giữ một ứng dụng ở đó 8 phút kể từ lần xin gần nhất; khi không còn ứng dụng nào thì nút + bỏ qua menu và mở thẳng cửa sổ chọn tệp. `PHTVRecentPermissionRequest` nhớ lần xin gần nhất để PHTV xin lại sau 5 phút khi bảng hướng dẫn còn mở, còn hình và chữ của bước 1 đổi theo cửa sổ macOS thật sự mở ra.

Mọi truy vấn AX đi qua `PHTVAXQueryGate`: không gửi khi chưa có quyền, và không bao giờ nhắm vào chính cửa sổ của PHTV, vì AppKit trả lời truy vấn tới tiến trình của mình ngay trên event-tap thread và crash.

PHTV dùng active `.defaultTap` tại `.cgSessionEventTap`. AX trust chỉ cho phép thử; probe và production tap đều phải tạo, gắn run loop và enable thành công thì mới sẵn sàng.

`PHTVTypingRuntimeHealthSnapshot` gom trạng thái runtime thành các phase:

- `accessibilityRequired`
- `waitingForEventTap`
- `relaunchPending`
- `ready`

Các phase này là nguồn sự thật cho onboarding, Settings status card, menu bar và bug report.

Khi người dùng bấm mở System Settings, `PermissionGuideController` mở đúng pane, đặt bảng hướng dẫn cạnh cửa sổ và theo dõi 300 ms một lần:

- Bước hiện tại suy ra từ danh sách cửa sổ trên màn hình (`CGWindowListCopyWindowInfo`, chỉ vị trí và kích thước, không cần quyền nào).
- Có quyền thì tap khởi động ngay trong tiến trình đang chạy. PHTV chỉ tự mở lại khi tự kiểm tra vẫn không nhận được phím.
- Bảng tự ẩn khi người dùng chuyển sang ứng dụng khác.

`tccutil reset Accessibility <bundleID>` chỉ chạy khi người dùng bấm làm lại từ đầu. Ngay sau khi khởi động máy macOS có thể trả lời Denied dù quyền vẫn còn; tự reset lúc đó sẽ làm mất quyền thật.

## Quy tắc thiết kế

1. **Phân lớp theo trách nhiệm** — Engine, Input, Context, System, UI và Manager được tách rõ để giới hạn phạm vi thay đổi.
2. **Engine chỉ có một cửa** — phần còn lại của app gọi engine qua các hàm `engine…` của `PHTVSharedEngine` và đọc cài đặt qua `PHTVEngineRuntimeFacade`. Quyết định thuần (chọn cách gửi, phím tắt nào đã bấm) là giá trị, để test thử được mọi trường hợp.
3. **Actor ownership rõ ràng** — UI/AppDelegate dùng `@MainActor`; EventTap và background I/O chỉ hop về main actor tại ranh giới cần thiết.
4. **Locked state box** — Mọi type `@unchecked Sendable` chứa mutable state phải có cùng một `NSLock` hoặc executor bảo vệ toàn bộ lần đọc/ghi. Không thêm `@unchecked Sendable` chỉ để tắt cảnh báo Swift 6.
5. **Không có global state không bảo vệ** — repository policy không cho thêm
   `nonisolated(unsafe)`; state dùng qua actor hoặc state box có lock.
6. **Xcode tự phát hiện file** qua `PBXFileSystemSynchronizedRootGroup` cho app và test target hiện có. Khi thêm hoặc xoá target, vẫn cần cập nhật `.xcodeproj` rõ ràng.

## Dữ liệu và mạng

Đường xử lý phím, macro và dictionary chạy local. Sparkle cùng Klipy là hai ranh giới mạng chính; mọi thay đổi endpoint hoặc dữ liệu gửi đi phải cập nhật `PrivacyInfo.xcprivacy` và [PRIVACY.md](PRIVACY.md). Không log nội dung phím gõ, clipboard, macro expansion hoặc từ khóa tìm kiếm online.

## Build

```bash
# Mở project
open Apps/macOS/PHTV.xcodeproj

# Kiểm tra môi trường local
scripts/dev.swift env-check

# Build từ command line
scripts/dev.swift build

# Chạy regression tests
scripts/dev.swift engine-test

# Chạy toàn bộ test target
scripts/dev.swift test

# Release build và static analysis
scripts/dev.swift release-build
scripts/dev.swift analyze
```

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

```
CGEventTap (dedicated event-tap thread/run loop)
    └─► Input/PHTVEventCallbackService
            ├─► Context/PHTVEventContextBridgeService  (AX context)
            ├─► Input/PHTVHotkeyService                (hotkey check)
            ├─► Engine/PHTVEngineCore (vKeyHandleEvent) (xử lý tiếng Việt)
            └─► Input/PHTVCharacterOutputService        (commit kết quả)
```

## Các lớp kiến trúc

### Engine/
Engine xử lý tiếng Việt viết bằng Swift. Nhận keycode và trả về chuỗi kết quả. Runtime state được quản lý bởi `PHTVEngineRuntimeFacade`; các entry point ổn định cho tầng runtime được khai báo trong `PHTVEngineBridgeExports.swift` và các service bridge chuyên trách.

- `PHTVEngineCore.swift` — Logic xử lý key event, tone/mark/session
- `PHTVEngineSessionService.swift` — Khởi động engine (`boot()`), quản lý session
- `PHTVEngineDataBridge.swift` — Đọc kết quả xử lý từ engine
- `PHTVEngineRuntimeFacade.swift` — Facade cho runtime state
- `PHTVEngineStartupDataService.swift` — Load startup data từ UserDefaults
- `PHTVDictionaryTrieBridge.swift` — Dictionary trie (English/Vietnamese), mức thông dụng của từ tiếng Anh
- `PHTVVietnameseSyllable.swift` — Âm đầu và vần tiếng Việt, một chuỗi chữ có thể là âm tiết hay không
- `PHTVAutoEnglishRestoreBridge.swift` — Auto-English restore detector
- `PHTVEngineBridgeExports.swift` — Entry points dùng chung giữa engine và runtime

Engine chỉ dùng Foundation và không gọi vào Input/, Context/, System/ hay UI/; riêng `PHTVEngineSessionService.swift` và `PHTVEngineStartupDataService.swift` là phần khởi động của app. Khi sửa engine, phần cần AppKit hoặc Accessibility đặt ở tầng gọi engine (ví dụ ghi macro qua AX nằm trong `PHTVCharacterOutputService`). `MacroTransferCodec` và `BackupError` cũng chỉ dùng Foundation.

### Input/
- `PHTVEventTapService.swift` — Tạo, bật, tắt CGEventTap
- `PHTVEventCallbackService.swift` — Callback chính xử lý key event
- `PHTVEventTapHealthService.swift` — Giám sát và tái tạo tap khi cần
- `PHTVCharacterOutputService.swift` — Commit chuỗi ra ứng dụng đích
- `PHTVKeyEventSenderService.swift` — Gửi CGEvent key
- `PHTVSendSequenceService.swift` — Gửi từng ký tự theo thứ tự
- `PHTVInputStrategyService.swift` — Chọn chiến lược output (AX vs CGEvent)
- `PHTVTimingService.swift` — Điều chỉnh timing delay
- `PHTVHotkeyService.swift` — Xử lý hotkey chuyển ngôn ngữ
- `PHTVInputSourceLanguageService.swift` — Phát hiện ngôn ngữ input source
- `PHTVInputSourceControl.swift` — Đọc, chọn, bật và tắt bàn phím, bộ gõ của macOS
- `PHTVVietnameseInputMethodGuard.swift` — Không để bộ gõ tiếng Việt khác gõ cùng lúc với PHTV: bộ gõ được chọn sau cùng thì gõ
- `PHTVStandInPolicy.swift` — Khi nào nhờ bộ gõ của macOS gõ thay (macOS giữ phím vì Secure Input)
- `PHTVStandInTypist.swift` — Chọn bộ gõ đó, trả bàn phím lại, dọn những gì đã bật
- `PHTVKeyboardPulse.swift` — Cho ứng dụng đang mở nhận bộ gõ mới ngay
- `PHTVInjectedTextService.swift` — Nhận ra chữ do ứng dụng khác tự gõ vào, để giữ nguyên
- `PHTVLayoutCompatibilityService.swift` — Hỗ trợ Dvorak, Colemak, v.v.

### Context/
- `PHTVEventContextBridgeService.swift` — Lấy AX context của cửa sổ đang focus
- `PHTVAppContextService.swift` — Bundle ID, smart switch context
- `PHTVAppDetectionService.swift` — Nhận dạng loại ứng dụng
- `PHTVSpotlightDetectionService.swift` — Phát hiện Spotlight đang mở
- `PHTVTypingPlaceInspector.swift` — Đang gõ ở loại ứng dụng và ô nào (ô thường, ô mật khẩu, không rõ)
- `PHTVSmartSwitchRuntimeService.swift` — Smart Switch state transitions
- `PHTVSmartSwitchPersistenceService.swift` — Lưu trữ Smart Switch state
- `PHTVSmartSwitchBridgeService.swift` — Bridge cho Smart Switch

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
- `PHTVCacheStateService.swift` — Cache state
- `PHTVConvertToolTextConversionService.swift` — Convert bảng mã
- `PHTVAccessibilityService.swift` — AX API và mở System Settings đúng mục
- `PHTVCliProfileService.swift` — CLI profile (ổn định Terminal/IDE/Claude Code)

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

Từ nước ngoài cũng hiện đúng như đã gõ ngay trong lúc gõ, khi cả hai điều sau
đúng (`chooseReading`):

1. Không phím nào gõ thêm biến được từ đó thành một âm tiết tiếng Việt nữa
   (`PHTVVietnameseSyllable.canBegin`): "yếtr", "ưin", "cảd".
2. Có từ tiếng Anh thông dụng, hoặc từ người dùng tự thêm, bắt đầu bằng các phím
   đã gõ (`phtvDictionaryBeginsCommonEnglishWord`).

Từ lúc đó một engine thứ hai (`composedReading`) vẫn ghép cùng các phím ở phía
sau. Nếu cách đọc tiếng Việt đúng trở lại ("nexts" là "nét") thì từ đổi lại.
Backspace bỏ phím cuối cùng với những gì phím đó đã đổi.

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
2. **Bridge ổn định** — Engine giao tiếp qua các API bridge (`phtvEngine*`, `phtvRuntime*`, `phtvDictionary*`) để giữ ranh giới rõ ràng giữa các lớp.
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

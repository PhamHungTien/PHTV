# Ma trận tương thích PHTV

Tài liệu này phân biệt rõ kiểm thử tự động với xác nhận thủ công. Có test policy
không đồng nghĩa đã tương tác thực tế với mọi phiên bản ứng dụng bên thứ ba.

## Nhóm ứng dụng quan trọng

| Nhóm | Trường hợp đại diện | Bằng chứng tự động | Kiểm tra thủ công trước release |
| --- | --- | --- | --- |
| Terminal/CLI | Terminal, iTerm2, Warp, terminal tích hợp trong VS Code, Cursor và JetBrains | `CliProfileServiceTests`, `CompatibilityProfileResolverTests`, `TypingPipelineTests` | Telex/VNI, Backspace, lệnh dài, Claude Code |
| Trình soạn mã | VS Code và các bản làm từ nó, IntelliJ IDEA, Android Studio | Không coi editor là CLI; regression test cho profile | Không xuất hiện INSERT/DELETE, terminal tích hợp vẫn dùng CLI |
| TeXstudio | QEditor, bundle ID `texstudio` | `EngineRegressionTests/testIssue224*`, `TeXstudioUnicodeEventTests` | VNI `A44`, huỷ/đổi dấu liên tiếp, Unicode tổ hợp, macro và nội dung trước con trỏ |
| Notion | App native, Firefox, Chrome/Safari | `NotionCodeBlockPolicyTests`, strategy tests | Văn bản thường và code block, URL workspace thật |
| Chat/Electron | Zalo, Microsoft Teams, Slack, Discord | Text Replacement/strategy/profile tests | Chat, search box, macro ngắn và Unicode dài |
| AI web chat | Kimi, Grok, Gemini và các trang tương tự | Text Replacement host/title policy tests | Shortcut native trong ô chat, không lặp hoặc mất phần đầu nội dung |
| Trình duyệt/editor web | Firefox, Chrome, Safari, Edge | Browser/address-bar và compatibility strategy tests | Address bar, form, contenteditable, autocomplete |
| Google Workspace | Sheets, Docs | Google Sheets context và backspace-plan tests | Autocomplete, `dd`, macro, chuyển ô |
| Video editor | DaVinci Resolve | Bundle/profile low-latency tests | Space playback và ô title/subtitle |
| Floating panels | Clipboard History, PHTV Picker | Hotkey/panel lifecycle logic tests | Mở/đóng nhanh, đổi panel, nhiều màn hình, mất focus |
| Input source khác Latin | Trung, Nhật, Hàn và các layout khác | Menu bar/input-source policy tests | Icon macOS, fallback E, khôi phục Việt/Anh |
| Bộ gõ tiếng Việt của macOS | Telex, Simple Telex, VNI, VIQR đang được chọn | `VietnameseInputMethodGuardTests` | Chọn trong macOS: bộ gõ của macOS gõ, PHTV nhường, bàn phím không bị đổi. Mở PHTV, bật Tiếng Việt hoặc bấm **Gõ lại bằng PHTV**: bàn phím về ABC, Safari gõ `baos tieenf` ra `báo tiền` |
| macOS giữ phím (Secure Input) | Trình duyệt không nhả ô mật khẩu, màn hình khoá, Terminal bật Secure Keyboard Entry | `StandInTypistTests`, `TypingPlaceInspectorTests` | Gõ trong Zalo, Chrome, TextEdit khi một ứng dụng khác giữ phím: có dấu sau vài chữ, hết giữ phím thì về ABC; ô mật khẩu nhận đúng phím đã gõ |
| Công cụ tự gõ chữ vào ô nhập | Espanso, KeePassXC, ứng dụng đọc chính tả | `TypingPipelineTests/testTextFromAnotherProgramStaysAsItIs` | Chữ được chèn giữ nguyên trong ô thường và Terminal, gõ tiếp vẫn có dấu |
| Máy ảo Winport | Windows và Linux trong cửa sổ của Winport, bundle ID `com.phamhungtien.Winport*` | `TypingPipelineTests/testSuggestionsInsideAVirtualMachine`, `TypingPipelineTests/testAWordGoesIntoAVirtualMachineAtOnce`, `CompatibilityStrategyTests/testVirtualMachinesAreToldApart`, `TypingPlaceInspectorTests` | Trong Windows: hộp Run, thanh địa chỉ Edge, Notepad, macro nhiều dòng; màn hình đăng nhập và trò chơi nhận đúng phím, menu PHTV không báo lỗi |

## Cấu hình gõ tối thiểu

Mỗi bản release cần lấy mẫu các tổ hợp sau:

- Telex, Simple Telex 1/2 và VNI.
- Unicode, Unicode Compound và ít nhất một bảng mã legacy.
- Chính tả cũ/mới, kiểm tra chính tả bật/tắt, Quick Telex bật/tắt.
- chữ thường, Title Case, Shift và Caps Lock.
- Space, dấu câu, Enter, Tab, Backspace và phím điều hướng.
- US, Dvorak hoặc Colemak nếu thay đổi layout mapping.
- Khôi phục từ: tắt, Chỉ tiếng Anh và Không phải tiếng Việt. Thử `dudowjc` →
  `được`, `truowfng`/`truowngf` → `trường`, `Erling Haaland`, Space/dấu câu;
  `yesterday`, `window` hiện đúng từng phím, `card` rồi Backspace là `cả`.

## PHTV hỏi ứng dụng khi nào

Phím thường không chờ Accessibility của ứng dụng nào. Phím đầu tiên ở một chỗ mới
khiến PHTV hỏi ở luồng khác, và câu trả lời được nhớ tới khi con trỏ có thể đã đi nơi
khác: bấm chuột, đổi ứng dụng, mũi tên, Tab, Return, Esc, phím tắt. Sau đó PHTV hỏi
lại mỗi 2 giây, hoặc mỗi 0,15 giây trong giây đầu tiên, ở ô tìm kiếm và ở Notion.

| Hỏi gì | Ở đâu | Vì sao |
| --- | --- | --- |
| Đây có phải thanh địa chỉ không | trình duyệt | trình duyệt điền tiếp địa chỉ, Backspace đầu tiên xoá phần đó thay vì chữ |
| Ô này nhiều dòng hay nằm trong trang web | mọi ứng dụng, trừ loại làm từ Chromium | ở đó không có gì được điền tiếp, nên không cần ký tự tạm |
| Có phải Spotlight hay ô tìm kiếm không | ứng dụng thường | ô đó bỏ qua phím do chương trình gửi, phải sửa qua Accessibility |
| Đang ở terminal hay ở mã | VS Code và các bản làm từ nó, JetBrains, Xcode… | terminal cần nhịp gửi riêng, còn editor coi nhịp đó là INSERT/DELETE |
| Có phải Claude Code không | terminal | nó vẽ lại dòng nhập sau mỗi phím |
| Có phải code block, bảng tính không | Notion, Google Sheets | ô đó làm rơi phím xoá đến nhanh |

Chỉ phím sửa chữ mới cần câu trả lời. Nếu lúc đó chưa có, phím chờ tối đa 60 ms, hoặc
250 ms khi vừa sang ô khác trong trình duyệt. Terminal nằm trong một **trang web**
được coi như mọi ô nhập khác của trang. Ứng dụng trả lời Accessibility chậm (DaVinci
Resolve, máy ảo) không bao giờ bị hỏi khi đang gõ.

## Ký tự tạm

Nhiều ô điền tiếp phần còn lại của một từ đã gõ trước đó, và Backspace đầu tiên xoá
phần đó thay vì xoá chữ: `dd` ra `dđ`. Vì vậy trước khi xoá, PHTV gõ một ký tự tạm
(U+202F) rồi xoá nó cùng với chữ. Cái giá là mỗi lần bỏ dấu có thêm một chữ hiện ra
rồi mất. Ứng dụng vẽ chậm thì người gõ thấy chữ nhảy qua nhảy lại, ở cuối dòng còn
nhảy xuống dòng dưới.

Tới 3.7.29 PHTV gõ ký tự tạm ở hầu hết mọi nơi ngoài trang web. Nay nó chỉ còn ở:

- thanh địa chỉ của trình duyệt và Google Sheets;
- Excel, Numbers, LibreOffice, WPS và những ứng dụng có ô điền tiếp cả trong văn bản
  nhiều dòng (`completesInTexts`);
- ô một dòng của ứng dụng thường (tên tệp, người nhận, tiêu đề lịch) và ô không có
  thông tin gì qua Accessibility;
- máy ảo, vì không biết bên trong đang mở gì.

Không còn ở: ứng dụng làm từ Chromium và Electron (Zalo, Messenger, Claude, Slack,
VS Code…), terminal, văn bản nhiều dòng (TextEdit, Notes, Pages, Word) và trang web.
PHTV nhận ra ứng dụng làm từ Chromium bằng chính các tệp bên trong nó
(`PHTVChromiumApps`), không cần danh sách.

Gợi ý chữ xám của macOS (**Show inline predictive text**) không cần ký tự tạm. Thử
ngày 2027-01-01 trên macOS 27.3.1, `NSTextView` đang hiện gợi ý “help” sau chữ “h”:
phím xoá đầu tiên làm gợi ý biến mất và xoá đúng chữ “h”.

Cái giá của ký tự tạm trong một ứng dụng mất 30 ms cho mỗi phím, gõ 22 phím mỗi giây
(WKWebView, cùng một câu): 142 phím thành 233 sự kiện, chữ cuối hiện ra trễ 1,3 giây.
Không có nó: 177 sự kiện, trễ 0,04 giây.

## Bộ gõ tiếng Việt của macOS

macOS chuyển mọi phím qua bộ gõ đang được chọn, chạy ở tiến trình khác. Phím
xoá và chữ thường do PHTV gửi cũng đi đường đó (khoảng 5–8 ms), còn chữ có dấu
thì không. Ô nhập AppKit chờ từng phím nên vẫn đúng, nhưng trang web WebKit nhận
phím theo thứ tự xử lý xong: chữ có dấu vào trước rồi bị phím xoá xoá mất.

Tái hiện ngày 2026-12-22 trên macOS 27.3.1 (26C91), WKWebView, chuỗi phím giống
PHTV gửi trong Safari, bộ gõ Simple Telex của macOS đang bật: `báo tiền` ra
`bao tiin` (gửi từng phím) hoặc `bao tien` (gửi cả cụm). Với bàn phím ABC, hoặc
khi bàn phím được chuyển về ABC ngay sau chữ đầu tiên, kết quả đúng.

Từ 3.7.20 tới 3.7.23, PHTV luôn kéo bàn phím về ABC, kể cả khi macOS đang giữ
phím và PHTV không gõ được: máy không còn bộ gõ nào gõ được tiếng Việt. Từ
3.7.24, bộ gõ được chọn sau cùng là bộ gõ gõ.

## Khi macOS giữ phím

Lúc Secure Input bật, event tap không nhận được phím, nhưng bộ gõ của macOS thì
có. `PHTVStandInTypist` chọn bộ gõ đó thay cho PHTV rồi trả bàn phím lại. Đo ngày
2026-12-27 trên macOS 27.3.1 (26C91), một tiến trình khác giữ Secure Input:

- Ứng dụng đang mở chỉ nhận bộ gõ mới sau khi cửa sổ mất bàn phím hơn 0,25 giây:
  230 ms trở xuống lúc được lúc không, từ 260 ms lần nào cũng được. Vì vậy
  `PHTVKeyboardPulse` giữ bàn phím 0,35 giây rồi gửi lại những phím gõ trong lúc
  đó. Chuyển về ABC thì có tác dụng ngay.
- Bộ gõ của macOS thêm dấu cả trong ô mật khẩu của AppKit và WebKit (`passwoord`
  ra `passưoord`), và khi ứng dụng khác đang giữ Secure Input thì macOS không báo
  gì về ô đó. PHTV nhận ra ô mật khẩu qua Accessibility và trả bàn phím về ABC.
- Chromium không đưa phím trong ô mật khẩu cho bộ gõ nào, kể cả khi mật khẩu đang
  hiện (`-[RenderWidgetHostViewCocoa inputContext]`), nên Chrome, Edge, Cốc Cốc,
  Zalo và ứng dụng Electron không cần Accessibility.

## TeXstudio — hồi quy #224

TeXstudio có quy tắc riêng trong
[QEditor::keyPressEvent](https://github.com/texstudio-org/texstudio/blob/4.9.7/src/qcodeedit/lib/qeditor.cpp):
bỏ qua sự kiện phím có phần văn bản dài hơn một UTF-16 unit. Vì vậy chuỗi khôi
phục `A4` cần được gửi thành các ký tự riêng. Quy tắc này chỉ áp dụng cho bundle
`texstudio`; không suy rộng thành lỗi của mọi ứng dụng Qt.

Các bước kiểm tra lại trước release:

1. Chọn VNI, gõ `prefix A4` rồi thêm `4`: lần lượt nhận `prefix Ã` và
   `prefix A4`. Gõ tiếp ` a1` phải nhận `prefix A4 á`.
2. Huỷ lần lượt năm dấu với `a11 a22 a33 a44 a55`, rồi thử chữ hoa. Nội dung
   phía trước phải còn nguyên. Thử thêm `dang9 di9 an8 ha3`.
3. Lặp lại với Unicode/Unicode tổ hợp, bật/tắt gõ từng bước và tuỳ chọn sửa lỗi
   gợi ý trình duyệt. Với Telex và Simple Telex 1/2, thử `Ass as` → `As á`.
4. Gán macro tiếng Việt dài hơn 16 ký tự, mở rộng rồi gõ tiếp một từ có dấu;
   chuỗi macro phải đầy đủ và không bị lần đổi dấu sau xoá lấn.

Xác nhận ngày 2026-09-07: TeXstudio 4.9.7, macOS 27.0 beta (26A5425a), arm64.
Harness gọi engine, strategy, output và sender của bản PHTV vừa build, gửi sự
kiện vào TeXstudio thật rồi so sánh tệp `.tex` do ứng dụng lưu: **64/64 tình
huống đạt**. Đường gửi cũ đã tái hiện việc mất `A4` trước khi áp dụng bản sửa.
Đây là bằng chứng cho môi trường trên, không thay thế kiểm tra các phiên bản
macOS/TeXstudio khác trước release.

## Nền tảng

CI chạy trên macOS runner hiện hành. Trước một bản lớn hoặc thay đổi EventTap/TCC,
nên xác nhận thủ công trên:

- macOS 14 (minimum deployment target);
- macOS stable mới nhất;
- macOS beta đang được dự án hỗ trợ;
- Apple Silicon;
- Intel khi có thay đổi packaging, Sparkle hoặc mã phụ thuộc kiến trúc.

## Ghi kết quả

Trong pull request hoặc issue, ghi version chính xác của macOS, PHTV và ứng dụng
đích; chip; kiểu gõ; bảng mã; cấu hình liên quan; bước tái hiện và video nếu lỗi
phụ thuộc timing. Không đánh dấu “đã hỗ trợ” chỉ dựa trên bundle ID hoặc suy luận
từ ứng dụng tương tự.

# Changelog

All notable changes to PHTV will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Từ tiếng Anh không còn hiện sai dấu lúc đang gõ. Cả bộ máy gõ và đường đi của
một phím cũng được viết lại cho gọn, nhanh và ít lỗi hơn. Cách gõ tiếng Việt giữ
nguyên, đã so lại từng chữ với bản cũ trên toàn bộ từ điển.

**Từ tiếng Anh**

- Từ tiếng Anh hiện đúng như bạn gõ ngay từ lúc gõ (#249). Trước đây "yesterday"
  hiện "yếtrday" cho tới khi bấm dấu cách.
- Lỡ tay một phím thì bấm Backspace, từ trở lại như trước phím đó: "card" bớt "d"
  là "cả".
- Từ có số ở cuối như "work1" không còn mất số khi được trả lại.
- Lựa chọn trả lại từ sai chính tả giờ có tác dụng cả ở dấu câu, không chỉ ở dấu
  cách.

**Gõ**

- Shift + Return, Shift + Tab hay Option + mũi tên ngay sau một từ vừa được sửa
  giờ giữ đúng tác dụng. Trước đây Shift + Return để xuống dòng có thể gửi luôn
  tin nhắn.
- Đang giữ phím tạm tắt tiếng Việt: chữ hoa và dấu câu ra đúng, Option + mũi tên
  nhảy cả từ như thường. Dùng một phím cho cả việc này và việc trả lại chữ đã gõ
  thì tiếng Việt không còn bị tắt luôn.
- Caps Lock không còn biến số và dấu câu thành ký tự của Shift.
- Phím tắt có Command hay Control cùng dấu câu không còn làm bung gõ tắt hoặc đổi
  từ vừa gõ.
- Gõ dấu được ngay sau dấu ngoặc. ESC trả lại đúng chữ hoa và số.
- Viết hoa đầu câu nhận ra câu mới cả sau khi bấm chuột vào cuối đoạn, và sau dấu
  ngoặc kép đóng.
- Bàn phím không phải US (Pháp, Đức…): dấu câu ra đúng ký tự.
- Bảng mã TCVN3, VNI Windows và Unicode tổ hợp: xoá đúng số chữ sau khi một từ
  được trả lại, kể cả trong Terminal.

**Gõ tắt**

- Gõ tắt lấy nội dung clipboard dán ra được trở lại. Bộ đếm không còn nhảy hai số
  một lần, nội dung ngẫu nhiên không còn bị cắt.
- Ứng dụng tắt gõ tắt có hiệu lực ngay từ phím đầu tiên.

**Phím tắt của PHTV**

- Phím tắt chỉ gồm một phím (như Option) chỉ chạy khi bạn bấm riêng phím đó,
  không còn chạy khi nó là một phần của phím tắt khác.
- Chọn "Command phải" để mở PHTV Picker thì chỉ phím bên phải mở, kể cả sau khi
  khởi động lại.

**Nhanh hơn**

- Phím thường không còn phải chờ ứng dụng đang mở. Trước đây ở nhiều ứng dụng,
  mỗi phím PHTV hỏi ứng dụng tới vài chục lần, nên ứng dụng bận là chữ ra chậm.
- Từ điển được đọc sẵn khi mở PHTV, không còn đọc dần lúc bạn đang gõ.

**Mã nguồn và tài liệu**

- Ghi rõ bộ máy gõ của PHTV được làm từ OpenKey của Mai Vũ Tuyên, trong mã nguồn,
  tài liệu và trang **Thông tin** của ứng dụng.
- Tài liệu mới về bộ máy gõ (`docs/ENGINE.md`), tài liệu kiến trúc và kiểm thử được
  viết lại theo mã hiện tại.

## [3.7.29] - 2026-12-31

Bản nhỏ: vá phần tự cập nhật và sửa vài lỗi của 3.7.28. Cách gõ không đổi.

**Tự cập nhật**

- Nâng Sparkle, phần lo việc tự cập nhật, từ 2.8.1 lên 2.11.2 để vá các lỗ hổng
  bảo mật đã công bố.
- Đóng cửa sổ cập nhật là gõ tiếp được ngay ở ứng dụng đang dùng. Trước đây phải
  bấm chuột lại vào ứng dụng đó.
- PHTV tự báo có bản mới, bạn bấm **Cài đặt cập nhật** mà tải bị lỗi thì nay có
  thông báo. Trước đây cửa sổ tự đóng, không nói gì.
- Bấm **Nhắc tôi sau** lúc PHTV vừa mở thì cửa sổ không hiện lại vài giây sau đó.
- Nếu macOS cần mật khẩu để cài bản mới, PHTV cho biết đó là bản nào trước khi hỏi.

**Sửa lỗi**

- Gõ tắt ngày viết kiểu "yyyy年M月d日" hoặc "yyyy년 M월 d일" ra đúng ngày tháng. Bản
  3.7.28 để nguyên chữ M và d.
- Trong Cài đặt, đang chờ nhấn phím tắt mà bạn bấm sang chỗ khác thì PHTV thôi chờ.
  Trước đây chữ gõ tiếp theo bị lấy làm phím tắt.
- Bật Caps Lock vẫn đặt được phím tắt, và nhấn Caps Lock không còn làm mất phím tắt
  đang có.
- Đổi ngôn ngữ lúc cửa sổ Cài đặt đang mở không còn làm một mục bên trái in đậm mãi.

## [3.7.28] - 2026-12-31

Cửa sổ Cài đặt được sắp xếp lại cho gọn và dễ tìm. Không bỏ tính năng nào.

**Cài đặt**

- Các trang chia làm ba nhóm: **Gõ tiếng Việt**, **Tiện ích** và **PHTV**. Trang
  Hệ thống cũ giờ là **Cài đặt chung**, trang PHTV Picker là **Emoji & GIF**.
- **Chuyển đổi bảng mã** có trang riêng. Khi dán, PHTV tự nhận ra bảng mã của văn
  bản, trên mọi máy Mac.
- Tìm cài đặt thì trang cuộn tới đúng mục và tô sáng mục đó.
- Khung thêm gõ tắt gọn hơn, báo ngay khi chữ viết tắt đã có, và cho xem trước
  gõ tắt ngày giờ. Xoá nhầm thì bấm **Hoàn tác**.
- Cửa sổ Ủng hộ có thêm chỗ tặng sao cho PHTV trên GitHub.

**Sửa lỗi**

- Gỡ phím tắt của PHTV Picker hoặc Clipboard là gỡ hẳn. Trước đây chỉ bấm ⌘ hoặc
  ⌃ vẫn mở bảng.
- Gõ tắt ngày giờ viết được cả câu như "Hà Nội, ngày dd tháng MM năm yyyy".
  Trước đây chữ H trong "Hà" bị thay bằng giờ.
- Chuyển từ TCVN3 không còn ra chữ hoa lẫn lộn như "CỘng hÒa".
- **Hoa đầu câu** và **Hoa mỗi từ** giữ đúng chữ hoa có dấu ở đầu từ. **Xoá hết
  dấu** không đổi chữ hoa thành chữ thường, và dùng được cả khi hai bảng mã giống
  nhau.
- Chuyển mã Clipboard giữ nguyên định dạng của văn bản và thay luôn phông chữ cũ
  như .VnTime, VNI-Times.

## [3.7.27] - 2026-12-31

Bản này giữ nguyên cách nhận phím của 3.7.25 và chỉ sửa phần từ tiếng Anh. Nếu
bạn đã lên 3.7.26, hãy cập nhật: bản đó có lúc mất chữ khi gõ nhanh.

- Từ tiếng Anh hiện đúng như bạn gõ ngay từ lúc gõ (#249). Trước đây "yesterday"
  hiện "yếtrday" cho tới khi bấm dấu cách.
- Lỡ tay một phím thì bấm Backspace, từ trở lại như trước phím đó: "card" bớt "d"
  là "cả".
- "sương", "sườn", "sưởi" gõ được cả khi bấm "w" trước.
- Đang bật gõ tắt mà gõ liền hơn 32 chữ không còn làm PHTV tắt đột ngột.
- Trang **Thông tin** ghi rõ bộ máy gõ của PHTV được làm từ OpenKey của Mai Vũ
  Tuyên, theo cách gõ của UniKey.

## [3.7.26] - 2026-12-31

Bản này đã được thu hồi ít phút sau khi phát hành: gõ nhanh thì có lúc mất chữ,
như "bản" thành "ản". Hãy dùng 3.7.27.

## [3.7.25] - 2026-12-28

- Cửa sổ Cài đặt không còn tự bật lên sau mỗi lần PHTV tự cập nhật (#248). PHTV
  cài bản mới rồi chạy tiếp trên thanh menu. Cửa sổ chỉ hiện khi bạn mở PHTV,
  hoặc khi PHTV cần bạn cấp quyền gõ.
- Máy vừa đăng nhập mà macOS chưa kịp cho PHTV nhận phím thì PHTV tự thử lại,
  không mở Cài đặt ngay như trước.

## [3.7.24] - 2026-12-27

Bản này sửa lỗi lâu lâu không gõ được dấu ở ứng dụng nào cả, mà chọn bộ gõ của
macOS cũng không gõ được.

**Khi macOS giữ phím**

- Có lúc một ứng dụng, thường là trình duyệt sau khi đăng nhập, làm macOS giữ
  phím lại và PHTV không nhận được phím nào. Giờ PHTV nhờ bộ gõ có sẵn của macOS
  gõ tiếp, cùng kiểu gõ bạn đang dùng, rồi tự trở lại khi có phím. Vài chữ đầu có
  thể chưa có dấu.
- PHTV không làm vậy trong ô mật khẩu, Terminal và trình quản lý mật khẩu. Ở ứng
  dụng mà PHTV không biết chắc bạn đang gõ vào ô nào, menu PHTV có mục **Gõ tạm
  bằng bộ gõ của macOS**.
- Bỏ ổ khoá trên biểu tượng PHTV và các dòng cảnh báo về Nhập liệu bảo mật trong
  menu.

**Bộ gõ của macOS**

- Bạn chọn bộ gõ nào thì bộ gõ đó gõ. Từ bản 3.7.20, PHTV kéo bàn phím về ABC mỗi
  khi bạn chọn Telex hoặc VNI của macOS, kể cả lúc PHTV không gõ được.
- Muốn dùng lại PHTV thì chọn bàn phím ABC, bật Tiếng Việt trong PHTV, hoặc bấm
  **Gõ lại bằng PHTV** trong menu.

## [3.7.23] - 2026-12-27

- Biểu tượng trên thanh menu khi gõ tiếng Việt giờ là chữ **V**, cùng kiểu với
  chữ **E** khi gõ tiếng Anh. Muốn dùng lại ngôi sao thì vào **Cài đặt › Hệ
  thống › Thanh menu**, tắt **Hiển thị biểu tượng chữ V**.
- Những chỗ còn chữ tiếng Anh trong giao diện tiếng Việt nay đã là tiếng Việt:
  tên các nhóm emoji, nút **Làm mới**, **Thư mục Ứng dụng**, **Thay thế văn bản**
  của macOS.

## [3.7.22] - 2026-12-26

Bản này làm lại phần cấp quyền. macOS 27.3 đổi hẳn cách cho phép một bộ gõ,
và nhiều người mở ra không biết phải bấm nút nào.

**Cấp quyền**

- Màn hình thiết lập có hình chỉ từng bước, dùng đúng tên nút trên máy bạn.
  Bấm **Mở Cài đặt hệ thống** thì một bảng nhỏ đứng cạnh cửa sổ đó, tự chuyển
  bước khi bạn bấm và tự đóng khi gõ được.
- Lỡ bấm **Chọn ứng dụng** trên macOS 27.3 thì PHTV có trong danh sách mà gõ
  không ra dấu. PHTV giờ nhận ra việc này và chỉ cách sửa.
- Cấp quyền xong là gõ được ngay. Trước đây PHTV phải tự mở lại, mà màn hình
  thiết lập đang mở thì macOS không cho thoát, nên chữ vẫn chưa có dấu cho tới
  khi bạn đóng màn hình đó.
- Cài đặt hệ thống chỉ mở khi bạn bấm. Khi máy vừa khởi động, PHTV đợi macOS
  trả lời chắc chắn rồi mới hỏi quyền.
- PHTV không còn tự xoá quyền cũ. Đã bật mà vẫn báo thiếu thì bấm **Đã bật mà
  PHTV vẫn báo thiếu quyền?** để làm lại từ đầu.

**Cài đặt**

- Mở PHTV ngay trong tệp cài đặt (DMG) thì PHTV đề nghị chuyển vào thư mục
  Ứng dụng rồi mở lại từ đó.
- **Thoát PHTV** và khởi động lại để cập nhật dùng được cả khi màn hình thiết
  lập hay ghi chú phát hành đang mở.

**Ứng dụng**

- Skydive của ChatGPT: đổi cách đưa chữ vào ô nhập để dấu tiếng Việt hiện đúng
  (#247).

**Máy ảo**

- Gõ tiếng Việt trong cửa sổ máy ảo **Winport** chạy đúng như trong ứng dụng
  của Mac: chữ có dấu, sửa chữ, trả lại từ tiếng Anh, macro nhiều dòng, và cả
  những ô hay tự điền như thanh địa chỉ hoặc hộp Run của Windows. Trong Windows
  không cần cài thêm bộ gõ nào.
- Khi Winport cần phím thật, như ở màn hình đăng nhập Windows hay trong trò
  chơi, PHTV nhường bàn phím và menu ghi "Winport đang nhận phím trực tiếp" chứ
  không báo ô mật khẩu đang chặn. Xong là gõ tiếng Việt lại ngay.

## [3.7.21] - 2026-12-23

Bản này rà lại toàn bộ đường đi của một phím, từ bàn phím tới ứng dụng.

**Menu**

- Menu trên thanh menu gọn trở lại như trước bản 3.7.20. Dòng thông báo chỉ
  hiện khi cần bạn làm gì đó: cấp quyền, ô mật khẩu đang chặn bàn phím, hoặc
  một bộ gõ tiếng Việt khác đang bật.

**Phím tắt và chuyển ngôn ngữ**

- Phím tắt của ứng dụng khác không còn làm đổi ngôn ngữ. Trước đây chụp màn
  hình bằng ⌃⇧⌘3 hoặc ⌃⇧⌘4 rồi nhả ⌘ trước thì PHTV tính là ⌃⇧.
- **Tạm dừng khi giữ phím**: gõ xong và nhả phím là về lại Tiếng Việt ngay.
  Trước đây PHTV kẹt ở Tiếng Anh cho tới khi bấm phím đó thêm lần nữa.
- Giữ phím tắt lâu chỉ đổi ngôn ngữ một lần, không đổi qua đổi lại.
- **Chuyển thông minh theo ứng dụng** ghi đúng ứng dụng, kể cả khi bạn đổi
  ngôn ngữ rồi chuyển sang ứng dụng khác ngay. **Nhớ bảng mã theo ứng dụng**
  chạy được cả khi tắt Chuyển thông minh.
- PHTV cập nhật, hoặc máy khởi động lại, trong lúc bạn đang ở ứng dụng có quy
  tắc tiếng Anh hay đang dùng bàn phím Nhật, Trung, Hàn: lần mở sau vẫn đúng
  ngôn ngữ bạn đã chọn.
- Chuyển từ bàn phím Nhật, Trung, Hàn về ABC là gõ được dấu ngay từ chữ đầu.

**Gõ tiếng Việt**

- Gõ được các vần trước đây bỏ dấu sai: "ngoáo", "huỵch", "nguều". Chữ đ gõ ở
  cuối từ dùng được với mọi vần ("doatjd" ra "đoạt"), và dấu thanh gõ trước
  dấu mũ cũng ra đúng ("huese" ra "huế", "muonso" ra "muốn").
- **Gõ nhanh Telex** (cc → ch, nn → ng…) hoạt động lại.
- **Phụ âm cuối nhanh** (g → ng, h → nh, k → ch) hoạt động cả khi kết thúc từ
  bằng dấu cách.
- Nhấn ESC sau dấu cách không còn sửa nhầm từ vừa gõ xong.
- Bảng mã CP1258: sửa dấu và xoá lùi không còn để lại ký tự thừa.

**Khôi phục từ tiếng Anh**

- Nhận ra nhiều từ thông dụng hơn: "text", "next", "market", "part", "data",
  "photo", "sorry", "offer"… không còn thành "tẽt", "nẽt", "mảket", "sory".
  Những từ gõ giống hệt một từ tiếng Việt, như "there" và "thể", thì vẫn ra
  tiếng Việt.
- Chế độ **Khôi phục nếu không phải là tiếng Việt** hoạt động cả khi kết thúc
  từ bằng dấu cách.

**Gõ tắt**

- Đổi bảng mã không còn làm mất các mục Text Replacements của macOS.
- Trong Spotlight và Raycast, dấu cách hoặc dấu câu gõ sau từ gõ tắt không còn
  bị mất.
- Chữ do ứng dụng khác tự gõ vào (Espanso, KeePassXC, ứng dụng đọc chính
  tả…) được giữ nguyên. Trước đây "aa" bị đổi thành "â", và câu dài có thể mất
  gần hết, nhất là trong Terminal.

**Ổn định**

- Sửa hai lỗi có thể làm PHTV tự thoát: gõ "quz", và chuyển ứng dụng đúng lúc
  đang gõ phím.
- Bộ kiểm tra tự động giờ gõ thử qua toàn bộ PHTV với cách xử lý riêng của 31
  ứng dụng, so từng chữ với kết quả mong đợi.

## [3.7.20] - 2026-12-22

- **Sửa lỗi mất dấu trong trang web trên Safari** (ví dụ ô mô tả của YouTube
  Studio: gõ "báo tiền" ra "bao tiin"). Lỗi xảy ra khi bộ gõ tiếng Việt có sẵn
  của macOS (Telex, Simple Telex, VNI, VIQR) đang được chọn trong lúc PHTV
  cũng đang gõ: hai bộ gõ cùng xử lý một phím, phím xoá của PHTV tới sau chữ
  có dấu nên xoá luôn chữ đó. Ứng dụng nào hiển thị trang web bằng WebKit đều
  có thể gặp.
- Khi PHTV ở chế độ Tiếng Việt, PHTV tự chuyển bàn phím macOS về bàn phím
  thường dùng gần nhất (ABC, U.S.…), và menu PHTV cho biết đã chuyển. Muốn gõ
  bằng bộ gõ của macOS thì chọn **Tiếng Anh** trong PHTV. Nếu bạn chọn lại bộ
  gõ đó nhiều lần liền nhau, PHTV nhường hẳn để không gõ trùng, và menu có nút
  để chuyển lại.
- Báo lỗi ghi rõ bàn phím đang dùng và bộ gõ tiếng Việt khác có trong macOS.

## [3.7.19] - 2026-12-19

- **Ngôn ngữ giao diện theo chuẩn macOS**: thêm lựa chọn **Theo macOS**, PHTV
  dùng tiếng Việt hay tiếng Anh theo ngôn ngữ của máy. Lựa chọn trong PHTV
  khớp với **Cài đặt hệ thống › Chung › Ngôn ngữ & Vùng › Ứng dụng**: đổi ở
  một nơi thì nơi kia đổi theo, và giao diện PHTV đổi ngay, không cần mở lại.
- Ai đang dùng PHTV vẫn giữ giao diện như trước (tiếng Việt, hoặc tiếng Anh
  nếu đã chọn ở bản 3.7.18). Máy mới cài thì PHTV theo ngôn ngữ của macOS.
- **Thiết lập lần đầu làm lại cho gọn**: chọn ngôn ngữ ngay ở màn hình chào
  mừng, cấp quyền, chọn kiểu gõ rồi gõ thử ngay trong cửa sổ, và chỉ khi cần
  mới nhắc tắt các tính năng tự sửa chữ của macOS (từng mục hiện trạng thái
  bật/tắt theo thời gian thực). Bỏ qua được bằng **Để sau**; khi PHTV tự mở
  lại sau lúc cấp quyền, phần thiết lập tiếp tục đúng bước đang làm.
- Tiếng Anh dùng đúng số ít, số nhiều ("1 app selected", "3 apps selected").
- Cho người đóng góp: bản dịch chuyển sang String Catalog của Xcode
  (`Localizable.xcstrings`, nguồn tiếng Việt). Xcode tự thêm chuỗi mới, và
  `scripts/dev.swift metadata-check` báo chuỗi nào còn thiếu tiếng Anh.

## [3.7.18] - 2026-12-18

- **Giao diện tiếng Anh (English interface)**: cửa sổ Cài đặt, menu trên
  thanh menu, phần thiết lập lần đầu, Clipboard, PHTV Picker, công cụ
  chuyển mã và các thông báo của PHTV giờ có bản tiếng Anh. Đổi trong
  **Cài đặt → Hệ thống → Ngôn ngữ · Language**, trong menu
  **Ngôn ngữ · Language** trên thanh menu, hoặc ở góc trên cửa sổ thiết lập
  lần đầu. Giao diện đổi ngay, không cần mở lại PHTV.
- Mặc định vẫn là tiếng Việt, kể cả khi macOS dùng tiếng Anh. Ngôn ngữ giao
  diện chỉ đổi chữ hiển thị, không đổi cách gõ tiếng Việt.
- Ô tìm kiếm trong Cài đặt tìm được bằng cả tiếng Việt lẫn tiếng Anh.

## [3.7.17] - 2026-12-17

- Gõ tiếng Việt trong **Slidepad**: sửa lỗi ô soạn tin Instagram làm mất chữ có
  dấu ("rooif" chỉ còn "roi"). Khung soạn tin này xử lý mỗi phím khá lâu; khi
  PHTV gửi phím xoá và chữ có dấu sát nhau, phím xoá đến sau và xoá luôn chữ
  vừa gõ. Trong Slidepad, PHTV giờ chờ một chút (40 ms) sau mỗi phím xoá rồi
  mới gửi chữ mới, giống như khi giữ phím xoá. Gõ tắt cũng được gửi theo cách
  này.
- Nếu máy chậm mà vẫn mất chữ, có thể tăng thời gian chờ bằng lệnh Terminal
  `defaults write com.phamhungtien.phtv PacedReplacementDelayMs -int 80`, rồi
  thoát và mở lại PHTV.
- Báo lỗi ghi thêm thiết lập "Dùng Text Replacements của macOS" và cho biết
  PHTV có chờ giữa các phím xoá hay không.

## [3.7.16] - 2026-12-17

- **Slidepad cài từ Setapp** giờ gõ được tiếng Việt như bản tải từ trang chủ,
  kể cả trong ô soạn tin Instagram. Bản Setapp có mã ứng dụng khác
  (`com.slidepad.slidepad-setapp`) nên các bản 3.7.13–3.7.15 không nhận ra
  và vẫn chèn ký tự tạm khi sửa dấu.
- Mọi ứng dụng cài từ **Setapp** giờ được PHTV xử lý giống bản thường của
  chúng: cùng cách sửa dấu, cùng các thiết lập tương thích, và các danh sách
  ứng dụng trong Cài đặt cũng nhận cả hai bản.

## [3.7.15] - 2026-12-16

- Gõ tiếng Việt trong **Slidepad**: PHTV không bao giờ chèn ký tự tạm khi sửa
  dấu nữa, kể cả khi macOS báo nhầm ô đang gõ nằm ngoài trang web hoặc báo phím
  gõ là của ứng dụng nằm dưới khung Slidepad. Trên một số máy, bản 3.7.13 vẫn
  chèn ký tự này nên ô soạn tin Instagram tiếp tục bỏ mất chữ có dấu.
- Báo lỗi (**Hỗ trợ → Báo lỗi...**) có thêm mục cho biết PHTV vừa gõ vào ứng
  dụng nào và sửa dấu bằng cách nào, để tìm ra lỗi kiểu này nhanh hơn. Mục này
  chỉ ghi mã ứng dụng, không ghi nội dung bạn gõ.

## [3.7.13] - 2026-12-14

- Gõ tiếng Việt trong **Slidepad** (trình duyệt trượt ra từ cạnh màn hình)
  không còn mất dấu ở các ô soạn tin như Instagram: trước đây gõ "rooif" chỉ
  ra "Roi". PHTV giờ nhận Slidepad là trình duyệt WebKit như Safari, nên
  không chèn ký tự tạm vào trang web nữa.
- Với bảng mã Unicode tổ hợp, phím xoá trong Slidepad không còn xoá lố sang
  chữ đứng trước.

## [3.7.12] - 2026-12-14

- Biểu tượng mới: chữ P và ngôi sao màu kem dạng kính trên nền đỏ thẫm, cùng
  phong cách với các ứng dụng khác của tác giả.

## [3.7.11] - 2026-12-11

- Khi một ứng dụng chạy nền (thường là trình duyệt) giữ **Nhập liệu bảo
  mật**, PHTV giờ nêu đúng tên ứng dụng đó ở mọi nơi, ví dụ "Google Chrome
  đang chặn bộ gõ", và menu có mục **Thoát Google Chrome**. Bản 3.7.10 lấy
  tên ứng dụng đang ở phía trước nên mỗi lần chuyển ứng dụng lại đổ lỗi cho
  một ứng dụng khác (#246).
- Khi nhiều ứng dụng cùng không gõ được, menu nói rõ là chặn ở mọi ứng dụng,
  và cách xử lý là thoát ứng dụng đang giữ chế độ này (#246).

## [3.7.10] - 2026-12-10

- Khi một ứng dụng giữ **Nhập liệu bảo mật**, PHTV giờ biết phím gõ trong
  ứng dụng nào không tới được bộ gõ, và cảnh báo đúng ứng dụng đó (ví dụ
  "Microsoft Edge đang chặn bộ gõ") kèm cách xử lý: thoát hẳn ứng dụng đó
  rồi mở lại. Ổ khoá trên thanh menu không còn hiện ở những ứng dụng vẫn gõ
  được, và PHTV thôi báo nhầm là mọi ứng dụng đều bị chặn (#246).
- Trên macOS 27, macOS báo ứng dụng đang ở phía trước là ứng dụng giữ chế
  độ này, nên tên đó không đáng tin. PHTV giờ ghi lại ứng dụng ở phía trước
  lúc chế độ này bật, cùng những ứng dụng gõ được và không gõ được, trong
  nhật ký và báo cáo lỗi (#246).

## [3.7.9] - 2026-12-06

- Bỏ lời mời đăng ký kênh YouTube hiện khi mở Cài đặt sau mỗi bản cập nhật.
- Giảm tình trạng thỉnh thoảng mất gõ tiếng Việt vài giây rồi tự có lại. Khi
  PHTV giữ một phím quá lâu, macOS tạm ngắt bộ gõ. Phần nhận biết ô tìm kiếm
  Spotlight có thể chờ một ứng dụng đang bận tới 6 giây, giờ chỉ chờ tối đa
  0,05 giây. Sau khi bộ gõ được nối lại, PHTV bắt đầu từ mới để không thêm dấu
  nhầm vào chữ gõ trong lúc bị ngắt (#242).
- Báo cáo lỗi và `log show` ghi lại những phím bị xử lý chậm, lý do bộ gõ bị
  ngắt và lúc nối lại.

## [3.7.8] - 2026-12-02

- Khi có ứng dụng giữ **Nhập liệu bảo mật** quá 20 giây, biểu tượng PHTV trên
  thanh menu có thêm ổ khoá. Trong lúc đó macOS chặn phím tới mọi bộ gõ, nên
  không gõ được tiếng Việt ở đâu cả và khởi động lại PHTV cũng không giúp gì.
  Menu PHTV cho biết ứng dụng nào đang giữ, giữ bao lâu, và có mục **Chuyển
  qua … rồi quay lại** để thử nhả. Hay gặp nhất là trình duyệt chạy nền không
  nhả ô mật khẩu (#242).
- Nhật ký về Nhập liệu bảo mật và trạng thái bộ gõ không còn bị ẩn thành
  `<private>` trong `log show`; báo cáo lỗi có thêm thời gian giữ và lịch sử
  ứng dụng giữ chế độ này (#242).

## [3.7.7] - 2026-11-21

- Sửa lỗi của bản 3.7.6: trong ô chat của ChatGPT và những ô nhập nằm sâu trong
  trang, gõ tắt vẫn bị lặp nội dung khi bật **Dùng Text Replacements của
  macOS**. PHTV giờ chỉ coi là thanh địa chỉ khi ô nhập tự nhận là thanh địa chỉ
  của trình duyệt (#245).

## [3.7.6] - 2026-11-21

- Khi bật **Dùng Text Replacements của macOS**, gõ tắt trong trang web trên
  Chrome, Safari, Edge, Brave, Arc, Cốc Cốc… không còn bị lặp nội dung (`dtd`
  ra "Đang trên đường!g trên đường!"). Các trình duyệt này tự thay từ viết tắt
  của macOS trong ô nhập, nên PHTV để trình duyệt thay; ở thanh địa chỉ của
  Chrome, nơi trình duyệt không tự thay, PHTV vẫn thay như trước (#245).

## [3.7.5] - 2026-11-20

- Khi bật cả **Dùng Text Replacements của macOS** và **Viết hoa đầu câu**, từ
  đầu câu mở đầu giống một từ viết tắt của macOS giờ viết hoa đúng, không còn
  ra "dĐi" thay cho "Đi" hay "oỞ" thay cho "Ở" (#240).

## [3.7.4] - 2026-11-20

- Khi bật **Dùng Text Replacements của macOS**, từ gõ sau dấu cách mà mở đầu
  giống một từ viết tắt của macOS (`omw`, `dtd`…) giờ thêm dấu đúng, không còn
  ra "oử" thay cho "ở" hay "dd" thay cho "đ". Lỗi xảy ra ở những nơi PHTV để
  macOS tự thay từ viết tắt, như TextEdit, Ghi chú và ô chat của ChatGPT,
  Gemini, Claude (#244).
- Biểu tượng mới: chữ P vàng với ngôi sao trong lòng chữ trên nền đỏ, rõ ở
  mọi kích thước và hiển thị đúng ở các kiểu biểu tượng sáng, tối, trong suốt
  và phủ màu của macOS.

## [3.7.3] - 2026-11-20

- Sửa lỗi PHTV thoát đột ngột khi đang gõ trong chính cửa sổ của PHTV (Cài
  đặt, Báo lỗi, PHTV Picker): bộ gõ không còn đọc thông tin Trợ năng của cửa
  sổ PHTV.
- Trên macOS 27.3 trở lên, PHTV gọi đúng tên mục quyền mới trong System
  Settings: **System & App Protection Override**.
- Thanh địa chỉ của trình duyệt: khi gõ ngay sau khi bấm vào ô, PHTV kiểm tra
  lại ô đang nhập thay vì dùng kết quả cũ, tránh để gợi ý tự động của trình
  duyệt nuốt phím xoá (gõ "dd" ra "dđ").
- Gõ tắt có chữ hoa (ví dụ `KTh` → "Kinh Thánh") nhận cả `kth`, `Kth` và
  `KTH` khi bật **Tự động viết hoa**; nội dung theo đúng kiểu chữ đã gõ:
  "kinh thánh", "Kinh Thánh", "KINH THÁNH".

## [3.7.2] - 2026-11-18

- Bộ gõ tự phát hiện khi phím gõ đi thẳng vào ứng dụng mà không qua PHTV
  (sau khi máy ngủ lâu, khoá màn hình, chuyển phiên người dùng hoặc macOS tạm
  ngắt event tap) và tự khởi tạo lại ngay, không cần thoát hay mở lại PHTV.
- Nếu luồng nhận phím bị treo, PHTV chuyển event tap sang luồng mới thay vì
  chỉ bật lại tap cũ.
- Tắt màn hình không còn gỡ event tap; mở khoá màn hình và thức dậy từ chế độ
  ngủ đều kiểm tra lại bộ gõ. Việc theo dõi quyền nhập liệu vẫn chạy cả khi
  không nhận được thông báo thức dậy từ macOS.
- Menu thanh trạng thái cảnh báo khi một ứng dụng đang bật Nhập liệu bảo mật
  (macOS chặn mọi bộ gõ lúc đó) và có mục **Làm mới bộ gõ** trong Hệ thống.
- Phím tắt PHTV Picker và Clipboard dùng một phím bổ trợ riêng lẻ, như `Fn`
  hay `⌘` phải, hoạt động trở lại; phím tắt đã lưu từ bản cũ được tự chuyển đổi.
- Clipboard và PHTV Picker hiện đúng khi PHTV đang bị ẩn (khởi động ở nền,
  ⌘H), không cần mở cửa sổ PHTV trước.
- Báo cáo lỗi có thêm số lần khôi phục event tap và ứng dụng đang giữ Nhập liệu
  bảo mật để chẩn đoán nhanh hơn.

## [3.7.1] - 2026-10-22

- Sửa lỗi cửa sổ Cài đặt tự hiện khi khởi chạy PHTV nếu bật “Cài đặt luôn ở trên”.

## [3.7.0] - 2026-10-22

- Sửa lỗi Clipboard/PHTV Picker bị ẩn khi mở bằng phím tắt lúc biểu tượng Dock đang tắt.
- Đóng Cài đặt vẫn giữ bộ gõ và biểu tượng thanh menu hoạt động, không khởi động lại ứng dụng.
- Làm rõ lệnh “Thoát hoàn toàn PHTV” (⌘Q), phân biệt với đóng cửa sổ (⌘W).
- Đồng bộ các bộ chọn và khoảng cách trong Cài đặt, gồm thời gian lưu Clipboard và thời lượng lau bàn phím.

## [3.6.9] - 2026-10-21

- Cải thiện giao diện Gõ tắt: viền ô nhập rõ hơn, căn lại số lượng và tối ưu bố cục co giãn.
- Làm rõ mục loại trừ gõ tắt khỏi ứng dụng, lược bỏ mô tả thừa.
- Tách riêng các nút toolbar; đồng bộ ô chọn tần suất cập nhật với các menu cài đặt.
- Thêm video hướng dẫn và lời mời theo dõi YouTube, chỉ hiện một lần mỗi phiên bản khi mở Cài đặt.
- Cập nhật năm bản quyền trong phần Thông tin theo năm hiện tại.

## [3.6.8] - 2026-10-15

- Đóng Cài đặt sẽ lưu cấu hình và khởi động lại PHTV ở nền, không mở lại cửa sổ.
- Bỏ tùy chọn tự khởi động lại khi đóng Cài đặt; áp dụng tự động.
- Sửa đăng ký khởi động cùng hệ thống ở lần đầu chưa cấp quyền nhập liệu.

## [3.6.7] - 2026-10-14

- Sửa lỗi tùy chọn bộ gõ có thể bị hoàn tác khi nạp lại trạng thái.
- Sửa giật khi ẩn/hiện sidebar; tối ưu bố cục Cài đặt khi thu nhỏ cửa sổ.
- Thanh trượt kéo mượt hơn; tinh gọn onboarding và trang Thông tin.
- Sửa nút kéo PHTV Picker và nền góc popup Picker/Clipboard.
- Cải thiện tìm kiếm Cài đặt, hỗ trợ tiếng Việt không dấu và nhiều từ khóa.
- Mặc định bật khởi động cùng hệ thống cho người dùng mới.
- Bổ sung liên kết Facebook, Fanpage và Email trong phần giới thiệu.

## [3.6.6] - 2026-10-12

### Added

- PHTV đã có trên Homebrew chính thức: cài bằng `brew install --cask phtv`.
  Người dùng tap cũ được chuyển sang `homebrew/cask` khi cập nhật Homebrew.
- Thêm tùy chọn **Bỏ qua nội dung nhạy cảm** trong Clipboard, mặc định bật.
  Khi tắt, lịch sử lưu cả nội dung nhạy cảm/tạm thời có định dạng được hỗ trợ.

### Changed

- Tinh gọn Cài đặt theo giao diện macOS: onboarding dạng sheet, nút hệ thống,
  nền Liquid Glass phù hợp và hỗ trợ Reduce Transparency.
- Giảm lớp nền và công việc dựng giao diện khi ẩn/hiện sidebar; nạp lười
  các phần thiết lập bộ gõ.
- Thu gọn phụ âm tùy chỉnh và mô tả Clipboard; giữ đầy đủ thêm, xoá, khôi phục
  mặc định và kiểm tra dữ liệu đầu vào.
- Đồng bộ cửa sổ Clipboard, PHTV Picker và chuyển đổi bảng mã; dùng biểu tượng
  hệ thống, segmented control native và nút đóng tròn.
- Bổ sung menu ứng dụng và tinh gọn menu icon; truy cập đầy đủ cài đặt, công cụ,
  gõ tắt, hướng dẫn và báo lỗi. Giữ yêu cầu điều hướng khi Cài đặt chưa mở.
- Lau bàn phím chỉ hiển thị hướng dẫn cấp quyền khi chưa đủ quyền nhập liệu.

### Fixed

- Khôi phục từ trước `@`, `#`, `$`, `%`, `^`, `&`, `*`, tránh biến đổi tên
  trong địa chỉ email ở chế độ **Không phải tiếng Việt**.
- Khôi phục chuỗi chữ–số không phải tiếng Việt khi tắt kiểm tra chính tả;
  giữ từ VNI hợp lệ có phím dấu đặt giữa từ.
- Chặn khôi phục sai chính tả khi lịch sử phím không đủ để dựng lại nội dung,
  tránh xoá vượt phần chữ đang gõ.
- Nhập JSON gõ tắt có BOM UTF-8, gồm cả định dạng danh sách cũ; xuất/nhập
  cấu hình giữ đúng lựa chọn lọc nội dung Clipboard.
- Căn đều chiều rộng và hai mép của menu phương pháp gõ/bảng mã.
- Sửa script kiểm tra khởi chạy ứng dụng.

### Chất lượng

- Kiểm tra 5.120 tổ hợp kiểu gõ, bảng mã, chính tả, phụ âm tùy chỉnh và
  dấu kết thúc; bổ sung ca xoá/gõ lại, Tab/Enter, gõ tắt và phụ âm nhanh.
- Toàn bộ 618 kiểm thử: 616 đạt, 2 bỏ qua, không có lỗi.
- Workflow phát hành giữ DMG riêng cho Apple Silicon/Intel, ký Developer ID,
  notarize/staple và appcast Sparkle; không còn cập nhật tap Homebrew cũ.

## [3.6.5] - 2026-10-11

### Fixed

- Khôi phục nhận diện ô nhập Spotlight và thay thế ký tự qua Accessibility
  khi cài đặt Safe Mode từ phiên bản cũ còn bật; tránh áp dụng cách gửi phím
  của ứng dụng phía sau Spotlight, gây dư chữ như `dđi`, `choơi`, `voới`.
- Sửa cảnh báo Homebrew về tham số `url verified:` đã lỗi thời. Script cập
  nhật cask tự loại bỏ tham số này ở cả URL hiện tại và nhánh phiên bản cũ,
  giữ nguyên việc kiểm tra SHA-256.

### Removed

- Gỡ Safe Mode khỏi cài đặt, tìm kiếm, báo cáo lỗi và trạng thái runtime.
  Loại bỏ cơ chế tự bật chế độ này khi khởi động; dọn các khóa `SafeMode`
  và `AXTestInProgress` cũ khi nạp cấu hình. Bản sao lưu cũ vẫn nhập được,
  bỏ qua tùy chọn Safe Mode đã gỡ.
- Giữ chính sách hạn chế truy vấn Accessibility riêng cho ứng dụng cần
  độ trễ thấp, độc lập với tùy chọn Safe Mode đã gỡ.

### Chất lượng

- Toàn bộ 600 kiểm thử: 598 đạt, 2 bỏ qua, 0 lỗi; bổ sung kiểm thử dọn cấu
  hình cũ và giữ nguyên các tùy chọn gõ khác.
- Kiểm tra script cask với URL một dòng/nhiều dòng, cask hai kiến trúc và
  cask cũ; xác nhận cú pháp Ruby và kết quả không đổi khi chạy lại.
- Chưa xác nhận lại trên giao diện Spotlight ở máy của người báo lỗi.

## [3.6.4] - 2026-10-10

### Fixed

- **Sửa lỗi crash Event Tap:** Khắc phục lỗi `Index out of range` trong bộ kiểm tra chính tả khi gõ chuỗi dài liên tục chạm mốc 32 ký tự; bổ sung kiểm tra biên an toàn cho toàn bộ engine.
- **Gõ tiếng Việt ở mọi vị trí:** Hỗ trợ gõ trong Launchpad và các launcher hệ thống; bổ sung cơ chế fallback tự động sang Session Tap khi gửi phím giả lập để không bị rơi ký tự.
- **Bỏ tạm dừng do Secure Input:** Loại bỏ hoàn toàn tính năng tạm dừng do nhập liệu bảo mật, đảm bảo gõ liên tục không bị gián đoạn.
- **Chống treo Event Tap:** Thêm giới hạn thời gian chờ (50ms) cho các truy vấn Accessibility UI, ngăn chặn hiện tượng đơ bàn phím khi có ứng dụng khác bị treo hoặc beachball.
- **Tối ưu mã nguồn:** Chuẩn hóa ép kiểu an toàn (`unsafeDowncast`) trong quản lý phiên gõ focus text.

## [3.6.3] - 2026-10-07

### Tổng quan

Bổ sung phụ âm đầu tùy chỉnh, giữ đúng chữ Đ trong các từ viết tắt in hoa và
cải thiện việc chuyển phiên gõ, sửa dấu, xóa ký tự.

### Added

- **Phụ âm tùy chỉnh** hỗ trợ một hoặc hai chữ cái, ví dụ `Z`, `DZ`, `BL`.
  Thêm bằng Enter hoặc nút **Thêm**, xóa từng mục và khôi phục mặc định.
- Tự chuyển mục nhập sang chữ hoa, kiểm tra ký tự hợp lệ và ngăn mục trùng.
  Giữ nguyên phụ âm tiếng Việt chuẩn; tắt tính năng vẫn giữ danh sách đã nhập.
- Lưu danh sách ngay khi thay đổi, nạp lại khi mở ứng dụng và đưa vào bản sao
  lưu cài đặt. Bản sao lưu cũ thiếu danh sách này vẫn giữ cấu hình đang có.

### Fixed

- Giữ chữ **Đ** trong các viết tắt như **ĐKKD, ĐN, ĐL, HĐ, GĐ** khi bật tự
  phục hồi từ không phải tiếng Việt; hỗ trợ gõ hoa bằng Shift và Caps Lock.
- Cải thiện phiên gõ trong **Final Cut Pro**: khi nhận diện được vùng nhập,
  tách phím tắt timeline khỏi nội dung marker và bỏ bộ đệm cũ khi chuyển ô.
  Giữ trạng thái phím modifier và giới hạn thời gian truy vấn vùng nhập.
- Dọn sạch lịch sử từ, bộ đệm gõ tắt và trạng thái tắt tạm khi reset phiên gõ;
  tránh để lệnh phục hồi từ của ô nhập trước ảnh hưởng đến ô mới.
- Sửa độ dài ký tự sau khi chuyển Unicode tổ hợp sang Unicode dựng sẵn ở
  ứng dụng cần tương thích, tránh xóa thừa ký tự khi sửa dấu hoặc Backspace.

### Chất lượng

- Toàn bộ **603 kiểm thử: 601 đạt, 2 bỏ qua, 0 lỗi**; bổ sung kiểm thử chuyển
  vùng nhập, reset phiên, viết tắt có Đ, phụ âm tùy chỉnh và độ dài Unicode.
- Debug/Release build, phân tích tĩnh và kiểm tra metadata đều đạt.
- Luồng marker đã được kiểm thử ở mức engine và nhận diện focus; cần xác nhận
  thêm trên giao diện Final Cut Pro thực tế.

## [3.6.2] - 2026-09-29

### Tổng quan

Hoàn thiện luồng nhập/xuất dữ liệu: mở rộng phạm vi sao lưu, giữ nguyên snippet
động và bổ sung kiểm tra dữ liệu, giao dịch hoàn tác cùng phục hồi khi gián đoạn.

### Added

- Định dạng backup **3.0**, vẫn đọc bản 1.0/2.0: bổ sung cấu hình Clipboard,
  hai phím chuyển Việt/Anh, modifier đơn/Fn, chuyển mã, lau bàn phím, tùy chọn
  Text Replacements, cập nhật và trạng thái Picker.
- Sao lưu lịch sử Clipboard, ghim, nhóm/mục đã lưu, hotkey từng mục, ảnh và file
  đã cache; tạo lại đường dẫn cache khi nhập trên máy khác.
- Giữ dữ liệu Smart Switch, từ điển tùy chỉnh, emoji gần đây/tần suất và ID
  GIF/Sticker gần đây. Cảnh báo các file ngoài PHTV cần chuyển riêng.

### Fixed

- Xuất riêng Gõ tắt giữ toàn bộ loại snippet, ID, danh mục, ngày tạo và thống kê;
  không biến snippet động thành văn bản tĩnh khi nhập lại.
- Nhập JSON/CSV giữ nội dung Unicode, khoảng trắng, xuống dòng; hỗ trợ CSV có
  nháy kép/dấu phẩy và từ chối cả lần nhập nếu gặp dòng lỗi.
- Kiểm tra phiên bản, khóa, kiểu/miền giá trị, tham chiếu danh mục, dữ liệu
  Clipboard/Smart Switch và giới hạn kích thước trước khi ghi. Không âm thầm
  xuất nguồn hỏng thành dữ liệu rỗng hoặc đổi giá trị không hỗ trợ thành chuỗi rỗng.
- Ghi file và preferences trong giao dịch có journal; lỗi giữa chừng hoàn tác
  về bản cũ, lần khởi động sau phục hồi giao dịch bị gián đoạn trước khi nạp dữ
  liệu. Nếu không thể phục hồi, giữ journal và dừng ứng dụng để bảo vệ dữ liệu.
- Chặn đường dẫn cache qua symlink và không dùng đường dẫn archive làm đích ghi.
- Sửa đường đọc FileDocument, xử lý hủy hộp thoại và truy cập file cục bộ không
  yêu cầu security scope. Chỉ cập nhật trạng thái Gõ tắt sau khi ghi thành công.
- Nạp lại runtime sau nhập, vô hiệu hóa tác vụ lưu Smart Switch cũ; thử áp dụng
  Login Items và báo riêng lỗi/quyền macOS, phím tắt Clipboard không khả dụng.
- Giữ phần bị thiếu trong file cũ; danh sách rỗng có mặt trong file mới thay thế
  danh sách tương ứng, không để lại dữ liệu từ máy đích ngoài ý muốn.

### Documentation

- Cập nhật README, hướng dẫn sao lưu, FAQ, cài đặt, kiến trúc, engineering,
  quyền riêng tư và kiểm thử theo hành vi đã triển khai.
- Nêu rõ phạm vi dữ liệu di động, giới hạn kích thước, tính không mã hóa của
  file xuất và các dữ liệu thuộc macOS/file gốc bên ngoài cần chuyển riêng.

### Chất lượng

- Toàn bộ **581 kiểm thử: 579 đạt, 2 bỏ qua, 0 lỗi**; bổ sung 19 test nhập/xuất
  cho kho trống, snippet/metadata, Clipboard/đính kèm, đầu vào hỏng, lỗi I/O từng
  giai đoạn, journal phục hồi, tương thích cũ và symlink.
- Debug/Release build, Analyze, metadata, quy chuẩn repository và kiểm tra từ
  điển đều đạt.

## [3.6.1] - 2026-09-29

### Added

- Thêm lựa chọn **Không phải tiếng Việt** trong tính năng **Tự động khôi phục từ**,
  giúp khôi phục tên riêng và thuật ngữ như `Erling Haaland` về dạng gõ gốc khi
  kết thúc từ, kể cả khi không có trong từ điển tiếng Anh (#231).
- Giữ **Chỉ tiếng Anh** làm chế độ mặc định; lưu lựa chọn khi tắt/bật tính năng,
  đóng cửa sổ cài đặt và khởi động lại ứng dụng.

### Changed

- Đặt picker chọn chế độ và công tắc trên cùng dòng **Tự động khôi phục từ**;
  bỏ dòng phạm vi và mô tả riêng để giao diện gọn hơn.
- Đồng bộ tên tính năng trong onboarding, menu trạng thái và tìm kiếm cài đặt;
  bổ sung chế độ đang chọn vào báo cáo lỗi.

### Fixed

- Ngăn chế độ **Không phải tiếng Việt** khôi phục âm tiết còn đang gõ khi nhấn
  `w`, khiến `được` hoặc `trường` biến thành chuỗi phím thô. Chế độ này chỉ xét
  khôi phục tại ranh giới từ, tiếp tục cho phép đặt dấu trước hoặc sau phụ âm cuối.
- Sửa việc lựa chọn chế độ bị ghi đè về **Chỉ tiếng Anh** khi nạp/lưu cấu hình;
  đồng bộ cờ khôi phục với trạng thái bật/tắt và chuyển đổi cấu hình cũ.

### Chất lượng

- Bổ sung kiểm thử từng phím trên Telex và Simple Telex, nhiều thứ tự đặt dấu,
  dấu cách/dấu câu, chuỗi nhiều từ, tên riêng viết hoa và lưu/nạp cấu hình.
- **560 kiểm thử đạt**, 2 kiểm thử bỏ qua, không có lỗi; Debug/Release build,
  phân tích tĩnh, metadata và kiểm tra nguồn từ điển đều thành công.

## [3.6.0] - 2026-09-25

### Tổng quan

PHTV 3.6.0 đơn giản hóa thiết lập trên macOS xuống còn đúng một quyền nhập liệu,
đồng thời cải thiện quy trình gửi báo lỗi để đính kèm báo cáo chẩn đoán tự động.

### Changed

- Chỉ yêu cầu quyền **Trợ năng** trên macOS 26 trở xuống hoặc **Device Control and
  Data Access** trên macOS 27 trở lên; không còn yêu cầu **Input Monitoring**.
- Đồng bộ onboarding, Settings, menu trạng thái, Keyboard Cleaning, diagnostics và
  tài liệu theo mô hình một quyền, với tên quyền tự đổi theo phiên bản macOS.
- Dùng chung cấu hình active keyboard event tap giữa bước kiểm tra quyền và tap
  production; chỉ báo sẵn sàng sau khi tap production được tạo và enable thành công.
- Cập nhật địa chỉ liên hệ và nơi nhận báo lỗi thành `contact@phamhungtien.com`.
- Bo tròn bốn góc ảnh QR ủng hộ trong popover.

### Added

- Báo lỗi qua email giờ mở trình soạn thư của macOS và đính kèm file Markdown chứa
  báo cáo đầy đủ, log và crash log mà người dùng đã chọn; nếu không mở được ứng dụng
  email, báo cáo vẫn được sao chép vào clipboard.
- Bổ sung kiểm thử cho tên quyền theo phiên bản macOS, readiness của active event
  tap, retry khi tạo/enable tap thất bại và các trạng thái runtime một quyền.

### Fixed

- Dọn sạch event tap đã tạo nhưng không enable được để các lần khôi phục sau bắt đầu
  từ trạng thái nhất quán.
- Giữ luồng relaunch, watchdog và recovery hoạt động chỉ dựa trên Accessibility,
  trạng thái tap và Secure Input, tránh chuyển người dùng sang mục quyền không cần thiết.

### Chất lượng

- Toàn bộ **556 kiểm thử** hoàn tất với 2 kiểm thử tự bỏ qua và không có lỗi;
  Debug/Release build, static analyzer, metadata/privacy và kiểm tra định dạng diff
  đều thành công.

## [3.5.9] - 2026-09-24

### Tổng quan

PHTV 3.5.9 tăng tốc xử lý Text Replacements của macOS khi người dùng có
nhiều shortcut, đồng thời cho phép gõ tiếng Việt trực tiếp trong iPhone Mirroring.

### Performance

- Thay phép quét toàn bộ Text Replacements trên mỗi phím bằng prefix trie bất biến
  theo từng bảng mã. Trong benchmark với 2.000 shortcut và 1.000 lượt tra cứu,
  thời gian giảm từ khoảng 1,55 giây xuống 0,00056 giây.
- Xây dựng chỉ mục khi nạp macro và tái sử dụng snapshot theo bảng mã, giúp thời gian
  tra cứu chỉ phụ thuộc vào độ dài shortcut và giữ mức sử dụng bộ nhớ tuyến tính.

### Fixed

- Loại bỏ iPhone Mirroring (`com.apple.ScreenContinuity`) khỏi danh sách ứng dụng
  tự động vô hiệu hóa tiếng Việt; App Launcher vẫn giữ hành vi hiện tại.
- Xóa đầy đủ shortcut macro đang nhập dở khi chuyển vào hoặc rời ứng dụng bị loại
  trừ Gõ tắt, tránh macro cũ được mở rộng nhầm sau khi đổi ứng dụng.

### Chất lượng

- Bổ sung kiểm thử vi sai cho prefix lookup, reload macro, khóa trùng, viết hoa,
  chuyển bảng mã, truy cập đồng thời và shortcut dài 200 ký tự.
- Bổ sung kiểm thử hồi quy cho iPhone Mirroring và benchmark hiệu năng opt-in.
- Toàn bộ **557 kiểm thử** đạt; static analyzer và kiểm tra metadata đều thành công.

## [3.5.8] - 2026-09-24

### Tổng quan

PHTV 3.5.8 khắc phục hiện tượng gõ chập chờn, mất chữ hoặc nhảy ký tự trên
Microsoft Edge và các ô nhập văn bản trên nền web, đồng thời hoàn thiện cơ chế
kiểm tra tính hợp lệ của phím chuyển ngôn ngữ.

### Fixed

- Ngăn chặn việc nhận diện nhầm các ô nhập văn bản trên web thành thanh địa chỉ (Omnibox)
  trên Microsoft Edge bằng cách áp dụng strict address-bar detection tương tự Cốc Cốc.
- Thay đổi giá trị an toàn mặc định của `isFocusedElementAddressBar` về `false` khi
  truy vấn Accessibility (AX) thất bại hoặc timeout, đồng thời mở rộng độ sâu duyệt cây
  DOM (16 cấp) để nhận diện chính xác `AXWebArea` trên các ứng dụng web phức tạp.
- Cập nhật kiểm tra hợp lệ cho phím chuyển (`phtvSwitchHotkeyLooksValid`), hỗ trợ đầy đủ
  các modifier trái/phải (`leftRightMask`), hotkey phím đơn và trạng thái tắt hotkey,
  loại bỏ vòng lặp self-healing và reset session không cần thiết.
- Làm rõ log trạng thái khi rời ứng dụng trong danh sách gửi phím từng bước (`SendKeyStepByStepApp`).

### Chất lượng

- Bổ sung kiểm tra nhận diện thanh địa chỉ nghiêm ngặt cho Microsoft Edge trong
  `CompatibilityStrategyTests`.

## [3.5.7] - 2026-09-24

### Tổng quan

PHTV 3.5.7 tăng độ bền của bộ gõ sau khi máy thức dậy, đăng nhập lại hoặc
macOS tạm thời chặn sự kiện bàn phím bằng Secure Input. Event tap giờ tập
trung riêng vào việc gõ, giúp giảm các điều kiện có thể làm bộ gõ bị gián đoạn.

### Fixed

- Tự duy trì watchdog khôi phục bộ gõ sau khi wake, session hoạt động lại hoặc
  PHTV trở về trạng thái active. Khi Secure Input kết thúc, event tap được tự
  kiểm tra và khởi tạo lại thay vì chờ một sự kiện vòng đời khác (#230).
- Chuyển event tap sang chỉ nhận sự kiện bàn phím; click chuột vẫn đặt lại
  phiên gõ qua monitor riêng và đồng thời xóa trạng thái modifier tạm thời.
  Cách này giảm phạm vi tap đặc quyền và cải thiện độ ổn định trên macOS 27.

### Changed

- Cập nhật mã QR ủng hộ trong ứng dụng.

### Chất lượng

- Xác minh các tình huống Secure Input và ownership của event callback bằng
  `TypingRuntimeScenarioTests` và `EventCallbackOwnershipTests`.

## [3.5.6] - 2026-09-22

### Tổng quan

PHTV 3.5.6 bổ sung khả năng loại trừ Gõ tắt theo từng ứng dụng, đồng thời
cải thiện độ ổn định và độ phản hồi khi gõ trong Photoshop hoặc khi macOS bật
Secure Input.

### Added

- Thêm danh sách loại trừ ứng dụng trong Gõ tắt, áp dụng cho cả chế độ Việt/Anh
  và Text Replacements do PHTV xử lý. Hỗ trợ chọn ứng dụng đang chạy, file ứng dụng
  hoặc Bundle ID; lưu và khôi phục cùng bản sao lưu cài đặt.

### Fixed

- Khôi phục ngôn ngữ trước khi tạm ngưng gõ nếu Secure Input làm mất sự kiện
  nhả phím; vẫn tôn trọng quy tắc khóa tiếng Anh của ứng dụng (#226).
- Áp dụng luồng xử lý ít độ trễ cho Photoshop: tránh truy vấn Accessibility
  đồng bộ khi xử lý phím và đặt lại phiên gõ, nhằm giảm khựng khi giữ Space
  để kéo canvas; không vô hiệu hóa gõ tiếng Việt (#228).

### Chất lượng

- Bổ sung kiểm thử khôi phục ngôn ngữ, 40 lượt phục hồi Telex/VNI và chuyển
  trạng thái Secure Input qua API macOS. Kiểm thử API tự bỏ qua nếu ứng dụng
  khác đang giữ Secure Input.
- Bổ sung kiểm thử phạm vi nhận diện Photoshop và giữ khả năng gõ tiếng Việt.

## [3.5.5] - 2026-09-17

### Tổng quan

PHTV 3.5.5 khắc phục lỗi gõ tắt từ Text Replacements của macOS không mở rộng
khi viết hoa đầu câu hoặc viết hoa toàn bộ shortcut.

### Fixed

- Với Text Replacement `vd` → `ví dụ`, gõ `Vd` sẽ mở rộng thành `Ví dụ`,
  còn `VD` sẽ mở rộng thành `VÍ DỤ`, kể cả khi tắt “Tự động viết hoa”.
- PHTV trực tiếp xử lý các biến thể viết hoa; shortcut khớp nguyên dạng vẫn
  được giao cho macOS trong ứng dụng hỗ trợ Text Replacements gốc.
- Giữ nguyên tùy chọn “Tự động viết hoa” đối với gõ tắt do người dùng tạo
  trong PHTV.

### Chất lượng

- Bổ sung kiểm thử hồi quy cho shortcut viết thường, viết hoa đầu và viết hoa
  toàn bộ khi bật/tắt chế độ xử lý Text Replacements gốc.
- Toàn bộ **195 kiểm thử** thuộc các bộ EngineRegressionTests,
  MacroCodeTableTests và SystemTextReplacementServiceTests đều đạt.

## [3.5.4] - 2026-09-15

### Tổng quan

PHTV 3.5.4 cải thiện độ ổn định khi gõ tiếng Việt và sử dụng Lịch sử Clipboard.
Bản cập nhật bảo toàn dấu Unicode, emoji và dữ liệu Clipboard khi gặp lỗi lưu,
đồng thời kiểm tra nội dung trước khi dán và lọc dữ liệu nhạy cảm được nhận diện.

### Fixed

- Sửa giữ dư bộ nhớ khi trả lại sự kiện bàn phím gốc trong event tap.
- Lịch sử Clipboard bỏ qua các marker nhạy cảm/tạm thời và nguồn password
  manager được nhận diện; kiểm tra lại clipboard trước khi lưu kết quả.
- Capture Clipboard bị hủy hoặc quá hạn không tạo thêm worker chồng nhau;
  kết quả về muộn được bỏ và cache tạm tương ứng được dọn.
- Giữ đủ dấu Unicode tổ hợp ở ranh giới chia đoạn, bảo toàn emoji/ký tự ngoài
  BMP khi gửi macro và không cắt đôi surrogate pair trong sự kiện bàn phím.
- Thay dấu qua Accessibility xóa cả cụm ký tự Unicode tách dấu, tránh để sót
  ký tự gốc như trường hợp `aà`.
- Chuyển lịch sử Clipboard cũ theo thứ tự ghi thành công rồi mới xóa nguồn;
  giữ dữ liệu lỗi và sao lưu file đích đang có trước khi thay thế khi cần.
  Cache chỉ được dọn sau khi lưu thành công, và được giữ khi còn bản khôi phục.
- Giải mã ảnh Clipboard cũ không tự ghi file hoặc bỏ mất dữ liệu ảnh khi lỗi;
  giữ ảnh inline nếu chưa lưu được vào cache.
- Kiểm tra và chuẩn bị nội dung Clipboard trước khi thay clipboard hiện tại;
  báo rõ ảnh hỏng/file không còn khả dụng và không gửi lệnh dán nếu ghi thất bại.

### Chất lượng

- Tách cấu hình `Testing` với bundle ID riêng; không xóa cấu hình Debug/Release,
  dừng dịch vụ preferences hoặc đóng PHTV của người dùng khi chạy test.
- Bổ sung regression cho ownership sự kiện, Unicode output, phạm vi xóa AX,
  metadata clipboard và vòng đời capture; fixture không dùng clipboard thật.
- Bổ sung regression cho migration, lỗi ghi/sao lưu, khởi động lại, bảo toàn
  cache và thao tác dán bằng pasteboard riêng của test.

## [3.5.3] - 2026-09-07

### Tổng quan

PHTV 3.5.3 khắc phục lỗi mất chữ trong TeXstudio khi huỷ dấu tiếng Việt,
giúp các chuỗi như `A44` ra đúng `A4` và giữ nguyên nội dung đã gõ trước đó.

### Fixed

- **Không còn mất chữ khi huỷ dấu trong TeXstudio (#224)**
  - Sửa trường hợp VNI `A44` làm mất chữ `A`; kết quả đúng là `A4`, đồng thời
    giữ nguyên nội dung phía trước khi tiếp tục gõ và đổi dấu.
  - Gửi các ký tự đã giải mã riêng cho TeXstudio để trình soạn thảo nhận đủ
    chuỗi khôi phục và macro; áp dụng cả với Unicode tổ hợp và chế độ gõ từng bước.

### Chất lượng

- Bổ sung 11 kiểm thử hồi quy cho huỷ dấu VNI, nội dung sự kiện bàn phím,
  Unicode tổ hợp và phạm vi nhận diện TeXstudio; toàn bộ **463 XCTest** đạt.
- Xác minh **64 tình huống tích hợp** trên TeXstudio 4.9.7 với macOS 27 beta
  và Apple Silicon, bao gồm VNI, Telex/Simple Telex, macro dài và gõ dấu tiếp
  sau khi huỷ dấu.
- Universal Debug/Release build và phân tích tĩnh đều thành công.

## [3.5.2] - 2026-08-27

### Tổng quan
PHTV 3.5.2 hoàn thiện việc cấu hình phím tắt dán nhanh cho Clipboard, để popup
không còn tự đóng khi mở trình gán tổ hợp phím.

### Fixed
- **Trình gán phím tắt Clipboard luôn giữ nguyên popup**
  - Chuyển giao diện gán phím tắt vào ngay bên trong popup Clipboard thay vì
    mở cửa sổ sheet làm panel mất focus và tự đóng.
  - Áp dụng cho cả mục **Đã ghim** và **Mục đã lưu**; sau khi lưu hoặc huỷ,
    người dùng trở lại đúng danh sách đang thao tác.
  - Tạm ngưng phím chuyển tab Clipboard trong lúc đang ghi tổ hợp để thao tác
    không bị gián đoạn.

### Chất lượng
- Universal Debug build thành công với Xcode beta và SDK macOS 27.

## [3.5.1] - 2026-08-21

### Tổng quan
PHTV 3.5.1 khắc phục thao tác cấu hình phím tắt cho Clipboard để popup luôn
giữ nguyên khi người dùng mở màn hình gán tổ hợp phím.

### Fixed
- **Nút phím tắt Clipboard không còn tự đóng popup**
  - Tách vùng dán của từng dòng khỏi các nút thao tác, tránh việc bấm biểu
    tượng bàn phím cũng kích hoạt dán và đóng Clipboard.
  - Áp dụng cho cả mục trong **Đã ghim** lẫn **Mục đã lưu**; các nút sửa,
    ghim, lưu và xoá cũng hoạt động độc lập với thao tác dán.

### Chất lượng
- Kiểm tra lại Universal Debug build sau khi tách các control trong danh sách
  Clipboard.

## [3.5.0] - 2026-08-21

### Tổng quan
PHTV 3.5.0 giúp dán nội dung Clipboard thường dùng nhanh hơn: mỗi mục đã ghim
hoặc đã lưu có thể có phím tắt riêng để dán thẳng vào ứng dụng đang sử dụng.

### Added
- **Phím tắt dán ngay cho Clipboard**
  - Gán tổ hợp phím riêng cho từng mục trong **Đã ghim** và **Mục đã lưu**;
    bấm phím tắt để dán ngay mà không cần mở popup Clipboard.
  - Dùng chung cơ chế phím tắt toàn cục của PHTV, giữ tổ hợp phím không bị đưa
    nhầm vào ứng dụng đang gõ.
  - Hiển thị tổ hợp đã gán ngay trên từng mục, có nút cấu hình nhanh và tuỳ
    chọn trong menu chuột phải.
  - Lưu và khôi phục phím tắt cùng dữ liệu Clipboard; khi bỏ ghim, phím tắt của
    mục lịch sử được gỡ tự động.

### Fixed and Improved
- Kiểm tra xung đột trước khi lưu: không cho trùng với phím mở Lịch sử
  Clipboard, PHTV Picker hoặc một mục Clipboard khác; đồng thời báo rõ khi
  tổ hợp đang bị hệ thống hay ứng dụng khác chiếm.
- Cập nhật đăng ký phím tắt khi máy thức dậy hoặc cấu hình PHTV thay đổi để
  các tổ hợp đã gán tiếp tục hoạt động ổn định.

### Chất lượng
- Bổ sung test cho validation, lưu/khôi phục và giữ phím tắt khi sửa mục đã
  lưu.

## [3.4.9] - 2026-08-17

### Tổng quan
PHTV 3.4.9 hoàn thiện trải nghiệm gõ tiếng Việt khi dùng **Text Replacements**
của macOS, đặc biệt với kiểu gõ VNI. Bản cập nhật cũng bổ sung phụ âm đầu
`DZ` cho cách gõ thân mật như “dzui”, “dzẻ” và “dzậy”.

### Added
- **Phụ âm đầu `DZ` mở rộng**
  - Thêm `DZ` vào tuỳ chọn **Phụ âm Z, F, W, J, DZ**.
  - Hỗ trợ các từ như `dzui`, `dzer` → “dzẻ” và `dzaayj` → “dzậy” khi bật
    tuỳ chọn này.

### Fixed and Improved
- **VNI hoạt động ổn định cùng Text Replacements macOS**
  - Khắc phục việc các phím số dấu gõ ở cuối từ bị để nguyên hoặc hoạt động
    không nhất quán khi bật Text Replacements của macOS.
  - Trong VNI, PHTV tự mở rộng các mục Text Replacement đã nhập để các chuỗi
    như `dang9 di9 an8 ha3` luôn tạo đúng “đang đi ăn hả”, đồng thời vẫn mở
    rộng shortcut hệ thống bình thường.
  - Telex và hai kiểu Simple Telex vẫn giữ cơ chế native Text Replacement tại
    các ứng dụng hỗ trợ, nên không thay đổi hành vi tương thích hiện có.
  - Loại bỏ truy vấn native-context/Accessibility không cần thiết trên đường
    xử lý phím VNI, giúp event tap nhẹ và ổn định hơn.

### Chất lượng
- Bổ sung regression test cho `DZ`, VNI hậu tố (`d9`, `a8`, `3`, `7`, `9`,
  `5`) và Text Replacement hệ thống trong VNI.
- Toàn bộ **449 XCTest** đạt trên Universal Debug build với Xcode beta và SDK
  macOS 27.

### Ghi chú nâng cấp
- Không cần cấp thêm quyền hoặc thiết lập lại PHTV sau khi cập nhật.
- Thiết lập, macro, Text Replacements macOS và quy tắc theo ứng dụng được giữ
  nguyên.

## [3.4.8] - 2026-08-12

### Tổng quan
PHTV 3.4.8 bổ sung **Mục đã lưu** cho Clipboard, giúp lưu và sắp xếp những nội
dung thường dùng mà không phụ thuộc vào lịch sử tự động. Phiên bản này đồng
thời hoàn thiện giao diện popup, tăng độ ổn định của biểu tượng menu bar trên
macOS 27 beta và cung cấp báo cáo lỗi chi tiết hơn.

### Added
- **Nhóm và lưu nội dung Clipboard thường dùng (#221)**
  - Bổ sung khu vực **Mục đã lưu** tách biệt với lịch sử tự động, giúp lưu văn
    bản thường dùng mà không bị ảnh hưởng bởi giới hạn lưu trữ hoặc thao tác
    xoá lịch sử.
  - Cho phép tạo, đổi tên và xoá nhóm; khi xoá nhóm, các mục bên trong được
    chuyển an toàn về **Chưa phân loại** thay vì bị xoá theo.
  - Có thể lưu nhanh một mục văn bản từ lịch sử, tìm theo tên/nội dung/nhóm,
    chỉnh sửa và dán trực tiếp vào ứng dụng đang dùng.
  - Thêm lối mở Clipboard từ menu bar và trang Cài đặt, đồng thời cảnh báo rõ
    dữ liệu không phải kho mật khẩu và không nên dùng để lưu OTP hoặc khoá bí mật.

### Fixed and Improved
- **Popup Clipboard gọn và dễ thao tác hơn**
  - Đưa bộ chuyển **Lịch sử / Mục đã lưu** lên thanh tiêu đề, căn giữa và dành
    thêm chiều cao cho danh sách nội dung.
  - Hỗ trợ `⌘1` để mở **Lịch sử** và `⌘2` để mở **Mục đã lưu** khi popup đang
    hiển thị, kể cả khi con trỏ nằm trong ô tìm kiếm.
  - Tự đưa con trỏ vào ô tìm kiếm khi chuyển tab; **Mục đã lưu** hỗ trợ mũi tên,
    `Tab`/`Shift-Tab`, `Enter`, `Space`, `Delete`, `Esc` và gõ để tìm giống
    **Lịch sử**.
  - Đồng bộ kích thước nút xoá/đóng và sửa vùng kéo để có thể di chuyển popup
    ổn định bằng biểu tượng ba gạch ở góc trái.

- **Ngăn crash menu bar trên macOS 27 beta (#222)**
  - Quản lý toàn bộ vòng đời status item bằng Swift: chủ động tháo trước khi
    máy ngủ hoặc đổi phiên, rồi tạo lại sau khi menu bar đã ổn định.
  - Dùng thế hệ chuyển trạng thái để huỷ callback wake cũ khi sleep/wake diễn
    ra liên tiếp; macOS 27 có thời gian chờ riêng để tránh đua với ViewBridge.
  - Loại bỏ bridge Objective-C và can thiệp vào lớp `NSRemoteView` nội bộ của
    AppKit; status item vẫn dùng kích thước cố định để giảm scene churn.

- **Báo lỗi chi tiết và hữu ích hơn**
  - Bổ sung các trường ứng dụng/trang web, bước tái hiện, kết quả thực tế và kết
    quả mong đợi để báo cáo có đủ bối cảnh xử lý.
  - Đọc trực tiếp định dạng `.ips` JSON hiện đại của macOS, trích xuất loại ngoại
    lệ, lý do kết thúc, luồng gây crash và stack trace đã symbolicate.
  - Thu thập crash report trên luồng nền để không làm khựng giao diện; GitHub
    nhận bản rút gọn hữu ích, còn clipboard/email/tệp nhận bản đầy đủ hơn.
  - Tự lược bỏ tên người dùng, đường dẫn home, UUID thiết bị, thanh ghi và địa
    chỉ bộ nhớ trước khi đưa dữ liệu crash vào báo cáo.

### Chất lượng
- Universal Debug build thành công bằng Xcode beta với SDK macOS 27; toàn bộ
  444 XCTest đều đạt.
- Tập trung repository vào ứng dụng macOS đang phát hành; loại bỏ mã thử nghiệm,
  workflow và tài liệu của những nền tảng không còn nằm trong kế hoạch.
- Kiểm tra release metadata, appcast, privacy manifest và repository policy đều đạt.

### Ghi chú nâng cấp
- Không cần cấp thêm quyền hoặc thiết lập lại PHTV sau khi cập nhật.
- Thiết lập, macro, lịch sử Clipboard và quy tắc theo ứng dụng được giữ nguyên.
- **Mục đã lưu** được lưu cục bộ trên máy và tách biệt với lịch sử Clipboard.

## [3.4.7] - 2026-08-09

### Tổng quan
PHTV 3.4.7 tập trung vào độ ổn định khi chạy nền lâu ngày trên macOS 27 beta,
đặc biệt là vòng đời biểu tượng trên menu bar khi máy ngủ, thức dậy hoặc chuyển
phiên người dùng.

### Fixed and Improved
- **Ngăn crash khi macOS khôi phục biểu tượng menu bar**
  - Khắc phục đường đi dễ gây `SIGABRT` trong `NSSceneStatusItem`/
    `NSRemoteView` khi AppKit kết nối lại status item sau sleep, khóa màn hình
    hoặc đổi phiên người dùng.
  - Chuyển status item sang kích thước cố định và tháo item trước khi hệ thống
    tạm dừng, sau đó tạo lại sau khi menu bar ổn định.
  - Áp dụng xử lý đồng nhất cho sleep hệ thống, sleep màn hình và thay đổi
    trạng thái phiên đăng nhập.

- **Giảm tình trạng PHTV tự bị tắt khi chạy nền**
  - Tắt automatic termination và sudden termination cho ứng dụng bộ gõ luôn
    phải hoạt động nền.

- **Tránh trùng nội dung với macOS Text Replacement (#219)**
  - Các shortcut Text Replacement trên Kimi, Grok, Gemini và một số trang chat
    AI được chuyển giao cho cơ chế thay thế native của macOS để tránh PHTV và
    trình duyệt cùng chèn nội dung một lần nữa.
  - Giữ nguyên toàn bộ prefix ASCII của shortcut ngay từ ký tự đầu tiên trong
    chế độ Tiếng Việt, vì vậy Text Replacement hoạt động đúng cả khi ký tự cuối
    viết thường; không còn phải chuyển sang Tiếng Anh hoặc viết hoa để “né” lỗi.
  - Các trình duyệt và ứng dụng web khác vẫn giữ fallback PHTV hiện có; Zalo,
    Teams, Terminal và IDE không thay đổi hành vi.

### Chất lượng
- Universal Debug build thành công bằng Xcode beta với SDK macOS 27.
- Kiểm tra Swift syntax, `Info.plist`, `git diff --check` và repository policy
  đều đạt.

### Ghi chú nâng cấp
- Không cần cấp thêm quyền hoặc thiết lập lại PHTV sau khi cập nhật.
- Thiết lập, macro, lịch sử Clipboard và quy tắc theo ứng dụng được giữ nguyên.

## [3.4.6] - 2026-07-22

### Tổng quan
PHTV 3.4.6 tiếp tục hoàn thiện khả năng nhập liệu trong ô Quest của Qoder, đặc
biệt khi chuyển tiếp giữa từ tiếng Anh và tiếng Việt. Phiên bản này tập trung
đồng bộ quá trình xoá, khôi phục từ tiếng Anh và nhập ký tự tiếp theo để nội
dung luôn xuất hiện đúng tại vị trí con trỏ.

### Fixed and Improved
- **Ổn định từ tiếng Anh trong Qoder Quest (#216)**
  - Khắc phục hiện tượng từ tiếng Anh như `scenario` bị mất ký tự sau khi nhấn
    Space hoặc bắt đầu nhập từ tiếp theo.
  - Ngăn con trỏ nhảy ngược về từ vừa nhập, tránh nội dung mới ghi đè hoặc xen
    vào giữa từ tiếng Anh đã hoàn thành.
  - Đồng bộ thứ tự xoá, gửi lại chuỗi Unicode và phím phân cách trong luồng tự
    động khôi phục tiếng Anh dành riêng cho Qoder.
  - Giữ nguyên cơ chế nhập liệu chuyên dụng của vùng code Monaco và Terminal
    tích hợp trong Qoder.

### Ghi chú nâng cấp
- Không cần cấp thêm quyền hoặc thiết lập lại PHTV sau khi cập nhật.
- Thiết lập, macro, lịch sử Clipboard và quy tắc theo ứng dụng được giữ nguyên.

## [3.4.5] - 2026-07-22

### Tổng quan
PHTV 3.4.5 tiếp tục hoàn thiện khả năng gõ tiếng Việt trong ô Quest của Qoder.
Phiên bản này tập trung xử lý thứ tự xoá và chèn ký tự của giao diện Chromium,
giúp câu dài và các từ có nhiều lần biến đổi dấu được nhập ổn định hơn.

### Fixed and Improved
- **Ổn định nhập liệu trong Qoder Quest (#216)**
  - Khắc phục hiện tượng mất ký tự, thiếu dấu hoặc đảo thứ tự chữ khi gõ nhanh
    các từ như `tiếng`, `Việt` và các câu tiếng Việt dài.
  - Loại bỏ cơ chế ký tự đệm và thao tác vùng chọn Accessibility không phù hợp
    với ô Quest, tránh Qoder phát sinh các lần xoá ngoài ý muốn.
  - Gửi thao tác xoá và chuỗi Unicode theo nhịp riêng cho Qoder, bảo đảm giao
    dịch sửa dấu hoàn tất trước khi nhận phím vật lý tiếp theo.
  - Giới hạn thay đổi trong ô Quest; vùng code Monaco và Terminal tích hợp vẫn
    giữ nguyên cơ chế tương thích chuyên dụng hiện có.

### Chất lượng
- Bổ sung kiểm thử hồi quy cho nhận diện ô Quest, kế hoạch xoá/chèn và phạm vi
  áp dụng, tránh ảnh hưởng Chrome, Dia, Notion cùng các IDE khác.
- Toàn bộ **426/426 tests** đạt trên macOS 27 beta.

### Ghi chú nâng cấp
- Không cần cấp thêm quyền hoặc thiết lập lại PHTV sau khi cập nhật.
- Thiết lập, macro, lịch sử Clipboard và quy tắc theo ứng dụng được giữ nguyên.

## [3.4.4] - 2026-07-22

### Tổng quan
PHTV 3.4.4 tập trung khắc phục lỗi gõ tiếng Việt trong Qoder. Phiên bản này nhận
diện đúng kiến trúc kết hợp giữa trình soạn thảo, giao diện Quest nền Chromium
và Terminal tích hợp, nhờ đó áp dụng cách xử lý phù hợp cho từng khu vực mà
không làm thay đổi hành vi của các IDE hay trình duyệt khác.

### Fixed and Improved
- **Gõ tiếng Việt trong Qoder (#216)**
  - Sửa hiện tượng ký tự và dấu tiếng Việt bị dính, lặp hoặc đặt sai vị trí
    trong ô nhập Quest trên màn hình chính của Qoder.
  - Áp dụng cơ chế sửa dấu tương thích Chromium tương tự Dia cho giao diện
    Quest, đồng thời giữ cơ chế nhập liệu dành cho trình soạn thảo ở vùng code.
  - Nhận diện chính xác Qoder bằng bundle ID `com.qoder.ide` thay vì xử lý toàn
    bộ ứng dụng như một trình duyệt hoặc IDE thuần túy.
  - Terminal tích hợp trong Qoder tiếp tục sử dụng profile CLI chuyên dụng,
    không ảnh hưởng thao tác lệnh và phím điều hướng.

- **Chẩn đoán lỗi theo ứng dụng chính xác hơn**
  - Báo lỗi rút gọn nay kèm bundle ID của ứng dụng đang hoạt động, giúp phân
    biệt đúng ứng dụng gây lỗi ngay cả khi người dùng chuyển sang trình duyệt
    để gửi báo cáo.

### Chất lượng
- Bổ sung kiểm thử hồi quy riêng cho ô Quest, trình soạn thảo và Terminal tích
  hợp của Qoder.
- Universal Debug build thành công; toàn bộ **424/424 tests** và kiểm tra release
  metadata đều đạt.

### Ghi chú nâng cấp
- Không cần cấp thêm quyền hoặc thiết lập lại PHTV sau khi cập nhật.
- Thiết lập, macro, lịch sử Clipboard và quy tắc theo ứng dụng được giữ nguyên.

## [3.4.3] - 2026-07-22

### Tổng quan
PHTV 3.4.3 tập trung củng cố quyền riêng tư, độ an toàn của dữ liệu chẩn đoán và
độ tin cậy của quy trình cập nhật. Phiên bản này không thay đổi cách gõ hoặc
thiết lập hiện có.

### Security and Privacy
- Khai báo dữ liệu của GIF/Sticker trong privacy manifest và hiển thị liên kết
  chính sách PHTV/Klipy ngay trong Cài đặt.
- Loại dữ liệu tìm kiếm, URL media, đường dẫn Clipboard và payload TCC khỏi log
  chẩn đoán.
- Khóa GitHub Actions bằng commit SHA, check in SwiftPM lockfile và thêm
  Dependabot/CODEOWNERS.

### Engineering
- Dùng `CHANGELOG.md` làm nguồn duy nhất cho nội dung GitHub Release và Sparkle;
  thêm validator/test để hai appcast theo kiến trúc không lệch metadata.
- CI chạy toàn bộ XCTest không retry; workflow release có verify gate; lịch chạy
  sâu bổ sung static analysis và Thread Sanitizer.
- Loại toàn bộ `nonisolated(unsafe)` khỏi runtime state, thay bằng state box có
  lock; settings backup không còn lưu `Any` trong type `@unchecked Sendable`.
- Bổ sung tài liệu Privacy, Testing, Releasing, Compatibility, Security và
  Third-Party Notices cùng công cụ local tự nhận diện Xcode stable/beta.
- Chuyển build/run helper, release metadata validator, repository policy và
  Homebrew cask updater sang Swift; repository không còn local tool `.py`/`.sh`.
- Đồng bộ version/build mặc định của project Xcode với appcast và tự cập nhật
  sau mỗi lần phát hành, tránh build local mang version placeholder `1.0 (1)`.

### Ghi chú nâng cấp
- Không cần cấp thêm quyền hoặc thiết lập lại ứng dụng.
- Thiết lập, macro, lịch sử Clipboard và quy tắc theo ứng dụng được giữ nguyên.

## [3.4.2] - 2026-07-22

### Tổng quan
PHTV 3.4.2 tập trung vào độ ổn định của các cửa sổ nổi và khả năng tương thích
khi nhập liệu. Lịch sử Clipboard không còn dễ crash khi mở nhanh bằng
`Control + V`; Notion trên Firefox và các IDE JetBrains được nhận diện chính
xác hơn; đồng thời các từ tiếng Anh có phím Telex `w`, như `window`, không còn
bị tự chuyển sai thành tiếng Việt.

### Fixed and Improved
- **Ổn định Lịch sử Clipboard và PHTV Picker (#212)**
  - Chặn việc một lần nhấn phím tắt bị nhận đồng thời từ nhiều nguồn sự kiện,
    tránh cửa sổ vừa mở đã đóng hoặc tạo chồng nhiều phiên.
  - Đồng bộ vòng đời cửa sổ, trạng thái focus và thao tác đóng giữa Lịch sử
    Clipboard với PHTV Picker, giảm nguy cơ crash khi mở/đóng hoặc chuyển nhanh
    giữa hai cửa sổ.
  - Khôi phục focus về ứng dụng trước đó một cách nhất quán sau khi đóng.

- **Gõ tiếng Việt trong code block Notion trên Firefox (#84)**
  - Dò đúng trang Notion từ cây Accessibility của Firefox thay vì phụ thuộc
    vào tiêu đề cửa sổ.
  - Kết hợp URL, thuộc tính ngữ nghĩa và font monospace để nhận diện code block,
    đồng thời tránh nhận nhầm những tên thông thường có chứa chữ “code”.

- **Loại bỏ ký tự điều khiển thừa trong JetBrains IDE (#84)**
  - Không còn coi toàn bộ trình soạn thảo JetBrains là Terminal/CLI, khắc phục
    hiện tượng xuất hiện thao tác `INSERT`, `DELETE` hoặc ký tự điều khiển thừa.
  - Terminal tích hợp trong JetBrains và các ứng dụng Terminal độc lập vẫn giữ
    nguyên chế độ CLI chuyên dụng.

- **Không tự đổi sai từ tiếng Anh có phím `w` (#180)**
  - Các từ như `window`, `windows`, `willow`, `workflow` và `windowed` được giữ
    đúng ngay trong lúc gõ bằng Telex hoặc Simple Telex.
  - Tiếp tục ưu tiên các từ tiếng Việt hợp lệ như `thương`, `trường`, `đường`
    và `tiếng`, tránh sửa quá rộng gây sai tiếng Việt.
  - Hỗ trợ viết hoa, Quick Telex, Backspace, các bảng mã và tùy chọn gõ hiện có.

### Chất lượng
- Bổ sung kiểm thử hồi quy cho phím tắt cửa sổ nổi, vòng đời panel, Firefox
  Accessibility, JetBrains, Terminal tích hợp và các tổ hợp Telex `w`.
- Toàn bộ test suite đạt **420/420 tests** trên macOS 27 beta; Debug, Release và
  Analyze đều thành công.

### Ghi chú nâng cấp
- Không cần thiết lập lại hoặc cấp thêm quyền sau khi cập nhật.
- Thiết lập, macro, lịch sử Clipboard và quy tắc theo ứng dụng được giữ nguyên.

## [3.4.1] - 2026-07-20

### Tổng quan
PHTV 3.4.1 tập trung cải thiện khả năng tương thích với Microsoft Teams và
DaVinci Resolve. Text Replacements của macOS nay hoạt động trong ô chat Teams,
đồng thời phím Space phản hồi nhanh hơn khi điều khiển playback trong DaVinci
Resolve mà không làm mất khả năng gõ tiếng Việt trong các vùng nhập văn bản.

### Fixed and Improved
- **Text Replacements trong Microsoft Teams (#187)**
  - PHTV tự xử lý các mục được nhập từ macOS Text Replacements trong cả Teams
    mới (`com.microsoft.teams2`) và Teams cũ (`com.microsoft.teams`).
  - Khắc phục tình trạng PHTV nhường cho cơ chế thay thế văn bản native nhưng
    ô chat Teams không bung nội dung.
  - Các ứng dụng có hỗ trợ Text Replacements native ổn định vẫn giữ nguyên
    hành vi hiện tại.

- **Phím Space phản hồi nhanh hơn trong DaVinci Resolve**
  - Loại bỏ các truy vấn Accessibility và Spotlight đồng bộ không cần thiết
    khỏi đường xử lý phím của các biến thể DaVinci Resolve.
  - Cải thiện thao tác dừng playback bằng Space khi đang bật chế độ gõ tiếng
    Việt, tránh tình trạng phải nhấn nhiều lần.
  - Telex và macro vẫn hoạt động trong ô tiêu đề, phụ đề cùng các vùng nhập
    văn bản; PHTV không tự khóa toàn bộ DaVinci Resolve sang tiếng Anh.

### Chất lượng
- Bổ sung test hồi quy cho Teams mới, Teams cũ và các biến thể bundle ID của
  DaVinci Resolve.
- Toàn bộ test suite đạt **398/398 tests** trên macOS 27 beta.

### Ghi chú nâng cấp
- Không cần thiết lập lại hoặc cấp thêm quyền sau khi cập nhật.
- Thiết lập, macro và quy tắc theo ứng dụng hiện có được giữ nguyên.

## [3.4.0] - 2026-07-19

### Tổng quan
PHTV 3.4.0 hoàn thiện hệ thống quy tắc tiếng Anh theo ứng dụng. Mỗi ứng dụng
nay có thể chỉ tự chuyển sang tiếng Anh khi được mở, hoặc khóa cứng ở tiếng Anh
cho đến khi người dùng rời ứng dụng. Giao diện Cài đặt > Ứng dụng cũng được
thiết kế lại để gọn, rõ và gần với trải nghiệm native của macOS hơn.

### Điểm nổi bật
- **Tự chuyển hoặc khóa tiếng Anh theo từng ứng dụng (#166)**
  - **“Tự chuyển”** đưa PHTV về tiếng Anh khi vào ứng dụng, nhưng người dùng
    vẫn có thể bật lại tiếng Việt trong lúc làm việc.
  - **“Khóa tiếng Anh”** luôn giữ ứng dụng ở chế độ tiếng Anh và chặn mọi yêu
    cầu bật tiếng Việt cho đến khi rời ứng dụng.
  - Có thể chọn hành vi riêng trên từng dòng ứng dụng; thay đổi có hiệu lực
    ngay cả khi ứng dụng đó đang được sử dụng.
  - Các quy tắc lưu từ phiên bản cũ được giữ nguyên và mặc định dùng
    **“Tự chuyển”**, nên việc nâng cấp không làm thay đổi thói quen hiện tại.

- **Biểu tượng menu bar đồng bộ với trạng thái thực tế (#210)**
  - Khi **“Khóa tiếng Anh”** có hiệu lực, biểu tượng menu bar luôn hiển thị
    `E`, thống nhất với trạng thái gõ đang được cưỡng chế.
  - Khi chuyển sang nguồn nhập không Latin như Trung, Nhật hoặc Hàn, PHTV ưu
    tiên hiển thị biểu tượng do macOS cung cấp.
  - Nếu macOS không cung cấp icon hợp lệ, PHTV dùng `E` làm biểu tượng dự
    phòng; chế độ Việt/Anh trước đó vẫn được khôi phục khi quay lại nguồn nhập
    Latin.

- **Thiết kế lại Cài đặt > Ứng dụng**
  - Rút gọn từ năm nhóm xuống bốn nhóm; thiết lập **“Gửi từng phím”** toàn cục
    và danh sách tự động theo ứng dụng nay nằm trong cùng một khu vực.
  - Thống nhất menu thêm ứng dụng từ ứng dụng đang chạy, thư mục Applications
    hoặc Bundle ID; trạng thái trống được thu gọn và không còn lặp thao tác.
  - Mỗi dòng hỗ trợ menu chuột phải để đổi hành vi hoặc xóa nhanh.
  - Hiệu ứng chuyển trạng thái nhẹ, tôn trọng Reduce Motion và tương thích từ
    macOS 14.
  - Khi nhập Bundle ID thủ công, PHTV dùng `NSWorkspace` để tìm đúng tên,
    đường dẫn và icon ứng dụng nếu ứng dụng đã được cài trên máy.

### Fixed and Improved
- Thay sáu trạng thái trình bày rời rạc bằng một luồng chọn ứng dụng duy nhất
  cho mỗi danh sách, tránh sheet hoặc file picker mở chồng nhau.
- Bổ sung nhãn trợ năng, giá trị trạng thái và trợ giúp cho menu hành vi, nút
  xóa cùng các ghi chú có điều kiện.
- Bổ sung test hồi quy cho khóa tiếng Anh ở tầng runtime, tương thích dữ liệu
  cũ, lưu/đọc hành vi mới, tên quy tắc và chính sách biểu tượng menu bar.
  Toàn bộ test suite đạt **396/396 tests**.

### Ghi chú nâng cấp
- Không cần thiết lập lại hoặc cấp thêm quyền sau khi cập nhật.
- Các ứng dụng đã cấu hình trước đây tiếp tục dùng **“Tự chuyển”**.
- Để một ứng dụng không bao giờ bật tiếng Việt, mở **Cài đặt > Ứng dụng >
  Tiếng Anh theo ứng dụng**, thêm hoặc tìm ứng dụng rồi chọn
  **“Khóa tiếng Anh”**.

## [3.3.9] - 2026-07-19

### Tổng quan
PHTV 3.3.9 tập trung cải thiện độ ổn định khi gõ trong Zalo và Google Sheets,
đồng thời làm rõ cách hoạt động của các quy tắc theo ứng dụng. Text Replacements
và macro dài trong Zalo nay hoạt động nhất quán hơn; autocomplete của Google
Sheets không còn làm ký tự Telex bị nhân đôi.

### Điểm nổi bật
- **Text Replacements hoạt động trong Zalo Chat (#211)**
  - PHTV tự xử lý các mục được nhập từ macOS Text Replacements trong Zalo
    Desktop, Zalo Web và các trình duyệt.
  - Khắc phục tình trạng gõ tắt hoạt động ở ô tìm kiếm nhưng không hoạt động
    trong ô chat, hoặc bị xử lý hai lần tùy từng trường nhập liệu.

- **Macro dài không còn bị cắt trong Zalo (#197)**
  - Macro Unicode dài được chèn thành một khối hoàn chỉnh thay vì phát thành
    chuỗi sự kiện rời mà Zalo có thể bỏ sót.
  - Clipboard được khôi phục nguyên trạng sau khi chèn; nếu người dùng vừa sao
    chép nội dung mới trong lúc đó, nội dung mới luôn được giữ lại.
  - Dữ liệu tạm dùng để chèn macro không xuất hiện trong Lịch sử Clipboard.

- **Sửa xung đột autocomplete trong Google Sheets (#193)**
  - Khi Sheets tự gợi ý phần còn lại của một từ, PHTV hủy gợi ý và xóa đúng ký
    tự cần thay trước khi chèn ký tự tiếng Việt.
  - Khắc phục trường hợp gợi ý “dược”, gõ `dd` để tạo `đ` nhưng kết quả thành
    `dđ`.
  - Bản sửa chỉ áp dụng trong Google Sheets, không thay đổi cách gõ ở Google
    Docs hoặc các trang web khác.

- **Tên quy tắc ứng dụng rõ ràng hơn (#166)**
  - “Loại trừ ứng dụng” được đổi thành **“Luôn dùng tiếng Anh”**, mô tả đúng
    kết quả: PHTV tự chuyển sang tiếng Anh trong các ứng dụng đã chọn và khôi
    phục chế độ trước đó khi rời ứng dụng.
  - Quy tắc này được phân biệt rõ với **“Ghi nhớ chế độ theo ứng dụng”** để
    tránh nhầm lẫn khi cấu hình.
  - Các từ khóa tìm kiếm cũ như “loại trừ” và “exclude” vẫn tìm thấy cài đặt mới.

### Fixed and Improved
- Biểu tượng menu bar phản ánh đúng trạng thái khi PHTV tạm dừng do người dùng
  chuyển sang bộ gõ không dùng bảng chữ cái Latin; khi quay lại, biểu tượng và
  chế độ Việt/Anh được khôi phục chính xác (#210).
- Cải thiện giải mã macro Unicode, gồm ký tự ngoài BMP và Unicode tổ hợp, để
  nội dung dài hoặc có emoji không bị sai ký tự.
- Bổ sung test hồi quy cho Zalo Desktop/Web, Google Sheets, Text Replacements,
  macro Unicode dài, tên quy tắc ứng dụng và trạng thái biểu tượng menu bar.
  Toàn bộ test suite đạt **388/388 tests**.

### Ghi chú nâng cấp
- Không cần thay đổi cài đặt sau khi cập nhật.
- Danh sách ứng dụng cũ trong “Loại trừ ứng dụng” được giữ nguyên và tự xuất
  hiện dưới tên mới **“Luôn dùng tiếng Anh”**.
- Người dùng Zalo và Google Sheets nên cập nhật để nhận các bản sửa tương thích
  mới nhất.

## [3.3.8] - 2026-07-17

### Tổng quan
PHTV 3.3.8 bổ sung tính năng được cộng đồng góp ý: **ghim mục trong Lịch sử Clipboard**. Nội dung quan trọng — địa chỉ, số tài khoản, câu trả lời mẫu — nay có thể ghim lại để luôn nằm trên đầu danh sách và được giữ vĩnh viễn cho đến khi bạn chủ động bỏ ghim hoặc xoá.

### Điểm nổi bật
- **Ghim mục trong Lịch sử Clipboard**
  - Di chuột lên một mục và bấm biểu tượng ghim, hoặc chọn mục bằng bàn phím rồi nhấn **⌘P**. Bấm lần nữa để bỏ ghim.
  - Mục đã ghim hiện ở khu **Đã ghim** trên đầu danh sách (chỉ xuất hiện khi có mục ghim), phần lịch sử thường nằm dưới khu **Gần đây**. Tìm kiếm hoạt động trên cả hai khu.
  - Mục đã ghim được giữ **vĩnh viễn cho đến khi bỏ ghim hoặc xoá** — miễn trừ khỏi cả ba cơ chế dọn dẹp: giới hạn số mục tối đa (và không chiếm suất của mục thường), tự động xóa theo thời gian, và nút **Xoá tất cả** (chỉ xoá mục thường, mục ghim ở lại).
  - Sao chép lại nội dung trùng với một mục đã ghim sẽ giữ nguyên trạng thái ghim; dán mục ghim cũng vậy.
  - **Tương thích ngược hoàn toàn**: lịch sử clipboard đã lưu từ các bản trước đọc lên bình thường, không cần chuyển đổi gì.

### Fixed and Improved
- Gọn giao diện cửa sổ clipboard: bỏ thanh đếm số mục và dòng hướng dẫn phím ở đáy cửa sổ.
- Ghi chú trong **Cài đặt > Lịch sử Clipboard** nêu rõ mục đã ghim không bao giờ bị tự xoá.
- Bổ sung 7 test hồi quy cho tính năng ghim (miễn trừ giới hạn thời gian/số lượng, tương thích dữ liệu cũ, giữ nguyên mọi trường khi ghim/bỏ ghim). Toàn bộ test suite đạt **372/372 tests**.

### Ghi chú nâng cấp
- Không cần thao tác gì sau khi cập nhật. Muốn dùng ngay: mở cửa sổ Lịch sử Clipboard, di chuột lên mục muốn giữ và bấm biểu tượng ghim.

## [3.3.7] - 2026-07-16

### Tổng quan
PHTV 3.3.7 hoàn thiện bản sửa lỗi Outlook của 3.3.6: gỡ bỏ lớp giãn nhịp phòng hờ (~20ms) đã thêm cho nhóm trình soạn thảo nền web, trả lại cảm giác gõ tức thì như trước. Thực tế kiểm chứng cho thấy bản sửa gốc trong 3.3.6 (chặn cache nhận diện code block rò sang ứng dụng khác) một mình đã đủ — lớp giãn nhịp là thừa và làm thao tác bỏ dấu trong Outlook có cảm giác trễ nhẹ.

### Điểm nổi bật
- **Trả lại cảm giác gõ tức thì trong Outlook và các trình soạn thảo nền web**
  - Trong 3.3.6, ngoài bản sửa gốc, PHTV còn thêm một lớp phòng hờ: giãn nhịp (~20ms) chuỗi xoá/ghi ký tự cho nhóm ứng dụng soạn thảo nền web để tránh trường hợp editor bỏ sót sự kiện gửi dồn.
  - Sau khi kiểm chứng kỹ trên máy thật, nguyên nhân gốc đã được xử lý triệt để bằng bản sửa cache — lớp giãn nhịp không còn tác dụng bảo vệ nào thêm, trong khi mỗi lần bỏ dấu/sửa từ phải chờ thêm vài chục mili-giây, ảnh hưởng cảm giác gõ.
  - 3.3.7 gỡ bỏ hoàn toàn lớp giãn nhịp này. Đường xuất ký tự trở lại đúng như trước 3.3.6, không thêm bất kỳ độ trễ nào.

### Fixed and Improved
- Gỡ nhóm tương thích "giãn nhịp sự kiện cho trình soạn thảo nền web" cùng toàn bộ logic liên quan trên đường gõ phím (-33 dòng), giữ nguyên cơ chế giãn nhịp riêng của Notion code block vốn đã ổn định từ 3.3.2.
- Đã kiểm chứng lại bằng gõ thật trong Outlook sau khi gỡ: tiếng Việt ra đúng hoàn toàn, không tái hiện lỗi mất dấu. Toàn bộ test suite đạt **365/365 tests**.

### Ghi chú nâng cấp
- Người dùng đã cài 3.3.6 nên cập nhật để có cảm giác gõ mượt hơn trong Outlook; bản sửa lỗi mất dấu vẫn giữ nguyên hiệu lực.
- Không cần thao tác gì sau khi cập nhật.

## [3.3.6] - 2026-07-16

### Tổng quan
PHTV 3.3.6 là bản sửa lỗi tập trung vào Microsoft Outlook: sau khi cập nhật, gõ tiếng Việt trong Outlook bị mất dấu kiểu "Cũng lam ra ngo ra khoai phet" — chữ đầu đúng, các chữ sau rơi dấu. Bản này sửa nguyên nhân gốc và kèm thêm một lớp giãn nhịp phòng hờ cho trình soạn thảo nền web (lớp này được gỡ trong 3.3.7 vì không cần thiết).

### Điểm nổi bật
- **Sửa lỗi mất dấu tiếng Việt trong Microsoft Outlook**
  - Nguyên nhân: kết quả nhận diện code block của Notion "rò" sang ứng dụng khác. Bộ nhớ đệm nhận diện code block giữ kết quả sống lâu hơn dự kiến — mỗi lần gõ lại tự làm mới hạn cache, nên khi gõ liên tục kết quả cũ không bao giờ hết hạn. Nếu bạn chuyển từ code block Notion sang Outlook đủ nhanh, PHTV áp nhầm chiến lược xuất ký tự dành riêng cho Notion (chọn vùng qua Accessibility rồi gõ đè) vào Outlook — trình soạn thảo của Outlook nuốt mất phần văn bản thay thế, làm rơi dấu ở mọi từ tiếp theo.
  - Nay kết quả nhận diện code block **không bao giờ được dùng lại bên ngoài ngữ cảnh Notion**: rời Notion là cache bị xóa ngay lập tức, và các ứng dụng thông thường không còn tốn bất kỳ thao tác Accessibility nào cho việc nhận diện này trên đường gõ phím.

### Fixed and Improved
- Logic nhận diện code block Notion được tách thành policy thuần (không phụ thuộc trạng thái hệ thống) kèm 7 test hồi quy khoá chặt bất biến "kết quả nhận diện không bao giờ sống ra ngoài Notion"; thêm cổng chặn rẻ theo bundle id trước khi chạm vào Accessibility.
- Đã xác minh thực tế bằng cách gõ Telex qua đường phím thật vào cửa sổ soạn thư Outlook — "cũng làm ra ngô ra khoai phết" ra đúng hoàn toàn; kiểm chứng thêm Notion code block không bị ảnh hưởng. Toàn bộ test suite đạt **365/365 tests**.

### Ghi chú nâng cấp
- Người dùng Microsoft Outlook nên cập nhật ngay. Không cần thao tác gì thêm sau khi cập nhật.
- Nếu sau khi cập nhật vẫn gặp mất dấu ở một ứng dụng nào đó, hãy mở issue kèm tên ứng dụng và ví dụ cụ thể để chúng tôi xử lý riêng cho ứng dụng đó.

## [3.3.5] - 2026-07-13

### Tổng quan
PHTV 3.3.5 là bản bổ sung tính năng theo đề xuất của cộng đồng: viết hoa đầu câu nay có thể loại trừ **linh hoạt theo ngôn ngữ gõ** cho từng ứng dụng, và lịch sử Clipboard có thể **tự động xóa theo thời gian**. Cả hai đều được thiết kế để không làm thay đổi bất kỳ thiết lập nào bạn đang dùng.

### Điểm nổi bật
- **Viết hoa đầu câu: loại trừ linh hoạt theo ngôn ngữ gõ (#152)**
  - Trước đây, khi đưa một ứng dụng vào danh sách **Ứng dụng không viết hoa**, tính năng viết hoa đầu câu bị tắt cho **cả tiếng Việt lẫn tiếng Anh** — không thể tách riêng.
  - Nay mỗi ứng dụng trong danh sách có thêm lựa chọn phạm vi: **Cả hai** / **Chỉ khi gõ tiếng Anh** / **Chỉ khi gõ tiếng Việt**.
  - Ví dụ đúng nhu cầu thực tế: trong IDE, chọn *Chỉ khi gõ tiếng Anh* để không bị viết hoa khi gõ code, nhưng khi chuyển sang gõ tiếng Việt (viết chú thích) thì vẫn tự viết hoa đầu câu bình thường. Ứng dụng văn phòng như Word không nằm trong danh sách thì vẫn viết hoa bình thường ở cả hai ngôn ngữ.
  - **Tương thích ngược hoàn toàn**: các ứng dụng bạn đã thêm từ trước giữ nguyên phạm vi **Cả hai** — cập nhật không làm thay đổi thiết lập sẵn có.

- **Tự động xóa lịch sử Clipboard theo thời gian (#209)**
  - Tuỳ chọn mới trong **Cài đặt > Lịch sử Clipboard**: tự động xóa các mục cũ hơn **3 ngày / 1 tuần / 1 tháng / 3 tháng**, hoặc **Không giới hạn**.
  - **Mặc định là Không giới hạn** — PHTV không tự xóa lịch sử của bạn cho tới khi bạn chủ động chọn một mốc thời gian.
  - Mục hết hạn được dọn ngay khi: mở bảng lịch sử, sao chép nội dung mới, đổi cài đặt, khởi động ứng dụng, và tự quét lại mỗi giờ (mục vẫn cũ đi kể cả khi bạn không sao chép gì thêm).
  - Ảnh và file đính kèm của mục bị xóa cũng được dọn khỏi ổ đĩa, không để lại rác.
  - Giới hạn theo thời gian hoạt động song song với **Số mục tối đa** đã có: mục hết hạn bị xóa trước, sau đó mới áp giới hạn số lượng.

### Fixed and Improved
- Cơ chế loại trừ viết hoa được tách đúng theo hai đường xử lý riêng biệt của PHTV (viết hoa tiếng Việt nằm trong engine, viết hoa tiếng Anh nằm trong lớp xử lý sự kiện phím), nên phạm vi ngôn ngữ được áp dụng chính xác ở mọi tình huống — kể cả khi chuyển đổi ngôn ngữ giữa chừng.
- Thiết lập hỏng hoặc giá trị lạ không bao giờ âm thầm tắt viết hoa đầu câu, và mục clipboard có ngày ở tương lai (đổi giờ hệ thống, khôi phục backup) không bao giờ bị xóa nhầm.
- Bổ sung 18 test hồi quy cho hai tính năng, gồm cả kiểm chứng tương thích ngược của dữ liệu đã lưu. Toàn bộ test suite đạt **358/358 tests**.

### Ghi chú nâng cấp
- Không cần thao tác gì sau khi cập nhật: cả hai tính năng đều giữ nguyên hành vi cũ cho tới khi bạn chủ động thay đổi.
- Muốn dùng ngay: mở **Cài đặt > Gõ tiếng Việt** để chọn phạm vi ngôn ngữ cho từng ứng dụng không viết hoa, và **Cài đặt > Lịch sử Clipboard** để đặt thời gian tự động xóa.

## [3.3.4] - 2026-07-11

### Tổng quan
PHTV 3.3.4 sửa dứt điểm phần còn sót của lỗi gõ tắt có dấu (#146): khi bật đồng thời **Gõ Tắt** của PHTV và **Text Replacements** của macOS, các phím tắt có dấu (ví dụ `cđ`, `đc`) không được mở rộng.

### Điểm nổi bật
- **Gõ tắt có dấu hoạt động ổn định khi bật đồng thời macOS Text Replacements (#146)**
  - Nguyên nhân: khi bật cả **Gõ Tắt** của PHTV lẫn **Text Replacements** của macOS, PHTV nhường việc thay thế cho macOS đối với các phím tắt trùng nhau. Nhưng bộ thay thế của macOS căn cứ vào ký tự người dùng gõ trực tiếp, nên không thể nhận ra phím tắt có dấu (ví dụ `cđ`, `đc`) — vốn được PHTV tạo ra bằng biến đổi Telex ("cdd" → "cđ"). Kết quả: các phím tắt có dấu không được mở rộng.
  - PHTV nay **luôn tự xử lý mọi phím tắt có dấu** (chứa ký tự tiếng Việt), chỉ nhường cho macOS những phím tắt thuần ASCII — nơi macOS hoạt động ổn định và tránh nhân đôi.
  - Áp dụng cho cả phím tắt do người dùng tạo trong PHTV lẫn phím tắt nhập từ macOS Text Replacements: `cđ → cũng được`, `đc → được`… nay hoạt động ổn định.

### Fixed and Improved
- `PHTVSystemTextReplacementService`: chỉ nhường phím tắt thuần ASCII cho macOS; mọi phím tắt chứa ký tự tiếng Việt đều do PHTV tự mở rộng — không còn bị "nuốt" khi hai hệ thống cùng bật.
- Bổ sung 4 test hồi quy cho luồng nhường/xử lý phím tắt có dấu và ASCII; xác minh các test thất bại trên bản chưa sửa và đạt sau khi áp dụng fix. Toàn bộ test suite đạt **340/340 tests**.

### Ghi chú nâng cấp
- Nếu bạn dùng gõ tắt có dấu (ví dụ `cđ → cũng được`) và có bật **Text Replacements** của macOS, hãy cập nhật bản này — các phím tắt có dấu nay mở rộng đúng.

## [3.3.3] - 2026-07-09

### Tổng quan
PHTV 3.3.3 là bản sửa lỗi khẩn cấp: trên macOS 27, ứng dụng thoát ngay khi gõ phím đầu tiên. Đây là bản cập nhật bắt buộc cho người dùng macOS 27, đặc biệt nếu bạn dùng bàn phím không phải bố cục US.

### Điểm nổi bật
- **Sửa lỗi thoát ứng dụng khi gõ bất kỳ phím nào trên macOS 27 (#208)**
  - Nguyên nhân: từ 3.3.1, PHTV xử lý phím trên một luồng riêng để giao diện không làm chậm việc gõ. Nhưng bước quy đổi bố cục bàn phím (dành cho bàn phím không phải US) lại hỏi hệ thống về bố cục đang dùng ngay trên luồng đó — thao tác này bắt buộc phải chạy ở luồng chính, và macOS 27 kiểm tra nghiêm ngặt điều này nên làm ứng dụng thoát ngay ở phím đầu tiên.
  - PHTV nay **dựng sẵn bảng quy đổi bố cục bàn phím trên luồng chính** (lúc khởi động và mỗi khi đổi nguồn nhập liệu). Luồng xử lý phím chỉ đọc bảng đã dựng sẵn nên không còn chạm vào hệ thống bố cục bàn phím — vừa hết crash, vừa bỏ được một bước tra cứu khỏi đường gõ phím.
  - Lưu ý: tuỳ chọn tương thích bố cục bàn phím được PHTV **tự bật cho bàn phím không phải US**, nên lỗi này ảnh hưởng phần lớn người dùng bàn phím quốc tế trên macOS 27.
- **Sửa một lỗi tiềm ẩn khác trong cùng đường xử lý**
  - Các phím bổ trợ (Shift, Command, Option…) khi bị đem đi quy đổi bố cục có thể gây lỗi ở tầng hệ thống. PHTV nay bỏ qua chúng — các phím này vốn không cần quy đổi.

### Fixed and Improved
- Tách toàn bộ phần chạm vào Carbon TSM ra khỏi luồng bắt phím; bổ sung cơ chế dựng lại bảng quy đổi có gom nhóm (coalescing) để không dồn tác vụ khi gõ nhanh.
- Bổ sung 3 test hồi quy khoá chặt bất biến "luồng bắt phím không bao giờ tự quy đổi bố cục", có xác minh test thất bại trên bản chưa sửa và đạt sau khi áp dụng fix.
- Toàn bộ test suite đạt **336/336 tests**.

### Ghi chú nâng cấp
- **Người dùng macOS 27 nên cập nhật ngay.** Nếu ứng dụng đang thoát mỗi lần gõ, hãy tải bản này từ trang phát hành; bản cũ không tự cập nhật được nếu bạn không gõ được phím nào.
- Người dùng macOS 14–26 không gặp lỗi này, nhưng vẫn nên cập nhật vì đường xử lý phím được tinh gọn thêm.

## [3.3.2] - 2026-07-09

### Tổng quan
PHTV 3.3.2 sửa xung đột giữa hai tính năng gõ: khi bật **Thêm dấu chấm khi gõ 2 lần phím cách**, tính năng **Viết hoa đầu câu** ngừng hoạt động. Bản này cũng bổ sung một số tên thương hiệu vào từ điển tiếng Anh để chúng không bị Telex biến dạng khi gõ.

### Điểm nổi bật
- **Hai tính năng nay hoạt động cùng nhau**
  - Khi gõ hai lần phím cách, macOS thay chúng bằng ". " — nhưng PHTV không nhìn thấy phím chấm nào nên không biết câu đã kết thúc, dẫn tới chữ tiếp theo không được viết hoa.
  - PHTV nay hiểu rằng phím cách thứ hai chính là dấu kết thúc câu, và tự viết hoa chữ đầu câu tiếp theo — đúng như khi bạn gõ dấu chấm rồi phím cách.
  - Áp dụng cho cả chế độ gõ tiếng Việt và tiếng Anh. Gõ một phím cách bình thường giữa hai từ vẫn không bị viết hoa.
- **Bổ sung tên thương hiệu vào từ điển tiếng Anh**
  - Thêm `lapaz`, `lapazfood`, `lapazfoods`: trước đây gõ "lapazfoods" trong chế độ tiếng Việt bị Telex biến thành "lâpzfôds"; nay được nhận diện là từ tiếng Anh và giữ nguyên.

### Fixed and Improved
- Engine và lõi xử lý phím nhận thêm trạng thái "double-space tạo dấu chấm" để đồng bộ quyết định viết hoa đầu câu giữa hai chế độ gõ.
- Bổ sung test hồi quy cho cả hai chế độ (tiếng Việt và tiếng Anh), và test khôi phục từ thương hiệu từ từ điển tích hợp.
- Xác minh các test mới thất bại trên bản chưa sửa và đạt sau khi áp dụng fix; toàn bộ test suite đạt **333/333 tests**.

### Ghi chú nâng cấp
- Nếu bạn dùng tuỳ chọn **Thêm dấu chấm khi gõ 2 lần phím cách** (Cài đặt > Gõ tiếng Việt) cùng với **Viết hoa đầu câu**, hãy cập nhật bản này — hai tính năng nay phối hợp đúng.

## [3.3.1] - 2026-07-09

### Tổng quan
PHTV 3.3.1 tập trung sửa dứt điểm các lỗi được cộng đồng báo cáo: gõ tiếng Việt trong khung code của Notion, gõ tắt có dấu ngừng hoạt động sau khi cập nhật, treo máy khi dùng nhiều tài khoản macOS, và hiện tượng thi thoảng gõ ra chữ chậm. Lõi xử lý phím được chuyển sang luồng riêng ưu tiên cao — gõ phím không còn phụ thuộc vào bất kỳ tác vụ giao diện nào của ứng dụng. Bổ sung tuỳ chọn "Thêm dấu chấm khi gõ 2 lần phím cách" (mặc định tắt).

### Điểm nổi bật
- **Sửa lỗi gõ trong khung code (/code) của Notion**
  - Nguyên nhân gốc: Notion (Electron) chỉ mở cây accessibility khi có ứng dụng yêu cầu — PHTV chưa từng yêu cầu, nên cơ chế nhận diện khung code không hoạt động, backspace tổng hợp bị editor nuốt gây ra chữ lặp kiểu "chaào mưừng".
  - PHTV nay tự kích hoạt cây accessibility của Notion, nhận diện khung code chính xác và thay chữ bằng cơ chế **chọn vùng + gõ đè nguyên tử** — không còn phụ thuộc backspace; có cơ chế chờ ổn định con trỏ để gõ nhanh không bị lệch ký tự.
- **Gõ tắt / Text Replacements hoạt động ổn định với mọi bảng mã (#146)**
  - Sửa lỗi gõ tắt **có dấu** ngừng hoạt động sau khi cập nhật hoặc đổi bảng mã: bảng tra cứu gõ tắt trước đây bị "đóng khung" theo bảng mã tại thời điểm nạp; nay tự dựng lại theo đúng bảng mã đang dùng (kể cả khi Chuyển thông minh đổi bảng theo ứng dụng hoặc trong ngữ cảnh Spotlight).
  - Không còn phải mở tab Gõ tắt "gõ vài từ" để kích lại sau khi cập nhật.
- **Hết treo máy khi dùng nhiều tài khoản macOS (#196)**
  - Instance PHTV ở tài khoản nền không còn kiểm tra hay tự cài bản cập nhật: chỉ phiên đang giữ màn hình mới được phép — chấm dứt kịch bản tài khoản nền thay file ứng dụng ngay dưới chân tài khoản đang dùng.
  - Khi quay lại phiên, nếu lịch kiểm tra cập nhật đã quá hạn thì PHTV kiểm tra bù ngay.
- **Gõ phím không còn thi thoảng bị khựng (#205, #206)**
  - Bộ bắt phím được chuyển từ main thread sang **luồng riêng ưu tiên tương tác cao**: cửa sổ Cài đặt, kiểm tra cập nhật, picker hay bất kỳ việc giao diện nào cũng không thể làm chậm việc gõ nữa.
  - Đồng thời sửa lỗi crash tiềm ẩn trên macOS mới khi đọc nguồn bàn phím từ luồng bắt phím (TIS yêu cầu main thread): nay dùng cache và làm mới bất đồng bộ trên main thread.
- **Tuỳ chọn mới: "Thêm dấu chấm khi gõ 2 lần phím cách" (mặc định tắt)**
  - Nằm trong tab Gõ tiếng Việt > Tối ưu gõ, điều khiển trực tiếp thiết lập hệ thống macOS: mặc định PHTV tắt để hai phím cách ra đúng hai dấu cách khi gõ tiếng Việt; bật lại nếu bạn muốn dùng tính năng này của macOS.

### Fixed and Improved
- Thêm `ensureElectronAccessibility` (bật cây AX của Notion khi thành ứng dụng trước) và `selectBackwardForTypeover` (chọn vùng qua AX với retry-verify, tự khôi phục con trỏ khi thất bại).
- Bảng tra cứu gõ tắt lưu payload gốc và memoize theo từng bảng mã; nạp gõ tắt sau khi nạp cài đặt runtime lúc khởi động.
- Sparkle nhận biết phiên console (`PHTVSessionConsoleService` + chặn trong `SPUUpdaterDelegate`); chuyển kiểm tra nguồn bàn phím sang mô hình cache stale-while-revalidate; `autoEnableIfNeeded` của layout compat tự chuyển về main thread.
- Bổ sung 9 unit test mới (gõ tắt theo bảng mã, chính sách cập nhật theo phiên) — tổng cộng 325 test, tất cả đều đạt; kiểm chứng end-to-end tự động trên Notion và TextEdit.

### Ghi chú nâng cấp
- Bản cập nhật khuyến nghị cho tất cả người dùng, đặc biệt nếu bạn: gõ trong khung code của Notion, dùng gõ tắt có dấu, dùng nhiều tài khoản macOS trên một máy, hoặc từng thấy gõ thi thoảng bị chậm.
- Tuỳ chọn "Thêm dấu chấm khi gõ 2 lần phím cách" mặc định tắt — nếu bạn thích tính năng này của macOS, bật lại trong Cài đặt > Gõ tiếng Việt.

## [3.3.0] - 2026-07-08

### Tổng quan
PHTV 3.3.0 là bản cập nhật lớn về hiệu năng và độ gọn nhẹ: dung lượng sau cài đặt giảm khoảng **75 MB** nhờ định dạng từ điển hoàn toàn mới, lõi xử lý phím được tinh gọn để mỗi phím gõ tốn ít tài nguyên hơn đáng kể, trải nghiệm cấp quyền được thiết kế lại thân thiện hơn, và ứng dụng nay **tự dọn dẹp tàn dư của phiên bản cũ** sau mỗi lần cập nhật.

### Điểm nổi bật
- **Nhẹ hơn ~75 MB sau cài đặt — định dạng từ điển PHT5**
  - Từ điển tiếng Anh (phục vụ tính năng tự khôi phục từ tiếng Anh) giảm từ **81,4 MB xuống 8,2 MB**; từ điển Telex tiếng Việt giảm từ **1,85 MB xuống 0,19 MB**.
  - Định dạng trie nén thưa (sparse) mới: mỗi nút chỉ lưu các nhánh thực sự tồn tại thay vì bảng 26 con trỏ cố định, nhưng vẫn được nạp trực tiếp bằng memory-mapping — **không tốn thêm RAM hay thời gian giải nén khi khởi động**.
  - Đã xác minh tự động: đầy đủ 371.125 từ tra cứu chính xác, không có kết quả dương tính giả; giữ tương thích ngược với định dạng cũ.
- **Gõ phím nhẹ và mượt hơn**
  - Lõi xử lý sự kiện phím nay đọc toàn bộ trạng thái engine và cài đặt runtime bằng **một lần khóa duy nhất cho mỗi phím gõ** thay vì hơn 100 lần như trước, đồng thời đảm bảo mọi quyết định trong một phím gõ đều dựa trên một góc nhìn cài đặt nhất quán.
  - Vòng gửi ký tự (kể cả gõ tắt/macro) không còn khóa engine cho từng ký tự riêng lẻ.
  - Tìm kiếm emoji nhanh hơn rõ rệt: chỉ mục tìm kiếm được dựng sẵn một lần thay vì chuẩn hóa lại ~9.000 từ khóa cho mỗi ký tự người dùng nhập; bảng bỏ dấu tiếng Việt không còn bị khởi tạo lại ở mỗi lần gọi.
- **Trải nghiệm cấp quyền được thiết kế lại**
  - Khi PHTV phát hiện mất quyền (Trợ năng / Giám sát đầu vào), bảng hướng dẫn nay mở **thẳng vào bước "Quyền truy cập"** kèm đúng trang System Settings cần thiết — không phải bấm qua các bước giới thiệu như trước.
  - Trong lần cài đặt đầu tiên, System Settings không còn bật đè lên màn hình chào mừng; cửa sổ cấp quyền chỉ mở đúng lúc người dùng tới bước hướng dẫn cấp quyền, khi đang đọc chỉ dẫn từng bước.
  - Khi cả hai quyền được cấp đủ, onboarding hiển thị xác nhận rồi **tự động chuyển sang bước hoàn tất**; bổ sung ghi chú cho biết có thể cấp quyền sau nếu muốn.
  - Mục cấp quyền trên menu bar nay dẫn vào luồng hướng dẫn đầy đủ với trạng thái quyền cập nhật trực tiếp.
- **Tự dọn dẹp thông minh sau khi cập nhật**
  - Cơ chế bảo trì mới chạy **một lần duy nhất sau mỗi lần cập nhật phiên bản**, ở mức ưu tiên thấp, không ảnh hưởng khởi động.
  - Chỉ dọn theo danh sách cho phép tường minh trong các vị trí thuộc sở hữu của PHTV: khóa cài đặt cũ đã hoàn tất di trú (chỉ xóa khi giá trị mới đã tồn tại — không bao giờ làm mất cài đặt), và file media tạm cũ hơn 3 ngày.
  - Nền tảng này cho phép các phiên bản tương lai bổ sung quy tắc dọn dẹp một cách an toàn, có kiểm soát.

### Fixed and Improved
- Thêm `PHTVEngineHookSnapshot` và `PHTVEventDispatchSettings`: chụp kết quả engine + cài đặt runtime trong một lần khóa cho toàn bộ đường xử lý phím.
- Gom logic gửi ký tự từng bước có nhịp CLI (trước đây trùng lặp ở hai nơi) về `PHTVSendSequenceService.sendItemsStepByStep`; loại bỏ biến đếm không còn tác dụng trong đường gửi ký tự.
- `EmojiDatabase`: thêm chỉ mục tìm kiếm dựng sẵn và bảng tra cứu emoji theo ký tự, giúp lưới "dùng gần đây" không phải quét toàn bộ cơ sở dữ liệu mỗi lần hiển thị.
- Lịch sử Clipboard: loại so sánh trùng lặp toàn nội dung độ phức tạp bậc hai khi thêm mục mới; đường dẫn file lịch sử không còn tạo lại thư mục ở mỗi lần lưu.
- Bộ sinh từ điển (`generate_dict_binary.swift`) và bộ nạp trie đồng bộ định dạng PHT5, kèm kiểm tra biên đầy đủ khi đọc dữ liệu.
- Thêm `PHTVUpdateMaintenanceService` với phần chính sách tách thuần để kiểm thử; bổ sung 9 unit test mới (tổng cộng 316 test, tất cả đều đạt).

### Ghi chú nâng cấp
- Đây là bản cập nhật khuyến nghị cho tất cả người dùng: gõ nhẹ hơn, chiếm ít dung lượng đĩa hơn rõ rệt và quy trình cấp quyền dễ theo dõi hơn.
- Không cần thao tác gì sau khi cập nhật: từ điển định dạng mới nằm sẵn trong ứng dụng, và lần khởi động đầu tiên sẽ tự chạy dọn dẹp tàn dư phiên bản cũ một lần ở chế độ nền.
- Nếu trước đây bạn từng bị kẹt ở bước cấp quyền, hãy mở lại hướng dẫn từ menu bar — luồng mới sẽ đưa bạn thẳng tới đúng bước và đúng trang System Settings cần bật.

## [3.2.5] - 2026-06-11

### Tổng quan
PHTV 3.2.5 đồng bộ hóa toàn diện hệ thống phím tắt của PHTV Picker (Emoji) và Lịch sử Clipboard (Clipboard History), mang lại trải nghiệm phân biệt phím bổ trợ Trái/Phải (Left/Right Modifiers) nhất quán trên toàn bộ ứng dụng.

### Điểm nổi bật
- **Phân biệt phím sửa đổi Trái/Phải cho PHTV Picker & Clipboard**
  - Hỗ trợ ghi nhận đầy đủ cờ thiết bị của các phím bổ trợ khi người dùng gán phím tắt cho Picker và Clipboard.
  - Hiển thị trực quan nhãn phím tắt kèm chỉ thị "Trái" / "Phải" bằng Tiếng Việt (ví dụ: `⌥ Trái + E`, `⌃ Phải + V`).
- **Nâng cấp cơ chế so khớp phím tắt**
  - Tối ưu hóa `EmojiHotkeyManager` và `ClipboardHotkeyManager` để so khớp chính xác phím bổ trợ bên Trái hay bên Phải đối với cả tổ hợp phím thông thường (Key Down) và chế độ phím tắt đơn lẻ (Modifier-only).
  - Tự động tương thích ngược với các cấu hình phím tắt cũ (mặc định chấp nhận cả hai bên nếu cấu hình cũ không phân biệt Trái/Phải).

### Fixed and Improved
- Tích hợp hàm kiểm tra `matchesModifiers` linh hoạt cho cả hai trình quản lý phím tắt, giúp loại bỏ các hành vi kích hoạt nhầm phím tắt từ phím bổ trợ đối diện.
- Sửa đổi các view cấu hình phím tắt để lưu trữ chính xác thông tin cờ thiết bị thô (`rawFlags`).

## [3.2.4] - 2026-06-11

### Tổng quan
PHTV 3.2.4 mang đến hai cải tiến quan trọng về tính tương thích và hệ thống phím tắt: khắc phục triệt để lỗi xáo trộn chữ khi gõ tiếng Việt trên Safari (đặc biệt là các rich-text editor như TikTok Studio) và nâng cấp toàn diện hệ thống phím tắt chuyển đổi để phân biệt rõ ràng các phím bổ trợ bên Trái/Phải cũng như hoạt động ổn định với phím đơn lẻ.

### Điểm nổi bật
- **Khắc phục lỗi gõ tiếng Việt trong trình duyệt Safari**
  - Tự động nhận diện ngữ cảnh nhập liệu trong Safari: Khi người dùng gõ trên thanh địa chỉ (Address Bar), PHTV giữ nguyên chiến lược gõ từng bước để tránh lỗi nhân đôi ký tự.
  - Khi người dùng gõ trong nội dung trang web (Web Content - ví dụ như ô mô tả của TikTok Studio), PHTV tự động chuyển sang cơ chế gửi văn bản tổ hợp Unicode một lần (tương tự Chrome). Thay đổi này giúp DOM/React state của trang web không bị mất đồng bộ, giải quyết dứt điểm hiện tượng xáo trộn ký tự.
- **Phân biệt phím sửa đổi Trái/Phải (Left/Right Modifiers)**
  - Hệ thống phím tắt chuyển đổi ngôn ngữ hiện tại đã phân biệt chính xác các phím bổ trợ bên Trái hoặc bên Phải (ví dụ: `Option Trái + Z` sẽ không bị kích hoạt nhầm bởi `Option Phải + Z`).
  - Tên phím tắt hiển thị trong giao diện Cài đặt trực quan bằng Tiếng Việt (ví dụ: `⌥ Trái + Z`, `⌘ Phải + Space`).
- **Sửa lỗi phím tắt đơn lẻ ở phím tắt chính**
  - Khắc phục lỗi phím tắt chính không hoạt động khi được gán phím bổ trợ đơn lẻ (Shift, Fn, Control, Option, Command) trong khi phím tắt phụ vẫn hoạt động bình thường.
  - Đồng nhất và tối ưu hóa logic so khớp phím đơn lẻ cho cả phím tắt chính và phụ, đảm bảo nhận diện chính xác ở cả cấp độ KeyCode và Modifier Flags.

### Fixed and Improved
- Tích hợp kiểm tra `PHTVHotkeyService.singleModifierHotkeyStatus` vào `handleModifierPress` và `handleModifierRelease` để xử lý chính xác và ổn định các phím bổ trợ đơn lẻ.
- Cập nhật `phtv_normalizeSwitchKeyStatus` để cho phép các cờ Trái/Phải đi qua bộ lọc khi tải cấu hình từ UserDefaults.
- Bổ sung unit tests kiểm tra độ độc lập của phím bổ trợ Trái/Phải cho phím tắt đơn lẻ, đảm bảo tính ổn định lâu dài của hệ thống.

### Ghi chú nâng cấp
- Đây là bản cập nhật khuyến nghị cho tất cả người dùng Safari và những người dùng muốn cấu hình phím tắt chuyển đổi ngôn ngữ linh hoạt, chi tiết hơn.
- Nếu bạn gặp bất kỳ vấn đề nào sau khi cập nhật, hãy kiểm tra lại cấu hình phím tắt trong phần Cài đặt của PHTV để đảm bảo các phím tắt được ghi nhận chính xác theo mong muốn của bạn.

### Tổng quan
PHTV 3.1.8 tập trung sửa lỗi **Clipboard History không dán lại được ảnh hoặc file cũ**. Trước đây, một số ảnh chụp màn hình hoặc file đã copy có thể hiển thị trong lịch sử clipboard nhưng khi chọn lại và nhấn Enter thì không dán được, đặc biệt với các mục không phải mục clipboard gần nhất.

Nguyên nhân chính là clipboard của macOS có thể chứa cả dữ liệu ảnh và `file-url`. Khi lưu lịch sử, PHTV giữ được dữ liệu ảnh nhưng lúc dán lại lại ưu tiên đường dẫn file trước. Với screenshot hoặc file do app khác tạo, quyền truy cập file-url/sandbox extension có thể hết hiệu lực sau một thời gian, dẫn đến lỗi không dán được.

### Điểm nổi bật
- **Dán lại ảnh cũ ổn định hơn**
  - Nếu một mục Clipboard History có dữ liệu ảnh, PHTV nay ưu tiên dán lại chính dữ liệu ảnh đã lưu thay vì dán đường dẫn file tạm.
  - Sửa lỗi các mục kiểu `Screenshot ... .png` hiển thị trong lịch sử nhưng dán lại không ra nội dung.
  - Khi chuẩn bị paste ảnh, PHTV ghi lại cả PNG/TIFF phù hợp để nhiều ứng dụng đích nhận ảnh tốt hơn.
- **Dán lại file cũ đáng tin cậy hơn**
  - Khi clipboard chứa file, PHTV tạo thêm bản cache nội bộ cho các file nhỏ hợp lý.
  - Khi người dùng dán lại từ lịch sử, PHTV ưu tiên bản cache nội bộ; nếu cache không còn nhưng file gốc vẫn tồn tại thì tự fallback về đường dẫn gốc.
  - Cách này giảm phụ thuộc vào sandbox extension tạm thời của pasteboard macOS.
- **Dọn dữ liệu phụ tự động**
  - Cache file của Clipboard History được xoá khi người dùng xoá item, xoá toàn bộ lịch sử hoặc khi lịch sử bị giới hạn theo số mục tối đa.
  - Khi khởi động lại, PHTV cũng dọn các cache mồ côi không còn item tương ứng.
- **Hiển thị log cập nhật cho người dùng**
  - Cập nhật appcast arm64 và Intel để Sparkle hiển thị ghi chú bản 3.1.8 trong cửa sổ chuẩn bị cập nhật.
  - Người dùng có thể đọc rõ bản này sửa gì trước khi tải/cài đặt cập nhật.

### Fixed and Improved
- Thêm `ClipboardHistoryFileReference` để lưu metadata file, đường dẫn gốc và đường dẫn cache nội bộ.
- Thêm `ClipboardHistoryFileCache` để cache file clipboard vào Application Support của PHTV.
- Thêm resolver riêng cho paste payload, đảm bảo thứ tự ưu tiên: ảnh đã lưu > file khả dụng/cache > văn bản.
- Cải thiện xử lý pasteboard cho ảnh để tránh dán nhầm `public.file-url` đã hết quyền.
- Giữ tương thích với lịch sử clipboard cũ chưa có trường `fileReferences`.
- Bổ sung regression tests cho ảnh kèm file URL, cache file, fallback file gốc và decode lịch sử cũ.

### Ghi chú nâng cấp
- Đây là bản nên cập nhật nếu bạn dùng **Lịch sử Clipboard** để lưu ảnh chụp màn hình, ảnh copy từ app khác hoặc file trong Finder.
- Các mục ảnh/file mới được copy sau khi cập nhật sẽ ổn định nhất vì có thêm dữ liệu/cache mới.
- Một số mục file rất cũ vẫn có thể không dán lại được nếu file gốc đã bị xoá và trước đó chưa có cache nội bộ.

## [3.1.7] - 2026-05-21

### Tổng quan
PHTV 3.1.7 bổ sung chế độ **Lau bàn phím**, giúp người dùng tạm chặn phím bấm trong một khoảng thời gian ngắn để vệ sinh bàn phím an toàn hơn mà không cần thoát ứng dụng.

Bản này cũng hoàn thiện tài liệu người dùng và tài liệu kỹ thuật sau thay đổi quyền nhập liệu ở 3.1.6: PHTV nay giải thích rõ hai quyền cần thiết trên macOS là **Trợ năng** và **Giám sát đầu vào**, đồng thời mô tả cách xử lý khi quyền bị kẹt do TCC.

### Điểm nổi bật
- **Lau bàn phím**
  - Thêm tab `Lau bàn phím` trong Cài đặt.
  - Cho phép chọn thời lượng 30 giây, 1 phút, 2 phút hoặc 5 phút.
  - Khi bật, PHTV tạm bỏ qua `keyDown`, `keyUp` và `flagsChanged`; chuột/trackpad vẫn hoạt động để người dùng bấm Dừng.
  - Chế độ tự tắt khi hết thời gian để tránh người dùng bị kẹt.
  - Có thể mở nhanh từ menu bar: `Công cụ` > `Lau bàn phím...`.
- **Hiển thị release notes cho người dùng**
  - Cập nhật appcast arm64 và Intel để Sparkle hiển thị ghi chú bản 3.1.7 trong cửa sổ cập nhật.
  - Nội dung release notes tập trung vào tính năng mới, quyền cần thiết và lưu ý sau khi cập nhật.
- **Tài liệu đầy đủ hơn**
  - Cập nhật README, hướng dẫn cài đặt, FAQ, kiến trúc, đóng góp và bảo mật.
  - Làm rõ app hiện dùng event tap của app chính, không còn target InputMethodKit thử nghiệm.
  - Thêm hướng dẫn xử lý khi macOS báo thiếu quyền hoặc giữ quyền cũ.

### Fixed and Improved
- Thêm `PHTVKeyboardCleaningService` để quản lý trạng thái Lau bàn phím bằng state có khóa, tự hết hạn theo thời gian.
- Nối chế độ Lau bàn phím vào event tap hiện có để chặn sự kiện bàn phím ở tầng runtime.
- Thêm trạng thái, thanh tiến trình và nút Dừng trong giao diện Settings.
- Thêm regression tests cho việc chặn phím, tự hết hạn, dừng thủ công và giới hạn thời lượng an toàn.
- Dọn các script/artefact cũ liên quan đến `PHTVInputMethod` không còn dùng.

### Ghi chú nâng cấp
- Đây là bản nên cập nhật cho người dùng muốn vệ sinh bàn phím laptop hoặc bàn phím rời mà không vô tình nhập ký tự.
- Tính năng Lau bàn phím cần đủ hai quyền nhập liệu của PHTV: `Accessibility` và `Input Monitoring`.
- Nếu nút Bắt đầu bị khóa, hãy mở Cài đặt PHTV và cấp đủ quyền theo hướng dẫn trong tab Lau bàn phím hoặc Onboarding.

## [3.1.6] - 2026-05-20

### Tổng quan
PHTV 3.1.6 tập trung vào độ ổn định khi cấp quyền trên macOS và dọn lại project để chỉ giữ bộ gõ chính. Từ phiên bản này, ứng dụng nhận diện rõ cả hai quyền cần thiết để bộ gõ hoạt động ổn định: **Trợ năng** và **Giám sát đầu vào**.

Trên một số máy, PHTV có thể đã được cấp Trợ năng nhưng vẫn không bắt được phím vì thiếu Giám sát đầu vào. Bản cập nhật này hướng dẫn người dùng cấp đúng cả hai quyền và tự kiểm tra lại trạng thái quyền sau khi macOS áp dụng thay đổi.

Ngoài ra, nếu macOS giữ lại một mục quyền cũ/hỏng khiến PHTV vẫn báo mất Trợ năng dù người dùng đã cấp lại, PHTV sẽ làm mới riêng entry TCC của quyền đang thiếu trước khi mở System Settings để người dùng bật lại.

### Điểm nổi bật
- **Yêu cầu đủ 2 quyền nhập liệu**
  - PHTV nay kiểm tra riêng quyền `Accessibility` và `Input Monitoring`.
  - Onboarding hiển thị trạng thái của từng quyền để người dùng biết chính xác còn thiếu bước nào.
  - Nút hướng dẫn sẽ mở đúng mục cần cấp tiếp theo trong System Settings.
  - Khi người dùng cấp quyền xong, PHTV tự nhận diện lại và khởi tạo event tap tốt nhất có thể.
- **Tự phục hồi quyền tốt hơn**
  - Không còn retry event tap sai hướng khi máy đang thiếu Giám sát đầu vào.
  - Khi người dùng mở lại quyền đang thiếu, PHTV reset riêng entry TCC của Trợ năng hoặc Giám sát đầu vào để tránh trạng thái quyền bị kẹt.
  - TCC notification và polling runtime cùng cập nhật trạng thái hai quyền.
  - Trạng thái trên Settings, menu bar và báo cáo lỗi phản ánh đúng nguyên nhân: thiếu Trợ năng, thiếu Giám sát đầu vào, đang chờ khởi tạo, hoặc đã sẵn sàng.
- **Dọn project macOS**
  - Xoá target thử nghiệm `PHTVInputMethod`.
  - Xoá target test `PHTVInputMethodTests` và các source liên quan.
  - Scheme `PHTV` chỉ còn build app chính và `PHEngineTests`.
- **Sửa lỗi xoá văn bản đã chọn**
  - Cải thiện xử lý phím Delete/Backspace khi đang có vùng chọn.
  - Giảm khả năng bộ gõ can thiệp sai khi người dùng chỉ muốn xoá đoạn text đã bôi đen.

### Fixed and Improved
- Tách trạng thái runtime thành các pha riêng cho `accessibilityRequired`, `inputMonitoringRequired`, `waitingForEventTap`, `relaunchPending` và `ready`.
- Thêm kiểm tra `CGPreflightListenEventAccess()` và prompt `CGRequestListenEventAccess()` cho quyền Giám sát đầu vào.
- Cải thiện luồng mở System Settings cho cả Trợ năng và Giám sát đầu vào.
- Thêm guided repair dùng `tccutil reset Accessibility` và `tccutil reset ListenEvent` cho bundle hiện tại khi người dùng chủ động mở lại quyền đang thiếu.
- Cập nhật Onboarding, Settings status card, menu bar và bug report để hiển thị đủ thông tin quyền.
- Bổ sung regression tests cho readiness, guidance step, relaunch policy và event tap recovery khi thiếu Input Monitoring.
- Gỡ toàn bộ target `PHTVInputMethod`/`PHTVInputMethodTests` khỏi Xcode project.

### Ghi chú nâng cấp
- Đây là bản nên cập nhật cho tất cả người dùng, đặc biệt nếu PHTV không hoạt động dù đã cấp Trợ năng.
- Sau khi cập nhật, nếu macOS yêu cầu quyền, hãy cấp cả:
  - `System Settings` > `Privacy & Security` > `Accessibility` > bật PHTV.
  - `System Settings` > `Privacy & Security` > `Input Monitoring` > bật PHTV.
- Nếu PHTV vẫn chưa hoạt động ngay sau khi cấp quyền, hãy thoát hẳn PHTV và mở lại. Một số phiên bản macOS cần vài giây hoặc một lần mở lại ứng dụng để TCC áp dụng quyền mới.

## [3.1.5] - 2026-05-20

### Tổng quan
PHTV 3.1.5 là bản cập nhật quan trọng về phân phối và bảo mật. Từ phiên bản này, PHTV được build và ký bằng tài khoản Apple Developer với chứng chỉ Developer ID, giúp macOS nhận diện ứng dụng rõ ràng hơn và giảm cảnh báo khi cài đặt trên máy người dùng.

Do ứng dụng đã được ký bằng danh tính Apple Developer mới, macOS có thể yêu cầu người dùng cấp lại quyền Trợ năng một lần sau khi cập nhật. Đây là hành vi bình thường của macOS/TCC khi danh tính ký số của ứng dụng thay đổi.

### Điểm nổi bật
- **Ký bằng Apple Developer**
  - PHTV nay được ký bằng chứng chỉ Developer ID Application.
  - Bản phát hành có danh tính ứng dụng rõ ràng hơn với macOS.
  - Cải thiện độ tin cậy khi tải, cài đặt và chạy PHTV trên các phiên bản macOS mới.
- **Hỗ trợ notarization cho macOS**
  - Workflow phát hành đã sẵn sàng submit bản DMG lên Apple notarization.
  - DMG được staple notarization ticket sau khi Apple xác thực thành công.
  - Giảm khả năng macOS Gatekeeper chặn app khi người dùng mở lần đầu.
- **Cần cấp lại quyền Trợ năng một lần**
  - Sau khi cập nhật lên PHTV 3.1.5, nếu bộ gõ không hoạt động ngay, hãy mở `System Settings` > `Privacy & Security` > `Accessibility`.
  - Tìm `PHTV`, tắt rồi bật lại quyền cho PHTV, hoặc xóa PHTV cũ và thêm lại PHTV mới.
  - Thoát hẳn PHTV và mở lại ứng dụng.
  - Người dùng chỉ cần thực hiện bước này một lần sau khi chuyển sang bản đã ký bằng Apple Developer.

### Fixed and Improved
- Cải thiện quy trình build release cho macOS.
- Kiểm tra chữ ký ứng dụng và entitlements trong workflow phát hành.
- Giữ đúng quyền cần thiết của PHTV khi ký lại app bundle.
- Chuẩn bị quy trình phát hành ổn định hơn cho các bản cập nhật tiếp theo.

### Ghi chú nâng cấp
- Đây là bản nên cập nhật cho tất cả người dùng.
- Nếu PHTV báo đã có quyền Trợ năng nhưng không gõ được, hãy cấp lại quyền Trợ năng theo hướng dẫn ở trên.
- Nếu macOS vẫn giữ cache quyền cũ, hãy khởi động lại máy sau khi cấp lại quyền.

## [2.9.6] - 2026-04-19

### Fixed
- **Lặp phím dấu Telex trên từ đã mang dấu**: Sửa lỗi khi gõ lại cùng phím dấu trên một âm tiết đã có dấu có thể chèn thêm ký tự thường thay vì gỡ hoặc đổi dấu
  - Ví dụ: `porr` giờ trả về `por` thay vì `pỏr`
  - Nguyên nhân: nhánh ưu tiên giữ từ tiếng Anh đã chặn phím dấu quá sớm, khiến engine không kịp xử lý thao tác toggle dấu trên từ đang mang dấu
  - Đã bổ sung regression test cho cả render nội bộ và runtime output để tránh lỗi tái diễn

### Improved
- **Tương thích Apple Mail tốt hơn**: Thêm `com.apple.mail` vào các danh sách nhận diện ứng dụng dùng chiến lược gõ từng bước và Unicode tổ hợp
  - Cải thiện độ ổn định khi soạn thư trong Mail, đặc biệt ở các ô nhập có hành vi chỉnh sửa giống trình duyệt hoặc web app

## [2.6.7] - 2026-03-14

### Fixed
- **Backspace sau khôi phục tiếng Anh (#146)**: Sửa lỗi không thể xoá từ tiếng Anh được khôi phục để gõ lại tiếng Việt — phải xoá thêm cả dấu cách phía trước mới gõ được bình thường
  - Nguyên nhân: engine không lưu raw key states của từ vừa restore vào lịch sử (`typingStates`), khiến Backspace phục hồi sai trạng thái cũ và gây lệch giữa màn hình và engine
  - Cách sửa: lưu raw key states của từ tiếng Anh vào `typingStates` và xoá lịch sử cũ ngay khi restore; Backspace giờ hoạt động đúng: xoá space → khôi phục từ → xoá từng chữ → session sạch

### Added
- **Bản dựng riêng cho chip M và Intel**: Từ phiên bản này, PHTV được phân phối thành hai bản riêng biệt
  - `PHTV-2.6.7-arm64` dành cho Mac chip M (Apple Silicon) — nhẹ hơn, không mang code dư thừa
  - `PHTV-2.6.7-intel` dành cho Mac chip Intel (x86_64)
  - Bộ gõ tự động chọn đúng feed cập nhật theo CPU (`appcast.xml` cho arm64, `appcast-intel.xml` cho Intel)
  - **Người dùng Intel trên phiên bản cũ (≤ 2.6.6):** vui lòng tải thủ công `PHTV-2.6.7-intel.dmg` từ trang Releases

### Improved
- **Nhận diện từ tiếng Anh chính xác hơn**: Cải tiến logic phát hiện tổ hợp phụ âm không tồn tại trong tiếng Việt
  - Thêm nhận diện chữ cái đầu `f`, `j`, `w`, `z` (flutter, javascript, webpack, zoom)
  - Thêm tổ hợp 2 chữ: `kn` (knife, know)
  - Thêm tổ hợp 3 chữ: `chr`, `shr`, `str`, `spr`, `scr`, `thr` (chrome, shrink, string...)
  - Từ ≥ 7 ký tự có tổ hợp tiếng Anh được ưu tiên khôi phục dù trùng mẫu Telex
- **Từ điển tiếng Anh mở rộng** (+900 từ): Bổ sung hàng loạt từ chuyên ngành thường thiếu trong từ điển chuẩn
  - Viết tắt kỹ thuật: `sdk`, `gui`, `npm`, `pnpm`, `jwt`, `saml`, `oauth`, `grpc`, `tls`, `vpn`, `xss`, `csrf`, `cdn`, `ssr`, `pwa`...
  - AI/ML: `llm`, `gpt`, `openai`, `chatgpt`, `langchain`, `gemini`, `mistral`, `quantization`, `tokenizer`, `hallucination`
  - DevOps/Cloud: `kubectl`, `argocd`, `nginx`, `traefik`, `serverless`, `monorepo`, `webhook`, `hotfix`, `changelog`
  - Monitoring: `datadog`, `dynatrace`, `newrelic`, `splunk`, `kibana`, `opentelemetry`
  - Database/Messaging: `clickhouse`, `influxdb`, `rabbitmq`, `nats`, `protobuf`

### Performance
- **Tối ưu định dạng trie nhị phân (PHT4)**: Giảm kích thước `en_dict.bin` từ 103 MB xuống **78 MB** (−24%)
  - Con trỏ node: `UInt32` (4 byte) → `UInt24` (3 byte); kích thước node: 105 → 79 byte
  - Giữ nguyên toàn bộ 370.900+ từ, không trim

## [2.5.9] - 2026-02-23

### Added
- **Lịch sử Clipboard** — Tính năng mới lưu lại nội dung đã sao chép (văn bản, ảnh, đường dẫn file) và dán nhanh bằng phím tắt
  - Phím tắt mặc định: **⌃V** (Control + V), tuỳ chỉnh trong Cài đặt → Phím tắt
  - Tuỳ chỉnh số mục lưu tối đa (10–100, mặc định 30)
  - Tìm kiếm trong lịch sử clipboard
  - Giao diện Liquid Glass đồng bộ với PHTV Picker (macOS Tahoe)
  - Mặc định **tắt** — bật trong Cài đặt → Phím tắt → Lịch sử Clipboard
  - Toggle nhanh từ menu thanh trạng thái
- **Tuỳ chọn khôi phục phím khi gõ sai** — Đưa chức năng khôi phục phím khi gõ sai chính tả ra cài đặt để người dùng bật/tắt
  - Truy cập tại Cài đặt → Bộ gõ → Khôi phục phím khi gõ sai
  - Toggle nhanh từ menu thanh trạng thái → Tính năng → Khôi phục

## [2.1.4] - 2026-01-26

### Fixed
- **Terminal Commands Not Working (#121)**: Sửa lỗi các lệnh như `clear`, `grep`, `printf` không hoạt động đúng trong Terminal khi bật chế độ tiếng Việt
  - Thêm logic nhận diện sớm các tổ hợp phụ âm không có trong tiếng Việt (bl, br, cl, cr, dr, fl, fr, gl, gr, pl, pr, sc, sk, sl, sm, sn, sp, st, sw, tw, wr)

### Changed
- **Onboarding UI**: Thiết kế lại các thẻ công tắc trong bước "Tính năng cơ bản" với chiều cao đồng nhất
- **Settings Reorganization**: Gộp phần "Cơ bản" vào "Tối ưu gõ" để giao diện gọn gàng hơn
- **New Onboarding Feature**: Thêm công tắc "Giữ nguyên từ tiếng Anh" vào Onboarding

### Removed
- **Spell Check UI**: Loại bỏ giao diện (tính năng luôn bật)
- **Z/F/W/J Consonants UI**: Loại bỏ giao diện (tính năng luôn bật)
- **Restore on Invalid Word**: Loại bỏ hoàn toàn tính năng này
- **Search Items**: Cập nhật danh sách tìm kiếm, loại bỏ các mục đã xóa
- **Bug Report**: Loại bỏ thông tin các tính năng đã xóa khỏi báo cáo debug

## [2.1.1] - 2026-01-25

### Changed
- **Giao diện Glass tinh tế**: Tinh chỉnh hiệu ứng glass và hình nền trong phần Cài đặt.
- **Tối ưu tương thích**: Loại bỏ xử lý đặc biệt cho Raycast, cải thiện tính ổn định với launcher bên thứ ba.

## [2.1.0] - 2026-01-25

### Added
- **Onboarding System Settings Step**: Thêm bước hướng dẫn cài đặt hệ thống trong quy trình Onboarding
  - Hướng dẫn trực quan để tắt các tính năng tự động sửa lỗi của macOS
  - Thêm hình ảnh minh họa cài đặt Input Source trong System Settings
- **Image Zoom in Onboarding**: Click vào ảnh để xem phóng to với icon kính lúp
- **Help Button in Settings**: Thêm nút '?' vào thanh công cụ Settings để xem lại Onboarding

### Changed
- Cập nhật README.md và INSTALL.md với cảnh báo về cài đặt macOS

## [1.8.8] - 2026-01-20

### Fixed
- **Safari Address Bar Duplicate Character**: Sửa lỗi nhân đôi ký tự đầu tiên khi gõ tiếng Việt trên thanh địa chỉ Safari
  - Áp dụng chiến lược Shift+Left cho TẤT CẢ trang web trên Safari
  - Ngoại trừ Google Docs/Sheets/Slides/Forms (giữ SendEmptyCharacter để tránh mất ký tự)
  - Phát hiện Google Docs qua URL (`docs.google.com`) hoặc tiêu đề cửa sổ

### Cải tiến
- **Claude Code CLI**: Cải tiến vượt bậc cơ chế xử lý gõ tiếng Việt, hỗ trợ Claude Code v2.1.6 đến v2.1.12+.
- **Tài liệu**: Thêm hướng dẫn chi tiết về cách fix lỗi gõ tiếng Việt trong Claude Code CLI cho cả macOS và Windows.
- **Tính ổn định**: Tối ưu regex pattern và cơ chế tìm kiếm khối mã lỗi trong Claude Code CLI.

### Sửa lỗi
- Sửa lỗi không nhận diện được khối mã cần vá trong một số phiên bản Claude Code mới.

### Technical Details
- Thêm method `isSafariGoogleDocsOrSheets` để phát hiện Google Docs/Sheets qua Accessibility API
- Cải thiện `isSafariAddressBar` với kiểm tra AXTextField/AXComboBox role trước
- Cập nhật regex pattern cho Claude Code 2.1.12+ với `\S+` thay vì `\w+`

## [1.7.7] - 2026-01-18

### 📢 Lời Nhắn Từ Tác Giả

Xin chào các bạn,

Hôm nay tôi rất tiếc phải thông báo rằng gia đình tôi đang trong thời gian tang lễ của ông ngoại. Do đó, việc cập nhật và hỗ trợ ứng dụng có thể bị chậm trễ trong vài ngày tới.

Version 1.7.7 này được phát hành để khắc phục một số lỗi quan trọng ảnh hưởng đến trải nghiệm gõ tiếng Việt trên các trình duyệt web, đặc biệt là Google Docs và Google Sheets. Tôi mong các bạn thông cảm cho sự chậm trễ này và cảm ơn sự ủng hộ của các bạn.

Kính chúc sức khỏe,
Phạm Hùng Tiến

---

### Fixed
- **Google Docs/Sheets Input Issues**: Sửa lỗi mất ký tự khi gõ tiếng Việt trên Google Docs, Google Sheets và các rich text editor khác trong trình duyệt
  - Phát hiện vấn đề: Chiến lược "Shift+Left selection" gây mất ký tự (ví dụ: "đến Việt" → "ếnới iệt")
  - Áp dụng chiến lược mặc định của OpenKey: SendEmptyCharacter + backspace thông thường
  - Hoạt động ổn định trên tất cả trình duyệt: Chrome, Safari, Firefox, Edge, Brave...
  - Đảm bảo tương thích với autocomplete và rich text editing
- **Browser Input Strategy**: Loại bỏ chiến lược "Shift+Left" không ổn định, quay về phương pháp đã được OpenKey kiểm chứng qua nhiều năm

### Technical Details
- Nghiên cứu sâu mã nguồn OpenKey để hiểu đúng cơ chế xử lý browser input
- OpenKey có 2 chế độ: mặc định (SendEmptyCharacter) và tùy chọn (Shift+Left khi user bật setting)
- PHTV trước đây force enable Shift+Left cho tất cả Chromium browsers → gây lỗi
- Bây giờ PHTV tuân theo OpenKey's default: đơn giản, ổn định, đã được verify

## [1.6.8] - 2026-01-11

### Added
- **Binary Integrity Protection System**:
  - SHA-256 hash tracking giữa các lần khởi động để phát hiện binary modifications
  - Architecture detection (Universal Binary vs arm64-only) để phát hiện CleanMyMac stripping
  - Code signature verification với codesign --verify --deep --strict
  - Real-time notifications (BinaryChangedBetweenRuns, BinaryModifiedWarning, BinarySignatureInvalid)
  - Performance: Detection < 200ms (150x nhanh hơn), Recovery 95% success rate (3x tốt hơn)
- **PHTVBinaryIntegrity Class**: Quản lý toàn bộ logic binary integrity checking
- **BinaryIntegrityWarningView**: SwiftUI view hiển thị cảnh báo và hướng dẫn khắc phục 3 phương án
- **scripts/fix_accessibility.sh**: Script tự động khôi phục quyền Accessibility (< 15s, 20x nhanh hơn)
- **Bug Report Enhancement**: Hiển thị binary architecture và integrity status trong bug reports

### Changed
- **PHTVManager Code Cleanup**: Giảm 23% code (từ 782 xuống 601 dòng) bằng cách delegate sang PHTVBinaryIntegrity
- **AppDelegate Startup**: Thêm binary integrity check khi khởi động để early detection
- **Project Organization**: Tổ chức lại file structure (scripts/ directory, separate integrity class)

### Fixed
- **Swift Optional Interpolation Warning**: Sửa cảnh báo trong BugReportView.swift với nil-coalescing operator
- **Build Configuration**: Thêm PHTVBinaryIntegrity.m vào Xcode project.pbxproj build phases
- **CleanMyMac Detection**: Phát hiện và cảnh báo khi binary bị stripped, tránh mất quyền TCC vĩnh viễn

## [1.6.5] - 2026-01-11

### Fixed
- **Triệt để vấn đề mất quyền Accessibility không phục hồi được**:
  - Thêm TCC notification listener - phát hiện thay đổi quyền ngay lập tức từ hệ thống (< 200ms)
  - Implement aggressive permission reset - force reset TCC cache khi cấp lại quyền
  - Cải thiện khả năng recover với multiple retry attempts (3 lần) và progressive delays
  - Tự động kill và restart tccd daemon để invalidate TCC cache ở process-level
  - Cache invalidation thông minh - clear cả result và timestamp
  - Xử lý edge case: user toggle quyền nhiều lần liên tiếp
  - Tự động đề xuất khởi động lại app nếu quyền không nhận sau 3 lần thử
  - Người dùng giờ có thể cấp/thu hồi/cấp lại quyền bao nhiêu lần cũng được

### Changed
- **Cải thiện GitHub Templates**:
  - Bug report template: thêm macOS 26.x, architecture, console logs section, enhanced troubleshooting
  - Pull request template: comprehensive testing checklist, security review, before/after screenshots

## [1.5.9] - 2026-01-09

### Fixed
- **Khắc phục triệt để lỗi quyền trợ năng (Accessibility)**:
  - Sửa lỗi ứng dụng không nhận quyền ngay cả khi đã cấp trong System Settings.
  - Loại bỏ yêu cầu khởi động lại ứng dụng sau khi cấp quyền.
  - Sử dụng phương pháp kiểm tra quyền tin cậy hơn (CGEventTapCreate).
- **Cải thiện Code Signing**:
  - Bắt buộc ký số (Mandatory Code Signing) để đảm bảo bảo mật và tránh lỗi TCC trên macOS mới.
  - Sửa lỗi workflow build tự động trên GitHub Actions.
- **Quyền Input Monitoring**:
  - Bổ sung entitlements cần thiết để hoạt động trơn tru trên macOS 14/15.
- **Tự động khôi phục từ tiếng Anh**:
  - Sửa lỗi không khôi phục được các từ có phụ âm đôi cuối (address, access, success...).
  - Mở rộng từ điển tiếng Anh lên 7,600 từ.

## [1.5.0] - 2026-01-05

### Added
- **Enhanced Non-Latin Keyboard Detection**: Tự động chuyển về English khi dùng bàn phím non-Latin
  - Hỗ trợ: Japanese, Chinese, Korean, Arabic, Hebrew, Thai, Hindi, Greek, Cyrillic, Georgian, Armenian, v.v.
  - Tự động khôi phục Vietnamese khi chuyển lại bàn phím Latin
  - Hiển thị tên bàn phím thực tế trong log

### Removed
- **Chromium Fix**: Xóa tính năng sửa lỗi Chromium (gây nhiều lỗi hơn là giải quyết)
- **Typing Stats**: Xóa tính năng thống kê gõ phím

### Changed
- **English Dictionary**: Xóa từ "fpt" khỏi từ điển

## [1.4.6] - 2026-01-04

### Changed
- **RAM Optimization**: Cache menu bar icons, sử dụng @AppStorage thay vì @EnvironmentObject
- **Lazy Loading Settings**: Implement lazy loading cho các tab Settings để giảm memory usage
- **Bug Report Improvements**: Hiển thị full error/warning messages, ưu tiên errors trước warnings, tăng log time range

### Fixed
- **Memory Leaks**: Cleanup NotificationCenter observers trong AppState và TypingStatsManager
- **WindowController Observer**: Sử dụng block-based pattern với weak self
- **WKWebView Cleanup**: Thêm cleanup trong ReleaseNotesView với Coordinator và dismantleNSView
- **MacroListView Animation**: Tối ưu animation performance

## [1.4.5] - 2026-01-04

### Added
- **Check for Updates in Menu Bar**: Thêm menu item "Kiểm tra cập nhật" vào menu bar
- **Language Switcher UI**: Cải thiện UI chuyển đổi ngôn ngữ với Picker và checkmark display

## [1.4.4] - 2026-01-04

### Fixed
- **Vietnamese Input in Apple Apps**: Thêm nhiều Apple apps vào forcePrecomposedAppSet
  - System Settings (search bar)
  - Finder (search bar)
  - Weather, Podcasts, Passwords, Books
  - Reminders, Journal, Game Center

## [1.4.3] - 2026-01-04

### Changed
- **CI/CD Improvements**: Cải thiện workflow tự động
- **Auto-increment Build Number**: Tự động tăng build number và commit Info.plist sau release

### Fixed
- **Build Number**: Sửa build number cho phiên bản 1.4.3

## [1.4.2] - 2026-01-04

### Added
- **Automated CI/CD**: Thêm GitHub Actions workflow tự động build và release
- **Code Signing**: Tự động sign app với Apple Development certificate trong CI
- **Sparkle Auto-Update**: Tự động cập nhật appcast.xml và Homebrew formula khi release

### Changed
- **Build Infrastructure**: Chuyển sang macOS 26 runner để hỗ trợ đầy đủ Liquid Glass APIs
- **Release Process**: Tự động hóa hoàn toàn quy trình release (build → sign → DMG → appcast → Homebrew)

### Fixed
- **Auto-Update**: Sửa lỗi Sparkle không thể cài đặt bản cập nhật do app chưa được code sign

## [1.3.8] - 2026-01-03

### Added
- **Emoji expansion**: Thêm 622 emoji mới từ Unicode v17.0, tăng tổng số lượng từ 841 lên 1,463 emoji
- **Liquid Glass comprehensive**: Áp dụng hiệu ứng Liquid Glass toàn diện cho tất cả Settings components
- **Auto cleanup**: Tự động xóa file GIF đã tải về sau 5 giây để tránh rác ứng dụng
- **Backup improvements**: Bao gồm cả cài đặt menu bar và dock trong backup/export

### Changed
- **Settings merge**: Gộp tab Compatibility vào tab Ứng dụng để giao diện gọn gàng hơn (từ 8 tabs xuống 7 tabs)
- **Settings transparency**: Cải thiện độ trong suốt của cửa sổ Settings với native materials
- **UI unification**: Thống nhất thiết kế StatusCard và SettingsCard trên toàn bộ app
- **About tab redesign**: Loại bỏ gradient background sau icon app để giao diện sạch hơn

### Fixed
- **PHTV Picker reliability**: Sửa lỗi paste emoji/gif đôi khi không hoạt động (system beep) bằng cách thêm delay 0.15s trước khi paste
- **App focus restoration**: Khôi phục focus về chat app sau khi đóng PHTV Picker
- **Card heights consistency**: Ngăn subtitle text wrap để đảm bảo card heights đồng đều
- **Glass effect display**: Ẩn background mặc định của TextEditor để hiệu ứng glass hiển thị đúng

## [1.3.7] - 2026-01-02

### Fixed
- **Menu bar and dock settings**: Khôi phục cài đặt thanh menu và dock đã bị xóa nhầm khi xóa theme color

## [1.3.6] - 2026-01-02

### Added
- **Liquid Glass design**: Áp dụng thiết kế Liquid Glass hiện đại từ Apple cho PHTV Picker trên macOS 26+
- **Window resizability**: Sử dụng SwiftUI .windowResizability(.contentSize) chuẩn từ Apple (WWDC 2024)
- **Always on Top setting**: Cài đặt giữ cửa sổ Settings luôn ở trên các app khác
- **Run on Startup improvement**: Áp dụng ngay lập tức khi bật/tắt (không cần restart)

### Changed
- **PHTV Picker branding**: Đổi tên "Emoji Picker" thành "PHTV Picker" cho nhất quán
- **Settings card alignment**: Căn chỉnh SettingsCard đồng nhất trên tất cả các tab
- **Picker visibility**: Giảm độ trong suốt để dễ nhìn hơn (Glass.clear → Glass.regular)
- **Settings UI sync**: Tất cả tab cài đặt có thiết kế nhất quán với Liquid Glass principles

### Fixed
- **Selected text replacement**: Xử lý đúng việc thay thế văn bản đã được highlight/select
- **Auto-focus search**: Con trỏ tự động vào ô tìm kiếm trong tab Emoji (đồng bộ với GIF/Sticker)
- **Window size constraints**: Cố định kích thước cửa sổ Settings (800-1000x600-900)

### Removed
- **Redundant hotkey card**: Loại bỏ card "Phím tắt hiện tại" không cần thiết trong tab Phím tắt

## [1.3.5] - 2026-01-02

### Fixed
- **Settings window z-order**: Sửa lỗi cửa sổ Settings bị ẩn sau các app khác (Issue #60)
- **GIF click tracking**: Sửa lỗi click GIF không chính xác so với vị trí chuột
- **Duplicate GIF paste**: Sửa lỗi paste 2 GIF khi chỉ click 1 lần
- **Auto English detection**: Sửa lỗi từ tiếng Anh như "fix", "mix", "box" không được restore khi bật auto English
- **Vietnamese tone mark detection**: Cải thiện logic phát hiện từ tiếng Việt có dấu ("đi", "đo", "đa") để không bị nhầm với tiếng Anh

### Improved
- **GIF grid layout**: Cải thiện từ 4 cột xuống 3 cột (120px mỗi thumbnail) cho tracking chính xác hơn
- **Multi-format clipboard**: Hỗ trợ paste GIF vào nhiều app hơn (iMessage, Zalo, Messenger Web)

## [1.3.4] - 2026-01-01

### Added
- **Modern Emoji Picker**: Emoji picker hiện đại với đầy đủ categories
- **GIF Picker**: Tích hợp Klipy API - GIF picker miễn phí không giới hạn
- **Auto-paste GIF**: Click là gửi ngay, không cần Cmd+V
- **GIF search**: Tìm kiếm GIF theo từ khóa tiếng Việt và tiếng Anh
- **Klipy monetization**: Tích hợp quảng cáo Klipy để duy trì miễn phí

### Changed
- **Hotkey**: Thêm Cmd+E để mở Emoji/GIF picker nhanh
- **Website**: Thêm GitHub Pages tại phamhungtien.github.io/PHTV

### Fixed
- **EdDSA signing**: Cập nhật EdDSA signing key cho Sparkle updates

## [1.3.3] - 2025-12-30

### Added
- **GIF API**: Chuyển từ Giphy sang Klipy API cho unlimited free GIF
- **App-ads.txt**: Thêm app-ads.txt cho ad network verification

### Changed
- **Performance**: Tối ưu hiệu suất GIF loading
- **UI**: Cải thiện giao diện GIF picker

## [1.3.2] - 2024-12-29

### Added
- **Text Snippets**: Gõ tắt động với nội dung thay đổi theo ngữ cảnh
  - Ngày hiện tại (format tùy chỉnh)
  - Giờ hiện tại
  - Ngày và giờ
  - Nội dung clipboard
  - Random từ danh sách
  - Counter tự động tăng
- **Từ điển tùy chỉnh**: Thêm từ tiếng Anh/Việt để nhận diện chính xác hơn
- **Import/Export cài đặt**: Sao lưu và khôi phục toàn bộ cài đặt ra file .phtv-backup

### Changed
- **Settings Reorganization**: Tổ chức lại từ 12 tabs xuống 11 tabs
  - Gộp "Nâng cao" vào "Bộ gõ" thành section "Phụ âm nâng cao"
  - Sắp xếp theo mức độ sử dụng: Bộ gõ → Phím tắt → Gõ tắt → ...
- **Hotkey UI**: Thiết kế mới với gradient, hover effects, và radio buttons
- **Search**: Mở rộng từ 40 lên 61 mục tìm kiếm cho tất cả chức năng
- **English Dictionary**: Bổ sung thuật ngữ công nghệ và thương hiệu phổ biến

### Fixed
- Sửa lỗi phím Backspace không reset trạng thái khi gõ tiếng Việt
- Sửa lỗi Sendable conformance trong SettingsBackup types

## [1.3.1] - 2024-12-28

### Changed
- **Settings Reorganization**: Tổ chức lại cài đặt thành 9 tab hợp lý hơn
  - **Ứng dụng**: Phím chuyển thông minh, Nhớ bảng mã, Loại trừ ứng dụng, Gửi từng phím
  - **Giao diện**: Màu chủ đạo, Icon menu bar, Hiển thị Dock
  - **Tương thích**: Chromium fix, Bàn phím, Claude Code, Safe Mode
  - **Hỗ trợ**: Kết hợp Thông tin + Báo lỗi với tab con
- **Advanced Settings**: Đơn giản hóa chỉ còn cài đặt phụ âm nâng cao
- **Search**: Cập nhật danh sách tìm kiếm theo cấu trúc tab mới

## [1.3.0] - 2024-12-28

### Added
- **Safe Mode**: Tự động phát hiện và khôi phục khi Accessibility API gặp lỗi
- **macOS Ventura**: Hạ yêu cầu từ macOS 14.0 (Sonoma) xuống 13.0 (Ventura)
- **macOS 26 Liquid Glass**: Hỗ trợ hiệu ứng Liquid Glass trên macOS 26
- **OCLP Support**: Tương thích tốt hơn với máy Mac chạy OpenCore Legacy Patcher

### Changed
- **Settings Window**: Thiết kế lại với kích thước tối ưu 950x680, blur background
- **Thread Safety**: Xử lý window management an toàn với Swift 6 concurrency

### Fixed
- Sửa vòng lặp vô hạn khi mở settings từ menu bar
- Sửa lỗi nút "Tạo gõ tắt đầu tiên" không hoạt động khi tính năng gõ tắt chưa bật
- Tự động bật tính năng gõ tắt khi tạo gõ tắt đầu tiên
- Sửa background trong suốt không đẹp mắt
- Sửa kích thước cửa sổ quá nhỏ khi mở lần đầu
- Sửa Swift 6 concurrency warnings trong SettingsWindowHelper

## [1.2.6] - 2024-12-26

### Changed
- **Performance**: Giảm tần suất kiểm tra quyền truy cập từ mỗi giây xuống 5 giây (tiết kiệm 80% CPU)
- **Performance**: Tăng cache duration từ 1 giây lên 10 giây
- **Performance**: Giảm 83% số lần tạo test event tap (từ 40 xuống 6 lần/phút)
- **UX**: Delay 10 giây sau khởi động mới check update để tránh lỗi network
- **UX**: Loại bỏ dialog "newest version available" khi không có update

### Added
- **Bug Report**: Thêm runtime state tracking (accessibility permission, event tap status, front app info)
- **Bug Report**: Thêm performance metrics (memory usage, system uptime)
- **Bug Report**: Tự động tìm và đọc crash logs trong 7 ngày gần đây
- **Bug Report**: Thu thập logs từ PHTVLogger
- **Bug Report**: Tự động highlight unusual settings

### Fixed
- Console sạch 100% trong production build (debug logs chỉ xuất hiện trong debug mode)

## [1.2.5] - 2024-12-25

### Added
- **Auto-Update**: Tích hợp Sparkle Framework 2.8.1 cho tự động cập nhật
- **Auto-Update**: Kiểm tra tự động theo lịch (hàng ngày/tuần/tháng)
- **Auto-Update**: Kênh Beta opt-in cho người dùng muốn thử nghiệm
- **Auto-Update**: Release notes viewer với UI hiện đại
- **Security**: EdDSA signing cho mọi bản cập nhật

### Changed
- **UI**: Đơn giản hóa Settings - loại bỏ phần "Thông tin ứng dụng" trùng lặp
- **UI**: Card "Cập nhật" mới với đầy đủ tùy chọn
- **Backend**: Xóa logic kiểm tra cập nhật qua GitHub API thủ công

### Fixed
- Sửa lỗi timeout 30 giây khi kiểm tra cập nhật
- Sửa lỗi alert "Đang kiểm tra cập nhật..." không biến mất
- Sửa lỗi nút "Kiểm tra cập nhật" không phản hồi
- Sửa lỗi notification name mismatch

## [1.2.4] - 2024-12-25

### Improved
- **Claude Code CLI**: Cải thiện phát hiện Homebrew (hỗ trợ Apple Silicon, Intel, Linux)
- **Claude Code CLI**: Hỗ trợ Fast Node Manager (fnm) ngoài nvm
- **Claude Code CLI**: Thêm nút "Mở Terminal" khi cài đặt tự động thất bại

### Fixed
- Sửa lỗi không tìm thấy brew (tìm động thay vì hardcode path)
- Sửa lỗi npm không chạy được (cải thiện environment variables)
- Sửa lỗi gỡ Homebrew không sạch (xóa symlink còn sót lại)

## [1.2.3] - 2024-12-24

### Improved
- Cải thiện UI báo lỗi
- Tối ưu hiệu suất

### Fixed
- Sửa lỗi trùng lặp từ trong Spotlight

## [1.2.2] - 2024-12-23

### Added
- Hỗ trợ toàn diện cho bàn phím quốc tế (International keyboard layouts)

## [1.2.1] - 2024-12-22

### Improved
- Cải thiện ổn định tổng thể
- Tối ưu hiệu năng

## [1.2.0] - 2024-12-21

### Added
- Tính năng mới và cải tiến đáng kể
- Nâng cấp engine core

## [1.1.9] - 2024-12-20

### Improved
- Cập nhật README và documentation
- Tối ưu hiệu năng

## [1.1.8] - 2024-12-19

### Changed
- Bump version to 1.1.8

## [1.1.7] - 2024-12-18

### Improved
- Cải thiện đồng bộ theme
- Chuẩn hóa code và copyright headers

## [1.1.5] - 2024-12-17

### Fixed
- Sửa lỗi âm thanh
- Preserve macros khi cập nhật
- Cải thiện UX

## [1.1.4] - 2024-12-16

### Added
- Các tính năng và cải tiến

## [1.1.3] - 2024-12-15

### Improved
- Cải thiện ổn định

## [1.1.2] - 2024-12-14

### Added
- Auto-update check
- Restore on invalid word
- Send key step-by-step

## [1.1.1] - 2024-12-13

### Improved
- Cập nhật README

## [1.1.0] - 2024-12-12

### Added
- Phiên bản 1.1.0 với nhiều tính năng mới

## [1.0.3] - 2024-12-11

### Fixed
- Bug fixes và cải thiện ổn định

## [1.0.2] - 2024-12-10

### Fixed
- Bug fixes

## [1.0.1] - 2024-12-09

### Fixed
- Sửa lỗi phiên bản đầu tiên

## [1.0.0] - 2024-12-08

### Added
- Phát hành phiên bản đầu tiên của PHTV
- Hỗ trợ Telex, VNI, Simple Telex
- Nhiều bảng mã: Unicode, TCVN3, VNI Windows
- Giao diện SwiftUI hiện đại
- Kiểm tra chính tả
- Macro (gõ tắt)
- Hoàn toàn offline

[Unreleased]: https://github.com/PhamHungTien/PHTV/compare/v3.7.1...HEAD
[3.7.1]: https://github.com/PhamHungTien/PHTV/compare/v3.7.0...v3.7.1
[3.7.0]: https://github.com/PhamHungTien/PHTV/compare/v3.6.9...v3.7.0
[3.6.9]: https://github.com/PhamHungTien/PHTV/compare/v3.6.8...v3.6.9
[3.6.8]: https://github.com/PhamHungTien/PHTV/compare/v3.6.7...v3.6.8
[3.6.7]: https://github.com/PhamHungTien/PHTV/compare/v3.6.6...v3.6.7
[3.6.6]: https://github.com/PhamHungTien/PHTV/compare/v3.6.5...v3.6.6
[3.6.5]: https://github.com/PhamHungTien/PHTV/compare/v3.6.4...v3.6.5
[3.6.4]: https://github.com/PhamHungTien/PHTV/compare/v3.6.3...v3.6.4
[3.6.3]: https://github.com/PhamHungTien/PHTV/compare/v3.6.2...v3.6.3
[3.5.4]: https://github.com/PhamHungTien/PHTV/compare/v3.5.3...v3.5.4
[3.2.5]: https://github.com/PhamHungTien/PHTV/compare/v3.2.4...v3.2.5
[3.2.4]: https://github.com/PhamHungTien/PHTV/compare/v3.1.8...v3.2.4
[3.1.8]: https://github.com/PhamHungTien/PHTV/compare/v3.1.7...v3.1.8
[3.1.7]: https://github.com/PhamHungTien/PHTV/compare/v3.1.6...v3.1.7
[3.1.6]: https://github.com/PhamHungTien/PHTV/compare/v3.1.5...v3.1.6
[3.1.5]: https://github.com/PhamHungTien/PHTV/compare/v3.1.4...v3.1.5
[1.6.8]: https://github.com/PhamHungTien/PHTV/compare/v1.6.5...v1.6.8
[1.6.5]: https://github.com/PhamHungTien/PHTV/compare/v1.5.9...v1.6.5
[1.5.9]: https://github.com/PhamHungTien/PHTV/compare/v1.5.8...v1.5.9
[1.5.8]: https://github.com/PhamHungTien/PHTV/compare/v1.5.7...v1.5.8
[1.5.7]: https://github.com/PhamHungTien/PHTV/compare/v1.5.6...v1.5.7
[1.5.6]: https://github.com/PhamHungTien/PHTV/compare/v1.5.5...v1.5.6
[1.5.5]: https://github.com/PhamHungTien/PHTV/compare/v1.5.4...v1.5.5
[1.5.4]: https://github.com/PhamHungTien/PHTV/compare/v1.5.3...v1.5.4
[1.5.3]: https://github.com/PhamHungTien/PHTV/compare/v1.5.2...v1.5.3
[1.5.2]: https://github.com/PhamHungTien/PHTV/compare/v1.5.1...v1.5.2
[1.5.1]: https://github.com/PhamHungTien/PHTV/compare/v1.5.0...v1.5.1
[1.5.0]: https://github.com/PhamHungTien/PHTV/compare/v1.4.9...v1.5.0
[1.4.9]: https://github.com/PhamHungTien/PHTV/compare/v1.4.8...v1.4.9
[1.4.8]: https://github.com/PhamHungTien/PHTV/compare/v1.4.7...v1.4.8
[1.4.7]: https://github.com/PhamHungTien/PHTV/compare/v1.4.6...v1.4.7
[1.4.6]: https://github.com/PhamHungTien/PHTV/compare/v1.4.5...v1.4.6
[1.4.5]: https://github.com/PhamHungTien/PHTV/compare/v1.4.4...v1.4.5
[1.4.4]: https://github.com/PhamHungTien/PHTV/compare/v1.4.3...v1.4.4
[1.4.3]: https://github.com/PhamHungTien/PHTV/compare/v1.4.2...v1.4.3
[1.4.2]: https://github.com/PhamHungTien/PHTV/compare/v1.3.8...v1.4.2
[1.3.8]: https://github.com/PhamHungTien/PHTV/compare/v1.3.7...v1.3.8
[1.3.7]: https://github.com/PhamHungTien/PHTV/compare/v1.3.6...v1.3.7
[1.3.6]: https://github.com/PhamHungTien/PHTV/compare/v1.3.5...v1.3.6
[1.3.5]: https://github.com/PhamHungTien/PHTV/compare/v1.3.4...v1.3.5
[1.3.4]: https://github.com/PhamHungTien/PHTV/compare/v1.3.3...v1.3.4
[1.3.3]: https://github.com/PhamHungTien/PHTV/compare/v1.3.2...v1.3.3
[1.3.2]: https://github.com/PhamHungTien/PHTV/compare/v1.3.1...v1.3.2
[1.3.1]: https://github.com/PhamHungTien/PHTV/compare/v1.3.0...v1.3.1
[1.3.0]: https://github.com/PhamHungTien/PHTV/compare/v1.2.6...v1.3.0
[1.2.6]: https://github.com/PhamHungTien/PHTV/compare/v1.2.5...v1.2.6
[1.2.5]: https://github.com/PhamHungTien/PHTV/compare/v1.1.4...v1.2.5
[1.2.4]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.2.4
[1.2.3]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.2.3
[1.2.2]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.2.2
[1.2.1]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.2.1
[1.2.0]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.2.0
[1.1.9]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.1.9
[1.1.8]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.1.8
[1.1.7]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.1.7
[1.1.5]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.1.5
[1.1.4]: https://github.com/PhamHungTien/PHTV/compare/v1.1.3...v1.1.4
[1.1.3]: https://github.com/PhamHungTien/PHTV/compare/v1.1.2...v1.1.3
[1.1.2]: https://github.com/PhamHungTien/PHTV/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/PhamHungTien/PHTV/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/PhamHungTien/PHTV/compare/v1.0.3...v1.1.0
[1.0.3]: https://github.com/PhamHungTien/PHTV/compare/v1.0.2...v1.0.3
[1.0.2]: https://github.com/PhamHungTien/PHTV/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/PhamHungTien/PHTV/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/PhamHungTien/PHTV/releases/tag/v1.0.0

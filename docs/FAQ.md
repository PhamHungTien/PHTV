# PHTV FAQ

Các câu hỏi thường gặp khi cài đặt, cấp quyền và sử dụng PHTV.

[Trang chủ](../README.md) • [Cài đặt](INSTALL.md) • [Quyền riêng tư](PRIVACY.md) • [Báo lỗi](https://github.com/PhamHungTien/PHTV/issues)

---

## Đóng Cài đặt và thoát ứng dụng

- **⌘W hoặc nút đóng:** chỉ đóng cửa sổ Cài đặt; PHTV tiếp tục gõ và giữ biểu tượng trên thanh menu.
- **Thoát hoàn toàn PHTV (⌘Q):** dừng bộ gõ và biểu tượng menubar. Mở lại PHTV để sử dụng tiếp.
- **Mở cùng hệ thống:** tự mở PHTV khi đăng nhập macOS; không tự mở lại ngay sau khi bạn chủ động thoát.
- **Tự cập nhật:** PHTV cài bản mới rồi chạy tiếp trên thanh menu, không hiện cửa sổ nào.

## Cài Đặt & Quyền macOS

### 1. Vì sao PHTV cần quyền nhập liệu?

PHTV là bộ gõ chạy ở tầng hệ thống. PHTV cần đúng một quyền: **Trợ năng** trên macOS 26 trở xuống, **Device Control and Data Access** trên macOS 27.0–27.2 hoặc **System & App Protection Override** trên macOS 27.3 trở lên.

Quyền này cho phép PHTV dùng active event tap để nhận, xử lý và gửi lại phím. Engine xử lý dữ liệu gõ offline trên máy và không gửi nội dung bạn gõ trong ứng dụng khác ra máy chủ. Khu GIF/Sticker và cập nhật Sparkle có kết nối mạng riêng, được mô tả tại [Quyền riêng tư](PRIVACY.md).

### 2. Tôi đã cấp quyền nhưng PHTV vẫn không gõ được?

Trên macOS 27.3 trở lên, hay gặp nhất là bấm nhầm nút **Chọn ứng dụng**: PHTV có tên trong danh sách nhưng macOS chỉ cho nó vài ứng dụng, nên gõ không ra dấu. Bấm **ⓘ** cạnh PHTV, bật **Điều khiển toàn bộ máy Mac và tất cả các ứng dụng của bạn** rồi bấm **OK** ở từng mục. PHTV cũng tự nhận ra và nhắc bạn đúng việc này.

Trường hợp khác: mở menu của PHTV. Thấy dòng **Cấp quyền để gõ tiếng Việt…** thì bấm vào đó và làm theo bảng hướng dẫn cạnh Cài đặt hệ thống. Xem [hình từng bước](INSTALL.md#cấp-quyền-macos).

### 3. PHTV báo mất quyền sau khi cập nhật, phải làm gì?

macOS có thể còn giữ quyền của bản PHTV cũ. Mở màn hình cấp quyền trong PHTV, bấm **Mở Cài đặt hệ thống** và kiểm tra PHTV đã được bật. Nếu đã bật mà vẫn báo thiếu, bấm **Đã bật mà PHTV vẫn báo thiếu quyền?** để xoá quyền cũ rồi cấp lại từ đầu.

Không cần tự chạy lệnh Terminal.

### 4. PHTV có theo dõi nội dung tôi gõ không?

PHTV cần nhận phím gõ để chuyển đổi tiếng Việt, nhưng engine xử lý local trên máy và không upload nội dung bạn gõ trong ứng dụng khác. Macro và Clipboard History lưu cục bộ. Khi tìm GIF/Sticker, từ khóa được gửi tới Klipy; khi gửi bug report, bạn luôn có thể kiểm tra nội dung trước khi gửi.

---

## Lỗi Khi Gõ Tiếng Việt

### 5. Vì sao chữ bị lặp, bị sửa sai hoặc xuất hiện ký tự lạ?

Nguyên nhân phổ biến là macOS hoặc ứng dụng đích tự sửa chữ cùng lúc với PHTV.

Hãy tắt trong **System Settings > Keyboard > Edit Input Sources...**:

- **Correct spelling automatically**
- **Capitalize words automatically**
- **Show inline predictive text**
- **Add period with double-space**
- **Use smart quotes and dashes**

Xem thêm trong [Hướng dẫn cài đặt](INSTALL.md#chuẩn-bị-trước-khi-cài-đặt).

Nếu chữ chỉ sai trong trang web trên Safari ("báo tiền" ra "bao tiin"), hãy xem
biểu tượng bàn phím trên thanh menu: có thể **bộ gõ tiếng Việt của macOS**
(Telex, Simple Telex, VNI, VIQR) đang được chọn cùng lúc với PHTV. Hai bộ gõ
không gõ chung được, nên từ bản 3.7.24, bạn chọn bộ gõ nào sau cùng thì bộ gõ đó
gõ. Chọn bộ gõ của macOS thì PHTV nhường. Muốn dùng lại PHTV, chọn bàn phím
**ABC** hoặc bấm **Gõ lại bằng PHTV** trong menu PHTV. Ở bản cũ hơn, hãy tự chọn
**ABC** hoặc **U.S.**

### 6. Lâu lâu tự nhiên không gõ được dấu ở ứng dụng nào cả, vì sao?

Khi bạn nhập mật khẩu, macOS không cho ứng dụng nào khác đọc phím (tính năng
**Secure Input** của macOS). Có lúc một ứng dụng quên tắt nó, thường là trình
duyệt sau khi đăng nhập. Từ đó PHTV không nhận được phím nào, dù bạn đang gõ ở
ứng dụng khác. PHTV không tắt được Secure Input, chỉ ứng dụng đã bật mới tắt được.

Từ bản 3.7.24, gặp trường hợp này PHTV nhờ bộ gõ có sẵn của macOS gõ tiếp, cùng
kiểu gõ Telex hoặc VNI bạn đang dùng, rồi tự trở lại khi có phím. Vài chữ đầu có
thể chưa có dấu. PHTV không làm vậy trong ô mật khẩu, Terminal và trình quản lý
mật khẩu. Ở ứng dụng mà PHTV không biết chắc bạn đang gõ vào ô nào, hãy bấm **Gõ
tạm bằng bộ gõ của macOS** trong menu PHTV.

### 7. PHTV có hỗ trợ Terminal, IDE và Claude Code không?

Có. PHTV tự nhận ra Terminal, iTerm2, VS Code cùng các trình soạn mã làm từ nó (Cursor, Windsurf…) và phân biệt ô viết mã với terminal bên trong. Với Claude Code, PHTV tự nhận diện phiên và gõ theo nhịp ổn định hơn. Nếu app đích vẫn xử lý text khác thường, bạn có thể bật **Send Key Step-by-Step** trong **Settings > Ứng dụng**.

### 8. Làm sao tạm tắt tiếng Việt khi gõ code?

Bạn có thể:

- Nhấn phím chuyển Việt/Anh, mặc định **Control + Shift**.
- Giữ phím tạm tắt, mặc định **Option** nếu đã bật trong Settings. Trong lúc giữ, chữ
  và dấu câu ra như bàn phím tiếng Anh; phím mũi tên và phím tắt có Command vẫn giữ
  nguyên tác dụng.
- Nhấn **ESC** để khôi phục ký tự gốc sau khi vừa gõ dấu.
- Thêm IDE/Terminal vào **Luôn dùng tiếng Anh** nếu muốn PHTV cố định chế độ gõ tiếng Anh trong ứng dụng đó.

---

## Tính Năng

### 9. PHTV Picker là gì?

PHTV Picker là bảng chọn nhanh Emoji, GIF và Sticker theo giao diện native. Emoji hoạt động offline; GIF/Sticker dùng Klipy và chỉ kết nối mạng khi mở hoặc tìm khu tương ứng. Bạn có thể mở Picker bằng hotkey trong Settings hoặc từ menu bar rồi click để dán vào ứng dụng hiện tại.

### 10. Clipboard History hoạt động thế nào?

Clipboard History lưu nội dung bạn sao chép trên máy để dán lại nhanh:

- Mặc định tắt, bật trong **Settings > Clipboard**.
- Hỗ trợ văn bản, ảnh và đường dẫn file.
- Có giới hạn số mục lưu và tìm kiếm nhanh.
- Dữ liệu nằm local trên máy.

### 11. Macro/Gõ tắt có gì đặc biệt?

PHTV hỗ trợ macro văn bản và snippet động:

- `{date}`, `{time}`, clipboard, counter và random.
- Tự viết hoa macro theo ngữ cảnh.
- Có thể bật macro cả khi đang ở chế độ tiếng Anh.
- Cả Xuất cấu hình và xuất riêng Gõ tắt đều giữ loại snippet, ID và metadata từ 3.6.2. Xem [phạm vi nhập/xuất](BACKUP.md).

### 12. Safe Mode là gì?

Safe Mode giúp PHTV giảm phụ thuộc vào một số luồng Accessibility API khi phát hiện môi trường không ổn định. Tính năng này hữu ích trên máy cũ, máy chạy OCLP hoặc các app có hành vi text field không chuẩn.

---

## Cập Nhật & Gỡ Cài Đặt

### 13. Làm sao cập nhật PHTV?

PHTV dùng Sparkle để tự kiểm tra và thông báo khi có bản mới. Nếu cài bằng Homebrew, bạn cũng có thể chạy:

```bash
brew upgrade --cask --greedy phtv
```

### 14. Gỡ sạch PHTV như thế nào?

Nếu cài bằng Homebrew:

```bash
brew uninstall --zap --cask phtv
```

Nếu cài thủ công:

1. [Sao lưu dữ liệu cần giữ](BACKUP.md), chuyển riêng file gốc ngoài PHTV nếu bản sao lưu cảnh báo.
2. Bấm **Gỡ cài đặt…** ở cuối trang **Cài đặt > Cài đặt chung**.
3. Nếu chỉ xóa `/Applications/PHTV.app`, dữ liệu trong Preferences/Application Support có thể vẫn còn.

### 15. Xuất cấu hình có sao lưu mọi dữ liệu không?

Từ 3.6.2, file gồm cài đặt di động, macro/danh mục, quy tắc ứng dụng, Smart
Switch và Clipboard (lịch sử, ghim, nhóm/mục đã lưu, hotkey, ảnh/file đã cache).
Không sao chép quyền macOS, dữ liệu hệ thống hoặc file ngoài PHTV chưa cache;
ứng dụng cảnh báo các tham chiếu cần chuyển riêng. Nhập chỉ thay thế phần có
mặt trong file. Xem [Nhập/xuất và sao lưu](BACKUP.md).

### 16. Chọn chế độ tự động khôi phục từ thế nào?

Trong **Cài đặt > Bộ gõ**, bật **Tự khôi phục từ tiếng Anh** rồi chọn ở mục **Từ được khôi phục** bên dưới.

- **Chỉ từ tiếng Anh** là mặc định. Từ tiếng Anh hiện đúng như bạn gõ ngay khi các
  chữ không còn ghép được thành tiếng Việt: `yesterday` là "yesterday" từ đầu
  đến cuối, `window` là "win…" từ chữ thứ ba. Từ nào vẫn ghép được ("cars" ra
  "cá") thì đợi đến dấu cách hay dấu câu mới trả lại.
- **Từ không phải tiếng Việt** hợp khi hay gõ tên riêng, thuật ngữ không có trong từ
  điển tiếng Anh: gõ xong từ nào không phải tiếng Việt thì từ đó được trả lại.

Từ trùng phím với một từ tiếng Việt ("there" và "thể") vẫn ra tiếng Việt; nhấn
**ESC** trước khi gõ dấu cách để lấy lại chữ đã gõ. Lỡ tay một phím thì bấm
**Backspace**, từ trở lại như trước phím đó: "card" bớt "d" lại là "cả".

Từ Việt hiếm chưa được nhận diện vẫn có thể bị khôi phục: chuyển về chế độ mặc
định hoặc tắt tính năng nếu không phù hợp với nội dung đang viết.

### 17. Bộ gõ của PHTV được làm từ đâu?

Engine của PHTV được làm từ engine của [OpenKey](https://github.com/tuyenvm/OpenKey)
(Mai Vũ Tuyên), viết lại bằng Swift rồi phát triển tiếp: nhận ra từ nước ngoài ngay
lúc gõ, quy tắc âm tiết, từ điển, phụ âm tuỳ chỉnh, cách gửi chữ cho từng ứng dụng.
Cách gõ thì theo thói quen mà [UniKey](https://unikey.org/) (Phạm Kim Long) đã làm cho
quen thuộc. PHTV là mã nguồn mở theo GNU AGPL v3; xem [ENGINE.md](ENGINE.md) và
[THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md).

---

## Hỗ Trợ

Nếu câu hỏi của bạn chưa có ở đây:

- [Tạo issue trên GitHub](https://github.com/PhamHungTien/PHTV/issues)
- Email: contact@phamhungtien.com
- Facebook: [PHTVInput](https://www.facebook.com/PHTVInput)

---

[Trang chủ](../README.md) • [Cài đặt](INSTALL.md)

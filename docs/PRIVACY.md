# Quyền riêng tư trong PHTV

Cập nhật lần cuối: 27/12/2026

PHTV xử lý phím gõ và chuyển đổi tiếng Việt trực tiếp trên máy. Nội dung bạn gõ
trong các ứng dụng khác không được gửi tới máy chủ của PHTV. Một số tính năng
tùy chọn cần mạng và được mô tả rõ bên dưới.

## Dữ liệu đi qua mạng

| Tính năng | Khi nào kết nối | Dữ liệu được gửi | Bên nhận |
| --- | --- | --- | --- |
| Cập nhật ứng dụng | Khi Sparkle kiểm tra hoặc tải bản mới | Metadata HTTP cần thiết để lấy appcast và DMG | GitHub Pages, GitHub Releases |
| GIF/Sticker thịnh hành | Khi mở khu GIF hoặc Sticker | Mã cài đặt ngẫu nhiên, domain tích hợp và metadata mạng như địa chỉ IP | Klipy |
| Tìm GIF/Sticker | Khi nhập tìm kiếm trong khu GIF hoặc Sticker | Từ khóa tìm kiếm, mã cài đặt ngẫu nhiên và metadata mạng | Klipy |
| Quảng cáo trong kết quả Klipy | Khi quảng cáo được hiển thị hoặc bấm | ID nội dung/quảng cáo và sự kiện hiển thị hoặc bấm | Klipy hoặc URL đo lường do Klipy trả về |
| Báo lỗi | Chỉ khi người dùng chủ động mở GitHub hoặc email | Nội dung báo cáo mà người dùng xem lại và quyết định gửi | GitHub hoặc nhà cung cấp email |

PHTV không dùng từ khóa tìm GIF/Sticker để cải thiện engine và không ghi từ khóa
đó vào file log chẩn đoán. Klipy có thể xử lý IP, dữ liệu sử dụng và quảng cáo
theo [chính sách riêng tư của Klipy](https://klipy.com/support/privacy-policy).

Mã cài đặt Klipy là UUID ngẫu nhiên được lưu trong `UserDefaults`. Nó không chứa
tên, email hoặc Apple ID, nhưng có thể liên kết các yêu cầu GIF/Sticker từ cùng
một bản cài đặt. PHTV khai báo dữ liệu này cùng tìm kiếm và tương tác quảng cáo
trong `PrivacyInfo.xcprivacy`.

## Dữ liệu lưu trên máy

| Dữ liệu | Vị trí/phạm vi | Thời gian lưu |
| --- | --- | --- |
| Cài đặt, macro, quy tắc ứng dụng | `UserDefaults` của PHTV | Đến khi reset hoặc gỡ sạch ứng dụng |
| Lịch sử Clipboard | Application Support của PHTV | Theo giới hạn số lượng/thời gian người dùng chọn |
| Mục Clipboard đã ghim | Application Support của PHTV | Đến khi người dùng bỏ ghim hoặc xóa |
| Mục Clipboard đã lưu và nhóm | `clipboard_saved_items.json` trong Application Support của PHTV | Đến khi người dùng xóa |
| Bản sao file Clipboard | `ClipboardHistoryFiles` trong Application Support | Đi cùng mục lịch sử; file trên 25 MB không được sao chép vào cache |
| Bản khôi phục lịch sử Clipboard | `clipboard_history.recovery-<UUID>.json` trong Application Support | Giữ đến khi người dùng xử lý phục hồi/xóa bản sao; không áp dụng tự động thời hạn lịch sử |
| Log chẩn đoán | `PHTV/Logs/phtv_debug.log` trong Application Support | Tối đa khoảng 2 MB và được dọn theo chu kỳ 24 giờ |
| GIF/Sticker tạm dùng để dán | Thư mục tạm `PHTPMedia` | Thường xóa sau khi dán; cơ chế dự phòng dọn file cũ hơn 7 ngày và giới hạn cache |
| ID GIF/Sticker gần đây | `UserDefaults` | Tối đa 20 ID mỗi loại, đến khi reset dữ liệu |

Lịch sử Clipboard mặc định tắt. PHTV chỉ theo dõi pasteboard khi người dùng bật
tính năng này. Clipboard và macro không được tải lên máy chủ của PHTV.

Khi bật lịch sử và giữ bộ lọc mặc định, PHTV bỏ qua nội dung có marker confidential/transient/generated
và các password manager được nhận diện từ ứng dụng foreground hoặc marker nguồn.
Tùy chọn **Bỏ qua nội dung nhạy cảm** mặc định bật. Khi người dùng tắt,
nội dung nhạy cảm, tạm thời và nội dung từ trình quản lý mật khẩu cũng được lưu
nếu có định dạng được hỗ trợ; các giới hạn dung lượng vẫn áp dụng.

Generation và metadata clipboard được kiểm tra lại trước khi lưu; kết quả capture
bị hủy/quá hạn bị bỏ, cache tạm được dọn khi worker hoàn tất. Đây không phải bảo đảm
nhận diện mọi bí mật: nội dung không được ứng dụng nguồn đánh dấu vẫn có thể được
lưu, nhất là khi copy từ ứng dụng không nằm trong danh sách nhận diện.

Khi chuyển dữ liệu cũ, PHTV chỉ xóa nguồn sau khi ghi file mới thành công. Dữ liệu
cũ không đọc được vẫn được giữ; file đích cần bảo vệ được sao lưu trước khi ghi
đè. Khi có bản khôi phục hoặc nguồn cũ bị lỗi, cache ảnh/file được giữ cả qua lần
khởi động sau, kể cả khi mục đã rời lịch sử hoạt động. Xử lý các bản sao/nguồn cũ
trước khi khởi động lại để cho phép dọn cache; thao tác xóa lịch sử thông thường
không xóa các bản khôi phục này. Ảnh cũ hoặc ảnh chưa ghi được cache được giữ
inline trong JSON, không bị bỏ khỏi bản lưu.

## File xuất do người dùng tạo

Xuất cấu hình/Gõ tắt tạo JSON tại vị trí người dùng chọn, không mã hóa và không
tự tải lên máy chủ. Từ 3.6.2, bản sao lưu cấu hình còn chứa lịch sử/mục
Clipboard đã lưu, văn bản, ảnh/file cache, đường dẫn và cài đặt người dùng.
Không gửi nguyên file vào báo lỗi công khai. File xuất không được xóa tự động
khi reset hoặc gỡ ứng dụng. Journal phục hồi khi nhập lưu cục bộ với quyền 0600
và bị xóa sau khi giao dịch hoàn tất hoặc hoàn tác thành công. Xem [phạm vi sao lưu](BACKUP.md).

## Quyền macOS

- **Trợ năng / Device Control and Data Access / System & App Protection Override**: quyền Accessibility/AX duy nhất để active event tap nhận phím, tương tác với ô nhập liệu và commit chuỗi đã xử lý. Tên hiển thị thay đổi trên macOS 27 và 27.3.
  Khi một ứng dụng làm macOS giữ phím (Secure Input), PHTV chỉ biết có bao nhiêu
  phím được bấm, không biết phím gì. PHTV hỏi Accessibility xem ô đang gõ có phải
  ô mật khẩu không, để không bật bộ gõ của macOS ở đó, và không đọc nội dung ô.
  Lúc bật bộ gõ của macOS, bàn phím ở chỗ PHTV khoảng 0,35 giây. Phím bấm trong
  lúc đó được gửi ngay cho ứng dụng đang mở, không được lưu lại.
- **Automation/Apple Events**: chỉ dùng trong luồng phục hồi TCC có xác nhận của
  người dùng; PHTV không tự động điều khiển ứng dụng khác trong quá trình gõ.

PHTV không chạy trong App Sandbox vì CGEvent tap và khả năng tương thích trên
toàn hệ thống cần quyền ở cấp tiến trình. Hardened Runtime, Developer ID signing
và notarization vẫn được bật cho bản phát hành.

## Xóa dữ liệu

- Xóa lịch sử trong **Cài đặt > Clipboard**; kiểm tra riêng các mục đã lưu và bản khôi phục nếu muốn xóa hết.
- Đưa cài đặt về mặc định bằng **Khôi phục mặc định** trong **Cài đặt > Cài đặt chung**.
- Gỡ sạch bằng `brew uninstall --zap --cask phtv` hoặc công cụ gỡ trong ứng dụng.
- File log được đính kèm báo lỗi chỉ khi người dùng chủ động chọn gửi.

## Tracking

PHTV không kết hợp dữ liệu với dữ liệu của ứng dụng khác để lập hồ sơ người dùng
và khai báo `NSPrivacyTracking = false`. Klipy là dịch vụ bên thứ ba có nội dung
quảng cáo; nếu cách tích hợp hoặc chính sách của Klipy thay đổi, privacy manifest
và tài liệu này phải được rà soát trước bản phát hành tiếp theo.

Mọi câu hỏi về quyền riêng tư có thể gửi tới
[contact@phamhungtien.com](mailto:contact@phamhungtien.com).

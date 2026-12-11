<p align="center"><img src="mac/Assets/RKEY.png" width="112" height="112" alt="Logo RKEY"></p>

# RKEY

RKEY là bộ gõ tiếng Việt trên thanh menu của macOS. Ứng dụng hỗ trợ **Telex, Simple Telex và VNI**, chuyển nhanh **Việt–Anh** và xử lý dấu ngay trên máy bằng lõi Rust riêng của RKEY.

**RKEY 0.4.7 · Apple Silicon · macOS 26.0 trở lên đối với bản build hiện tại**

## Cài đặt

1. Tải gói `RKEY-0.4.7-arm64.pkg` từ trang phát hành chính thức. Mở file và làm theo trình cài đặt macOS. RKEY sẽ xuất hiện trong **Applications (Ứng dụng)**.
2. Chọn nguồn bàn phím **ABC** của macOS. Nếu đang dùng OpenKey, XKey hoặc một bộ gõ tiếng Việt khác, hãy thoát bộ gõ đó trước khi thử RKEY.
3. Mở **RKEY**. Trên thanh menu, bấm **VI! → Cấp quyền Trợ năng…**. Bật **RKEY** tại **Cài đặt hệ thống → Quyền riêng tư & Bảo mật → Trợ năng**.
4. Khi biểu tượng hiện **VI**, mở TextEdit và thử gõ `vaf` để ra **và**. Nếu đã chọn VNI, gõ `va2`.

Dùng gói phát hành có chữ ký **Developer ID** và được Apple notarize. Nếu macOS không xác minh được gói tải xuống, hãy đối chiếu SHA-256 với giá trị đăng trên trang phát hành và báo cho người phát hành nếu vẫn gặp lỗi.

## Sử dụng

Nhấn rồi thả **⌘ + ⇧** để chuyển giữa **VI** và **EN**. Bạn cũng có thể chuyển chế độ trực tiếp trong menu RKEY. **EN** chuyển phím gõ nguyên trạng đến ứng dụng đang dùng.

Mở **Bảng điều khiển…** từ menu RKEY để thay đổi thiết lập:

| Mục | Lựa chọn |
| --- | --- |
| Kiểu gõ | Telex, Simple Telex, VNI |
| Bảng mã | Unicode dựng sẵn (NFC) hoặc Unicode tổ hợp (NFD). NFC là mặc định. |
| Phím chuyển | `⌘ + ⇧`, `⌃ + ⇧`, `⌥ + ⇧`, `⌃ + ⌥`, hoặc tắt phím tắt. |
| Đặt dấu | Dùng kiểu mặc định `hòa`, hoặc bật kiểu mới `hoà`. |
| Khôi phục tiếng Anh | Khôi phục từ tiếng Anh theo danh sách cục bộ nhỏ và kiểm tra cấu trúc âm tiết trong khi gõ. Với đoạn tiếng Anh, chuyển hẳn sang **EN**. |
| Khởi động | Mở RKEY khi đăng nhập Mac và chọn Tiếng Việt mỗi khi RKEY mở. Hai tùy chọn được điều khiển riêng. |

Nút **Mặc định** khôi phục kiểu gõ, dạng Unicode, phím chuyển và hai tùy chọn xử lý từ. Để đổi cách khởi động, dùng các công tắc trong mục **Khởi động**.

## Quyền riêng tư và tương thích

RKEY dùng quyền Trợ năng để xử lý sự kiện bàn phím và thay chữ có dấu trong ô đang nhập. Bản hiện tại lưu cài đặt cục bộ và không có chức năng gửi nội dung gõ, phân tích sử dụng hoặc kiểm tra cập nhật qua mạng. RKEY dừng xử lý phím khi macOS bật Secure Input và bỏ qua trường mật khẩu mà ứng dụng đích khai báo qua Trợ năng.

Trong Terminal và iTerm, RKEY chuyển nguyên phím khi cửa sổ lệnh không cho sửa văn bản qua Trợ năng. Trong Orca, RKEY xoá chữ cũ bằng Backspace rồi gõ chữ có dấu. Các ô nhập tùy biến, ô có tự sửa hoặc một số trình soạn thảo trên web có thể xử lý khác TextEdit. Khi di chuyển con trỏ hoặc nhấn Backspace, RKEY kết thúc theo dõi từ đang gõ. Xem cách thử và báo lỗi trong [Hướng dẫn hỗ trợ](docs/SUPPORT.md).

## Build từ mã nguồn

Cần **Rust/Cargo** hỗ trợ edition 2024 và **Xcode** hoặc bộ công cụ dòng lệnh của Xcode có Swift và macOS SDK.

```sh
./test.sh
./build.sh
```

`build.sh` tạo `RKEY.app` cho kiến trúc máy build và ký cục bộ để thử. Xem [Hướng dẫn phát hành](docs/RELEASING.md) để kiểm tra phiên bản macOS đích, ký Developer ID, đóng gói .pkg và notarize.

Giao diện dùng SwiftUI. Lõi xử lý dấu viết bằng Rust trong `engine/`, không có crate phụ thuộc.

© 2026 Richard.

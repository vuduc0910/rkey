# Hỗ trợ RKEY

## VI! không đổi thành VI

**VI!** nghĩa là RKEY chưa bắt được phím. Mở **Cài đặt hệ thống → Quyền riêng tư & Bảo mật → Trợ năng** và bật quyền cho **RKEY**. Kiểm tra bạn đang mở bản trong **Applications**. Nếu mục quyền đang bật nhưng ứng dụng vừa được cập nhật, thoát RKEY, xóa mục RKEY cũ trong danh sách Trợ năng rồi thêm lại **Applications → RKEY.app**. Mở ứng dụng lại để thử.

## Phím chuyển không hoạt động

- Trong **Bảng điều khiển → Bàn phím**, kiểm tra tổ hợp hiện tại.
- Nhấn cả hai phím rồi thả hết. Dùng tổ hợp cùng phím thứ ba sẽ không đổi chế độ.
- Nếu macOS hoặc ứng dụng khác dùng cùng tổ hợp, chọn một tổ hợp khác trong RKEY. Khi Secure Input đang bật, chuyển chế độ bằng menu nếu cần.

## Không gõ được dấu hoặc bị mất chữ

1. Kiểm tra biểu tượng **VI**, nguồn bàn phím macOS **ABC** và kiểu gõ trong RKEY. Thoát các bộ gõ khác đang chạy.
2. Mở tài liệu trống trong **TextEdit**. Gõ `vaf` nếu dùng Telex hoặc `va2` nếu dùng VNI. Kết quả mong đợi là **và**.
3. Thử lại trong ứng dụng gặp lỗi. Nếu chỉ ô nhập đó cho kết quả sai, ghi tên ứng dụng và loại ô nhập. Ví dụ, ghi rõ `vaf` cho ra `v` ở ô chat nhưng cho ra `và` ở TextEdit.
4. Nếu đang dùng Unicode tổ hợp (NFD), thử lại với Unicode dựng sẵn (NFC) để xác định lỗi có liên quan đến cách ứng dụng nhận Unicode hay không.

Khi báo lỗi, hãy gửi phiên bản RKEY, phiên bản macOS, loại chip, tên và phiên bản ứng dụng đích, kiểu gõ, bảng mã, chuỗi phím, kết quả mong đợi và kết quả thực tế. Dùng câu mẫu thay cho mật khẩu hoặc nội dung riêng tư. Nếu dự án đã mở GitHub Issues, đăng báo cáo tại đó.

## Gỡ RKEY

Trong **Bảng điều khiển → Khởi động**, tắt **Mở RKEY khi đăng nhập Mac**. Chọn **Thoát RKEY**, đưa **RKEY.app** trong **Applications** vào Thùng rác và xóa mục RKEY trong danh sách Trợ năng nếu còn.

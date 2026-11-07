# RKEY 0.4.0

RKEY 0.4.0 sử dụng lõi Telex, Simple Telex và VNI viết riêng bằng Rust. Tính năng khôi phục từ tiếng Anh dùng danh sách cục bộ mới, nên kết quả có thể khác phiên bản trước.

## Tính năng

- Telex, Simple Telex và VNI.
- Unicode dựng sẵn (NFC) và Unicode tổ hợp (NFD).
- Chuyển Việt–Anh bằng `⌘ + ⇧` theo mặc định, có thể đổi trong Bảng điều khiển.
- Tùy chọn mở cùng Mac và tự chọn Tiếng Việt khi mở.
- Ô thử gõ trong Bảng điều khiển.

## Tải và cài

Bản `RKEY-0.4.0-arm64.pkg` dành cho **Mac Apple Silicon chạy macOS 26.0 trở lên**. Đối chiếu tệp `.sha256` đi kèm trước khi cài.

Mở file **.pkg** để cài RKEY vào **Applications**, sau đó mở RKEY và cấp **Trợ năng**. Chọn nguồn bàn phím **ABC**. Khi thấy **VI**, thử `vaf` ở chế độ Telex hoặc `va2` ở chế độ VNI.

Nếu RKEY gõ đúng trong TextEdit nhưng sai trong một ô nhập cụ thể, hãy gửi tên ứng dụng, kiểu gõ, chuỗi phím và kết quả thực tế để người duy trì có thể tái hiện.

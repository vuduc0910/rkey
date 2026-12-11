# RKEY 0.4.7

RKEY 0.4.7 sử dụng lõi Telex, Simple Telex và VNI viết riêng bằng Rust. Khi bật khôi phục tiếng Anh, RKEY giữ nguyên chuỗi phím ngay khi cấu trúc âm tiết không hợp lệ, ví dụ `convert`. Bộ gõ cũng ghép `ư` với `ơ` và đặt dấu đúng trong `được`, kể cả khi dấu được gõ trước nguyên âm thứ hai.

Bản này sửa cách gõ `giwof` và `giowf` để cả hai đều cho `giờ`.

Bản này giữ nguyên từng phím của các từ như `version`, `expo` và `export` khi bật khôi phục tiếng Anh, để tránh sửa rồi chèn lại các ký tự. Nếu gõ `ver` riêng rồi nhấn dấu cách, kết quả vẫn là `vẻ`.

Bản này giữ nguyên `library` và các từ liên quan. Với ô nhập cung cấp thông tin vị trí con trỏ qua Trợ năng, RKEY kiểm tra cả từ đang gõ trước khi sửa dấu để tránh sửa nhầm phần cuối của một từ.

Bản này giữ nguyên `ins`, `install`, `insert` và các lệnh tương tự khi bật khôi phục tiếng Anh. Trong Terminal và iTerm, RKEY chỉ đặt dấu khi có thể sửa văn bản qua Trợ năng. Nếu không, RKEY chuyển nguyên phím vào cửa sổ lệnh để tránh chèn ký tự lạ. Trong Orca, RKEY xoá chữ cũ bằng Backspace rồi gõ từng chữ có dấu, nên gõ được tiếng Việt cả trong cửa sổ lệnh lẫn ô chat. Ở mọi ứng dụng, RKEY gửi từng ký tự có dấu thành một lần nhấn phím riêng, để Google Docs và các trình soạn thảo web không chèn lặp chữ như `vânẫn`.

Bản này giữ nguyên `push` và các biến thể ngay từ phím đầu khi bật khôi phục tiếng Anh.

## Tính năng

- Telex, Simple Telex và VNI.
- Unicode dựng sẵn (NFC) và Unicode tổ hợp (NFD).
- Chuyển Việt–Anh bằng `⌘ + ⇧` theo mặc định, có thể đổi trong Bảng điều khiển.
- Tùy chọn mở cùng Mac và tự chọn Tiếng Việt khi mở.
- Ô thử gõ trong Bảng điều khiển.

## Tải và cài

Bản `RKEY-0.4.7-arm64.pkg` dành cho **Mac Apple Silicon chạy macOS 26.0 trở lên**. Đối chiếu tệp `.sha256` đi kèm trước khi cài.

Mở file **.pkg** để cài RKEY vào **Applications**, sau đó mở RKEY và cấp **Trợ năng**. Chọn nguồn bàn phím **ABC**. Khi thấy **VI**, thử `vaf` ở chế độ Telex hoặc `va2` ở chế độ VNI.

Nếu RKEY gõ đúng trong TextEdit nhưng sai trong một ô nhập cụ thể, hãy gửi tên ứng dụng, kiểu gõ, chuỗi phím và kết quả thực tế để người duy trì có thể tái hiện.

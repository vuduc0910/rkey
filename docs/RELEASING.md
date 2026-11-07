# Phát hành RKEY trên GitHub Releases

Hướng dẫn này dành cho bản phân phối trực tiếp ngoài Mac App Store. Quy trình giả định bạn có chứng chỉ **Developer ID Application** và **Developer ID Installer** của tài khoản phát hành và đã thiết lập một hồ sơ `notarytool` trong Keychain. [Developer ID](https://developer.apple.com/developer-id/) · [Hướng dẫn notarize của Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## 1. Chốt phạm vi và kiểm thử

- [ ] Kiểm tra `CFBundleShortVersionString` và tăng `CFBundleVersion` trong `mac/Info.plist`. Chốt bundle ID trước bản công khai đầu tiên. Dùng cùng bundle ID và cùng danh tính ký ở các bản cập nhật công khai.
- [ ] Nếu đưa repository lên công khai, chọn giấy phép cho mã nguồn RKEY và thêm `LICENSE` theo quyết định của chủ dự án.
- [ ] Chạy `./test.sh` và `./build.sh`. Kiểm tra đúng kiến trúc và macOS tối thiểu từ file chạy.

```sh
file RKEY.app/Contents/MacOS/RKEY
xcrun vtool -show-build RKEY.app/Contents/MacOS/RKEY
plutil -p RKEY.app/Contents/Info.plist
```

Bản thử **0.4.0** đang có là **arm64**, với macOS tối thiểu **26.0** trong cả file chạy và Info.plist. Nếu muốn hỗ trợ macOS cũ hơn, đặt deployment target rõ ràng cho bản build, kiểm tra lại `minos` và chạy thử trên phiên bản thấp nhất dự định hỗ trợ. Chỉ ghi hỗ trợ Intel hoặc Universal sau khi có bản build và thử nghiệm tương ứng.

- [ ] Trên tài khoản thử mới, kiểm tra cài vào Applications, cấp quyền Trợ năng, mở/thoát ứng dụng và cập nhật đè từ bản ký trước đó.
- [ ] Gõ Telex, Simple Telex và VNI trong TextEdit, trình duyệt và một ô chat thực tế. Kiểm tra `vaf → và`, `va2 → và`, dấu câu, Backspace, NFC/NFD và trường mật khẩu dùng Secure Input.
- [ ] Kiểm tra các phím chuyển và tổ hợp ba phím như `⌘ + ⇧ + S`. Thử đăng xuất rồi đăng nhập lại với cả hai tùy chọn khởi động đã bật.

## 2. Ký, notarize và đóng gói

Tạo bản build mới trước khi ký. Thay tên hai chứng chỉ trong ví dụ bằng danh tính ký của bạn. Tạo hồ sơ `RKEY-notary` theo hướng dẫn Apple nếu chưa có. [Quy trình notarytool và Keychain](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

```sh
set -eu

app_identity='Developer ID Application: TÊN CỦA BẠN (TEAM_ID)'
pkg_identity='Developer ID Installer: TÊN CỦA BẠN (TEAM_ID)'
notary_profile='RKEY-notary'
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' RKEY.app/Contents/Info.plist)
package="RKEY-${version}-arm64.pkg"
release_dir=$(mktemp -d "${TMPDIR:-/tmp}/rkey-release.XXXXXXXX")
payload="$release_dir/payload"
app="$payload/RKEY.app"
mkdir -p "$payload" "$release_dir/components"

ditto RKEY.app "$app"
/usr/libexec/PlistBuddy -c 'Set LSMinimumSystemVersion 26.0' "$app/Contents/Info.plist"
codesign --force --options runtime --timestamp --sign "$app_identity" "$app"
codesign --verify --deep --strict --verbose=2 "$app"

pkgbuild --analyze --root "$payload" "$release_dir/components.plist"
plutil -replace 0.BundleIsRelocatable -bool false "$release_dir/components.plist"
pkgbuild --root "$payload" --component-plist "$release_dir/components.plist" \
  --install-location /Applications --identifier local.rusttelex.input.pkg \
  --version "$version" "$release_dir/components/RKEY-component.pkg"

plutil -create xml1 "$release_dir/requirements.plist"
plutil -insert os -json '["26.0"]' "$release_dir/requirements.plist"
plutil -insert arch -json '["arm64"]' "$release_dir/requirements.plist"
productbuild --synthesize --product "$release_dir/requirements.plist" \
  --package "$release_dir/components/RKEY-component.pkg" "$release_dir/Distribution.xml"
productbuild --distribution "$release_dir/Distribution.xml" \
  --package-path "$release_dir/components" --sign "$pkg_identity" "$release_dir/$package"
pkgutil --check-signature "$release_dir/$package"

xcrun notarytool submit "$release_dir/$package" --keychain-profile "$notary_profile" --wait
```

Các giá trị `arm64` và `26.0` ở trên dành cho bản build hiện tại. Cập nhật chúng theo kết quả kiểm tra file chạy nếu đổi kiến trúc hoặc phiên bản macOS tối thiểu. Giữ mã định danh gói cài ổn định giữa các lần phát hành.

Chỉ tiếp tục nếu kết quả của Apple là **Accepted**. Nếu Apple trả về **Invalid**, lấy log bằng `xcrun notarytool log ID --keychain-profile "$notary_profile"` với ID từ lần gửi. Dùng cùng phiên shell để giữ các biến đã đặt.

```sh
xcrun stapler staple "$release_dir/$package"
xcrun stapler validate "$release_dir/$package"
spctl --assess --type install --verbose=4 "$release_dir/$package"

(
  cd "$release_dir"
  shasum -a 256 "$package" > "$package.sha256"
  shasum -a 256 -c "$package.sha256"
)
printf 'Gói phát hành: %s\n' "$release_dir/$package"
```

Tải thử chính file **.pkg** cuối cùng và mở bằng Finder trên một máy hoặc tài khoản thử. Kiểm tra trình cài đặt đưa RKEY vào Applications, sau đó mở app và cấp quyền Trợ năng. [Đóng gói và thử bản phân phối theo Apple](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)

## 3. Tạo bản phát hành

1. Tạo tag tương ứng với commit đã build và mở GitHub Release dạng bản nháp. Ví dụ tag `v0.4.0` cho phiên bản 0.4.0.
2. Đính kèm gói .pkg và tệp `.sha256`. Dùng [mẫu ghi chú phát hành](RELEASE-NOTES.md), đối chiếu lại phiên bản, kiến trúc và macOS tối thiểu rồi bổ sung thay đổi thực tế của bản đó.
3. Thêm URL của Releases và nơi nhận lỗi vào README khi đã có địa chỉ thật. Kiểm tra liên kết, tải lại gói .pkg và xác minh checksum trước khi công bố.

Bản `RKEY-0.4.0-arm64-test.pkg` trong thư mục dự án là gói thử chưa ký. Dùng gói .pkg đã ký và notarize ở bước 2 cho bản tải công khai.

## Tài liệu tham khảo

Cách tổ chức mục tải, xác minh gói và báo lỗi tham khảo [UniKey Download](https://www.unikey.org/download.html) và [UniKey Trợ giúp](https://www.unikey.org/support.html). Cách trình bày cài đặt macOS, cấp quyền Trợ năng và ghi chú từng bản tham khảo [XKey README](https://github.com/xmannv/xkey/blob/main/README.md) và [XKey Releases](https://github.com/xmannv/xkey/releases).

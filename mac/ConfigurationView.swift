import SwiftUI

struct ConfigurationView: View {
    @ObservedObject var keyboard: Keyboard
    var close: () -> Void
    @State private var sample = ""

    private var versionLabel: String? {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            return nil
        }
        if let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
            return "Phiên bản \(version) (build \(build))"
        }
        return "Phiên bản \(version)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            header
            GroupBox("Bàn phím") {
                VStack(spacing: 9) {
                    LabeledContent("Chế độ") {
                        Picker("Chế độ", selection: Binding(
                            get: { keyboard.vietnamese },
                            set: { if $0 != keyboard.vietnamese { keyboard.toggle() } }
                        )) {
                            Text("Tiếng Việt").tag(true)
                            Text("Tiếng Anh").tag(false)
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: 200)
                    }
                    Divider()
                    LabeledContent("Kiểu gõ") {
                        Picker("Kiểu gõ", selection: $keyboard.typingMethod) {
                            ForEach(TypingMethod.allCases) { Text($0.label).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 200)
                    }
                    LabeledContent("Bảng mã") {
                        Picker("Bảng mã", selection: $keyboard.encoding) {
                            ForEach(UnicodeEncoding.allCases) { Text($0.label).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 200)
                    }
                    LabeledContent("Phím chuyển") {
                        Picker("Phím chuyển", selection: $keyboard.switchShortcut) {
                            ForEach(SwitchShortcut.allCases) { Text($0.label).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 200)
                    }
                    if keyboard.switchShortcut != .disabled {
                        Text("Nhấn rồi thả riêng hai phím để chuyển Việt–Anh.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .padding(5)
            }

            GroupBox("Tùy chọn") {
                VStack(alignment: .leading, spacing: 9) {
                    Toggle("Đặt dấu kiểu mới (hoà, thuý)", isOn: $keyboard.modernOrthography)
                    Toggle("Khôi phục một số từ tiếng Anh", isOn: $keyboard.restoreEnglish)
                }
                .toggleStyle(.checkbox)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(5)
            }

            GroupBox("Khởi động") {
                VStack(alignment: .leading, spacing: 9) {
                    Toggle("Mở RKEY khi đăng nhập Mac", isOn: Binding(
                        get: { keyboard.loginStatus == .enabled || keyboard.loginStatus == .requiresApproval },
                        set: { keyboard.setLaunchAtLogin($0) }
                    ))
                    Toggle("Tự bật Tiếng Việt khi mở RKEY", isOn: $keyboard.vietnameseOnLaunch)
                    if keyboard.loginStatus == .requiresApproval {
                        Button("Mở mục Đăng nhập để cho phép RKEY…") { keyboard.openLoginItems() }
                    }
                    if let error = keyboard.loginError {
                        Text(error).font(.caption).foregroundStyle(.red)
                    }
                }
                .toggleStyle(.checkbox)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(5)
            }

            GroupBox("Thử gõ") {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Ví dụ: \(keyboard.typingMethod.example)", text: $sample)
                        .textFieldStyle(.roundedBorder)
                        .disabled(!keyboard.listening)
                    Text(keyboard.listening
                         ? "Chọn ABC trong menu bàn phím macOS để dùng RKEY."
                         : "Bật quyền Trợ năng để dùng ô thử và gõ trong các ứng dụng.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(5)
            }

            HStack {
                Button("Mặc định") { keyboard.restoreDefaults() }
                Spacer()
                Button("Đóng", action: close).keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 470)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("RKEY").font(.title2.weight(.semibold))
                Text("Bộ gõ tiếng Việt cho macOS").font(.subheadline).foregroundStyle(.secondary)
                if let versionLabel {
                    Text(versionLabel).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if keyboard.listening {
                Label("Đang chạy", systemImage: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.green)
            } else {
                Button("Cấp quyền…") { keyboard.requestAccess() }
            }
        }
    }
}

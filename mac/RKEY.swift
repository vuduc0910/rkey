import AppKit
import ApplicationServices
import Carbon
import ServiceManagement
import SwiftUI

final class Keyboard: ObservableObject {
    @Published private(set) var vietnamese = UserDefaults.standard.object(forKey: "Vietnamese") as? Bool ?? true
    @Published private(set) var listening = false
    @Published private(set) var loginStatus: SMAppService.Status = .notRegistered
    @Published private(set) var loginError: String?
    @Published var vietnameseOnLaunch = UserDefaults.standard.object(forKey: "VietnameseOnLaunch") as? Bool ?? true {
        didSet { UserDefaults.standard.set(vietnameseOnLaunch, forKey: "VietnameseOnLaunch") }
    }
    @Published var typingMethod = TypingMethod(rawValue: UInt8(clamping: UserDefaults.standard.integer(forKey: "TypingMethod"))) ?? .telex {
        didSet { saveOptions() }
    }
    @Published var encoding = UnicodeEncoding(rawValue: UserDefaults.standard.string(forKey: "UnicodeEncoding") ?? "") ?? .composed {
        didSet {
            UserDefaults.standard.set(encoding.rawValue, forKey: "UnicodeEncoding")
            resetComposition()
        }
    }
    @Published var switchShortcut = SwitchShortcut(rawValue: UserDefaults.standard.string(forKey: "SwitchShortcut") ?? "") ?? .commandShift {
        didSet {
            UserDefaults.standard.set(switchShortcut.rawValue, forKey: "SwitchShortcut")
            shortcut = LanguageShortcut()
            resetComposition()
        }
    }
    @Published var modernOrthography = UserDefaults.standard.bool(forKey: "ModernOrthography") {
        didSet { saveOptions() }
    }
    @Published var restoreEnglish = UserDefaults.standard.object(forKey: "RestoreEnglish") as? Bool ?? true {
        didSet { saveOptions() }
    }

    private let engine = telex_new()!
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var shortcut = LanguageShortcut()
    private var currentPID: pid_t?
    private var currentField: AXUIElement?
    private var rendered = ""
    private let generatedTag: Int64 = 0x5254454C4558
    private var retry: Timer?
    private var configurationWindow: NSWindow?

    init() {
        if vietnameseOnLaunch { vietnamese = true }
        refreshLoginStatus()
        telex_configure(engine, typingMethod.rawValue, modernOrthography, restoreEnglish)
    }

    private func saveOptions() {
        UserDefaults.standard.set(Int(typingMethod.rawValue), forKey: "TypingMethod")
        UserDefaults.standard.set(modernOrthography, forKey: "ModernOrthography")
        UserDefaults.standard.set(restoreEnglish, forKey: "RestoreEnglish")
        telex_configure(engine, typingMethod.rawValue, modernOrthography, restoreEnglish)
        rendered = ""
    }

    func restoreDefaults() {
        typingMethod = .telex
        encoding = .composed
        switchShortcut = .commandShift
        modernOrthography = false
        restoreEnglish = true
    }

    func refreshLoginStatus() {
        loginStatus = SMAppService.mainApp.status
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        loginError = nil
        do {
            let service = SMAppService.mainApp
            if enabled {
                if service.status != .enabled && service.status != .requiresApproval { try service.register() }
            } else if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            loginError = error.localizedDescription
        }
        refreshLoginStatus()
    }

    func openLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func showConfiguration() {
        refreshLoginStatus()
        if configurationWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 470, height: 420),
                styleMask: [.titled, .closable],
                backing: .buffered, defer: false
            )
            window.title = "RKEY"
            window.isReleasedWhenClosed = false
            let panel = NSHostingView(rootView: ConfigurationView(keyboard: self) { [weak window] in
                window?.close()
            })
            window.contentView = panel
            window.setContentSize(panel.fittingSize)
            window.center()
            configurationWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        configurationWindow?.makeKeyAndOrderFront(nil)
    }

    deinit {
        retry?.invalidate()
        if let tap { CFMachPortInvalidate(tap) }
        telex_free(engine)
    }

    private func resetComposition() {
        telex_reset(engine)
        rendered = ""
    }

    func toggle() {
        resetComposition()
        vietnamese.toggle()
        UserDefaults.standard.set(vietnamese, forKey: "Vietnamese")
    }

    func begin() {
        guard retry == nil else { return }
        start()
        retry = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.start()
        }
    }

    func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        if AXIsProcessTrustedWithOptions(options) { start() }
    }

    private func start() {
        guard tap == nil, AXIsProcessTrusted() else { return }
        let eventTypes: [CGEventType] = [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        let mask = eventTypes.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask,
            callback: { proxy, type, event, info in
                let keyboard = Unmanaged<Keyboard>.fromOpaque(info!).takeUnretainedValue()
                return keyboard.handle(proxy, type, event) ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }
        tap = port
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        source = runLoopSource
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        listening = true
    }

    private func handle(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            resetComposition()
            shortcut = LanguageShortcut()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return true
        }
        if event.getIntegerValueField(.eventSourceUserData) == generatedTag { return true }
        if IsSecureEventInputEnabled() {
            resetComposition()
            shortcut = LanguageShortcut()
            return true
        }
        if type == .flagsChanged {
            if shortcut.update(event.flags, modifierChanged: true, preset: switchShortcut) { toggle() }
            if !event.flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty {
                resetComposition()
            }
            return true
        }
        _ = shortcut.update(event.flags, modifierChanged: false, preset: switchShortcut)

        // The menu-bar app's settings window can receive keys before
        // NSWorkspace reports RKEY as the frontmost application.
        let frontmostApplication = NSApp.isActive && configurationWindow?.isKeyWindow == true
            ? NSRunningApplication.current
            : NSWorkspace.shared.frontmostApplication
        let pid = frontmostApplication?.processIdentifier
        if pid != currentPID {
            resetComposition()
            currentPID = pid
            currentField = nil
        }

        guard type == .keyDown, vietnamese,
              event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskSecondaryFn]).isEmpty,
              let pid, acceptsPlainInput(pid: pid) else {
            resetComposition()
            return true
        }

        var units = [UniChar](repeating: 0, count: 4)
        var length = 0
        event.keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &length, unicodeString: &units)
        guard length == 1, let key = UInt8(exactly: units[0]), (32...126).contains(key) else {
            // Navigation, selection changes and deletion end the tracked word.
            resetComposition()
            return true
        }

        let trackedWord = String(rendered.suffix(telex_word_length(engine)))
        var deleted = 0
        var byteCount = 0
        guard let bytes = telex_feed(engine, key, &deleted, &byteCount) else {
            resetComposition()
            return true
        }
        let suffix = encoding.encode(String(decoding: UnsafeBufferPointer(start: bytes, count: byteCount), as: UTF8.self))
        guard deleted <= rendered.count else {
            resetComposition()
            return true
        }
        let oldSuffix = String(rendered.suffix(deleted))
        rendered = String((rendered.dropLast(deleted) + suffix).suffix(128))
        if deleted == 0 && suffix.utf8.elementsEqual([key]) { return true }

        if deleted > 0, let field = currentField {
            switch replaceAutocompletion(in: field, trackedWord: trackedWord, oldSuffix: oldSuffix, with: suffix) {
            case .replaced: return false
            case .stale:
                resetComposition()
                return true
            case .unsupported: break
            }
        }

        // Terminal emulators may interpret Shift–Left as a shell escape
        // sequence. Keep their guarded AX route and pass through otherwise.
        let bundleIdentifier = frontmostApplication?.bundleIdentifier
        let backspace = bundleIdentifier == "com.stablyai.orca"
        if bundleIdentifier == "com.apple.Terminal" || bundleIdentifier == "com.googlecode.iterm2" {
            if deleted > 0, let field = currentField,
               replaceSelection(in: field, trackedWord: trackedWord, oldSuffix: oldSuffix, with: suffix) == .replaced {
                return false
            }
            resetComposition()
            return true
        }

        // Keep selection and insertion in the keyboard event stream. AX text
        // writes can report success without changing a web editor, and AX
        // reads can lag behind already queued physical keys even in AppKit.
        guard let events = ReplacementEvents.make(deleted: deleted, suffix: suffix, original: event,
                                                  tag: generatedTag, backspace: backspace) else {
            resetComposition()
            return true
        }
        for replacement in events {
            replacement.tapPostEvent(proxy)
        }
        return false
    }

    private func acceptsPlainInput(pid: pid_t) -> Bool {
        let input = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        guard let value = TISGetInputSourceProperty(input, kTISPropertyInputSourceCategory) else { return false }
        let category = Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue()
        guard CFEqual(category, kTISCategoryKeyboardInputSource),
              let typeValue = TISGetInputSourceProperty(input, kTISPropertyInputSourceType),
              CFEqual(Unmanaged<CFString>.fromOpaque(typeValue).takeUnretainedValue(), kTISTypeKeyboardLayout)
        else { return false }

        if pid == ProcessInfo.processInfo.processIdentifier { return true }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.03)
        var focused: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused)
        if status == .cannotComplete { return false }
        if status == .success,
           let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() {
            let element = unsafeBitCast(focused, to: AXUIElement.self)
            if let currentField, !CFEqual(currentField, element) { resetComposition() }
            currentField = element
            var subrole: CFTypeRef?
            AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole)
            if (subrole as? String) == (kAXSecureTextFieldSubrole as String) { return false }
        } else {
            if currentField != nil { resetComposition() }
            currentField = nil
        }
        return true
    }

    private func replaceAutocompletion(in field: AXUIElement, trackedWord: String,
                                       oldSuffix: String, with suffix: String) -> SelectionResult {
        let rangeName = kAXSelectedTextRangeAttribute as CFString
        let valueName = kAXValueAttribute as CFString
        var selected: CFTypeRef?
        guard AXUIElementCopyAttributeValue(field, rangeName, &selected) == .success,
              let selected, CFGetTypeID(selected) == AXValueGetTypeID() else { return .unsupported }
        var range = CFRange()
        guard AXValueGetValue(unsafeBitCast(selected, to: AXValue.self), .cfRange, &range),
              range.location >= 0, range.length > 0, isNativeTextField(field) else { return .unsupported }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(field, valueName, &value) == .success,
              let value = value as? String,
              let replacement = WordContext.replacingAutocompletion(
                value: value, selection: NSRange(location: range.location, length: range.length),
                tracked: trackedWord, oldSuffix: oldSuffix, replacement: suffix
              ) else { return .stale }
        var writableValue = DarwinBoolean(false)
        var writableRange = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(field, valueName, &writableValue) == .success, writableValue.boolValue,
              AXUIElementIsAttributeSettable(field, rangeName, &writableRange) == .success, writableRange.boolValue
        else { return .stale }
        var caret = CFRange(location: replacement.utf16.count, length: 0)
        guard let selection = AXValueCreate(.cfRange, &caret) else { return .stale }
        if AXUIElementSetAttributeValue(field, valueName, replacement as CFString) == .success,
           AXUIElementSetAttributeValue(field, rangeName, selection) == .success {
            return .replaced
        }
        AXUIElementSetAttributeValue(field, valueName, value as CFString)
        AXUIElementSetAttributeValue(field, rangeName, selected)
        return .stale
    }

    private func isNativeTextField(_ field: AXUIElement) -> Bool {
        var element = field
        for depth in 0..<16 {
            var role: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) == .success,
                  let role = role as? String else { return false }
            if depth == 0 && role != (kAXTextFieldRole as String) && role != (kAXTextAreaRole as String) { return false }
            if role == "AXWebArea" { return false }
            if role == (kAXWindowRole as String) || role == (kAXApplicationRole as String) { return true }
            var parent: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &parent) == .success,
                  let parent, CFGetTypeID(parent) == AXUIElementGetTypeID() else { return false }
            element = unsafeBitCast(parent, to: AXUIElement.self)
        }
        return false
    }

    private enum SelectionResult { case replaced, stale, unsupported }

    private func replaceSelection(in field: AXUIElement, trackedWord: String, oldSuffix: String, with suffix: String) -> SelectionResult {
        let rangeName = kAXSelectedTextRangeAttribute as CFString
        let textName = kAXSelectedTextAttribute as CFString
        var selection: CFTypeRef?
        guard AXUIElementCopyAttributeValue(field, rangeName, &selection) == .success,
              let selection, CFGetTypeID(selection) == AXValueGetTypeID()
        else { return .unsupported }
        let previous = unsafeBitCast(selection, to: AXValue.self)
        var caret = CFRange()
        guard AXValueGetValue(previous, .cfRange, &caret), caret.length == 0 else { return .stale }

        // A focus change, backspace or timeout can leave us tracking only
        // the end of a word. Check the start before applying any edit.
        if let context = wordContext(in: field, before: caret.location, trackedWord: trackedWord),
           !context { return .stale }

        var writableRange = DarwinBoolean(false)
        var writableText = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(field, rangeName, &writableRange) == .success, writableRange.boolValue,
              AXUIElementIsAttributeSettable(field, textName, &writableText) == .success, writableText.boolValue
        else { return .unsupported }

        // Some editors normalize inserted text before exposing its UTF-16 range.
        let actualLengths = [oldSuffix.utf16.count,
                             oldSuffix.precomposedStringWithCanonicalMapping.utf16.count,
                             oldSuffix.decomposedStringWithCanonicalMapping.utf16.count]
        var selected: AXValue?
        var couldRead = false
        for length in actualLengths where caret.location >= length {
            var range = CFRange(location: caret.location - length, length: length)
            guard let candidate = AXValueCreate(.cfRange, &range) else { continue }
            var existing: CFTypeRef?
            guard AXUIElementCopyParameterizedAttributeValue(
                field, kAXStringForRangeParameterizedAttribute as CFString, candidate, &existing
            ) == .success, let text = existing as? String else { continue }
            couldRead = true
            if text == oldSuffix {
                selected = candidate
                break
            }
        }
        guard let selected else { return couldRead ? .stale : .unsupported }
        guard AXUIElementSetAttributeValue(field, rangeName, selected) == .success else { return .unsupported }
        if AXUIElementSetAttributeValue(field, textName, suffix as CFString) == .success {
            return .replaced
        }
        AXUIElementSetAttributeValue(field, rangeName, previous)
        return .stale
    }

    private func wordContext(in field: AXUIElement, before caret: Int, trackedWord: String) -> Bool? {
        let spellings = [trackedWord, trackedWord.precomposedStringWithCanonicalMapping,
                         trackedWord.decomposedStringWithCanonicalMapping]
        var couldRead = false
        for length in Set(spellings.map { $0.utf16.count }) where caret >= length {
            let wordStart = caret - length
            // Two UTF-16 units cover a surrogate pair. Only the last
            // character before the word is needed to check its boundary.
            let contextStart = max(0, wordStart - 2)
            var range = CFRange(location: contextStart, length: caret - contextStart)
            guard let value = AXValueCreate(.cfRange, &range) else { continue }
            var text: CFTypeRef?
            guard AXUIElementCopyParameterizedAttributeValue(
                field, kAXStringForRangeParameterizedAttribute as CFString, value, &text
            ) == .success, let existing = text as? String else { continue }
            couldRead = true
            if WordContext.canReplace(tracked: trackedWord, editorText: existing,
                                      startsAtDocumentBoundary: wordStart == 0) {
                return true
            }
        }
        return couldRead ? false : nil
    }
}

@main
struct RKEYApp: App {
    @StateObject private var keyboard = Keyboard()

    var body: some Scene {
        MenuBarExtra {
            Button("Bảng điều khiển…") { keyboard.showConfiguration() }
            Divider()
            Text(keyboard.listening ? "Đang chạy · \(keyboard.switchShortcut.label)" : "Cần quyền Trợ năng")
            Button(keyboard.vietnamese ? "Chuyển sang tiếng Anh" : "Chuyển sang tiếng Việt") { keyboard.toggle() }
            if !keyboard.listening {
                Button("Cấp quyền Trợ năng…") { keyboard.requestAccess() }
            }
            Divider()
            Button("Giới thiệu RKEY") {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.orderFrontStandardAboutPanel(nil)
            }
            Button("Thoát RKEY") { NSApplication.shared.terminate(nil) }
        } label: {
            Text(keyboard.listening ? (keyboard.vietnamese ? "VI" : "EN") : "VI!")
                .onAppear { keyboard.begin() }
        }
    }
}

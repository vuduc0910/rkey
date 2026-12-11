import CoreGraphics
import Foundation

enum TypingMethod: UInt8, CaseIterable, Identifiable {
    case telex = 0, simpleTelex = 1, vni = 2

    var id: Self { self }
    var label: String {
        switch self {
        case .telex: "Telex"
        case .simpleTelex: "Simple Telex"
        case .vni: "VNI"
        }
    }

    var example: String { self == .vni ? "va2 → và" : "vaf → và" }
}

enum UnicodeEncoding: String, CaseIterable, Identifiable {
    case composed, decomposed

    var id: Self { self }
    var label: String { self == .composed ? "Unicode dựng sẵn (NFC)" : "Unicode tổ hợp (NFD)" }

    func encode(_ text: String) -> String {
        switch self {
        case .composed: text.precomposedStringWithCanonicalMapping
        case .decomposed: text.decomposedStringWithCanonicalMapping
        }
    }
}

enum WordContext {
    static func replacingAutocompletion(value: String, selection: NSRange, tracked: String,
                                        oldSuffix: String, replacement: String) -> String? {
        let units = Array(value.utf16)
        guard !tracked.isEmpty, !oldSuffix.isEmpty, selection.length > 0,
              selection.location >= 0, selection.location <= units.count,
              selection.length == units.count - selection.location else { return nil }
        let prefix = String(decoding: units.prefix(selection.location), as: UTF16.self)
        guard prefix.hasSuffix(oldSuffix),
              canReplace(tracked: tracked, editorText: prefix, startsAtDocumentBoundary: true) else { return nil }
        return String(prefix.dropLast(oldSuffix.count)) + replacement
    }

    static func canReplace(tracked: String, editorText: String, startsAtDocumentBoundary: Bool) -> Bool {
        let trailingWord = String(editorText.suffix(tracked.count))
        guard trailingWord == tracked else { return false }
        let preceding = editorText.dropLast(tracked.count).last
        if let preceding {
            return !preceding.isLetter && !preceding.isNumber && preceding != "_"
        }
        return startsAtDocumentBoundary
    }
}

enum ReplacementEvents {
    static func make(deleted: Int, suffix: String, original: CGEvent, tag: Int64, backspace: Bool = false) -> [CGEvent]? {
        var events: [CGEvent] = []
        func press(_ key: CGKeyCode, _ flags: CGEventFlags) -> Bool {
            for down in [true, false] {
                guard let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down) else { return false }
                event.flags = flags
                event.setIntegerValueField(.eventSourceUserData, value: tag)
                events.append(event)
            }
            return true
        }
        for _ in 0..<deleted {
            // Select the old suffix for replacement by the following
            // Unicode insertion in the same keyboard event stream.
            guard backspace ? press(51, []) : press(123, .maskShift) else { return nil }
        }
        if suffix.isEmpty && deleted > 0 && !backspace {
            guard press(51, []) else { return nil }
        }
        for text in suffix.unicodeScalars.map(String.init) {
            let unicode = Array(text.utf16)
            for down in [true, false] {
                guard let insertion = original.copy() else { return nil }
                insertion.type = down ? .keyDown : .keyUp
                insertion.flags = []
                insertion.setIntegerValueField(.keyboardEventAutorepeat, value: 0)
                insertion.keyboardSetUnicodeString(stringLength: unicode.count, unicodeString: unicode)
                insertion.setIntegerValueField(.eventSourceUserData, value: tag)
                events.append(insertion)
            }
        }
        return events
    }
}

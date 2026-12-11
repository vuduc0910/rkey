import CoreGraphics
import Foundation

func check(_ label: String, _ sequence: [(CGEventFlags, Bool)], toggles: [Int], preset: SwitchShortcut = .commandShift) {
    var shortcut = LanguageShortcut()
    let actual = sequence.enumerated().compactMap { index, event in
        shortcut.update(event.0, modifierChanged: event.1, preset: preset) ? index : nil
    }
    precondition(actual == toggles, "\(label): expected \(toggles), got \(actual)")
    print("PASS: \(label)")
}

let command: CGEventFlags = .maskCommand
let shift: CGEventFlags = .maskShift
let chord: CGEventFlags = [.maskCommand, .maskShift]
check("command first", [(command, true), (chord, true), (shift, true), ([], true)], toggles: [3])
check("shift first", [(shift, true), (chord, true), (command, true), ([], true)], toggles: [3])
check("command alone", [(command, true), ([], true)], toggles: [])
check("shift alone", [(shift, true), ([], true)], toggles: [])
check("Cmd+Shift+S and repeat", [(command, true), (chord, true), (chord, false), (chord, false), (command, true), ([], true)], toggles: [])
check("another shortcut before Shift", [(command, true), (command, false), (chord, true), (shift, true), ([], true)], toggles: [])
check("mouse while chord held", [(shift, true), (chord, true), (chord, false), (shift, true), ([], true)], toggles: [])
check("option cancels", [(chord, true), ([chord, .maskAlternate], true), (chord, true), ([], true)], toggles: [])
check("control cancels", [([chord, .maskControl], true), (chord, true), ([], true)], toggles: [])
check("two consecutive switches", [(chord, true), ([], true), (chord, true), ([], true)], toggles: [1, 3])
check("Caps Lock independent", [([chord, .maskAlphaShift], true), (.maskAlphaShift, true)], toggles: [1])

for preset in [SwitchShortcut.controlShift, .optionShift, .controlOption] {
    check("\(preset.label) switches once", [(preset.chord, true), ([], true)], toggles: [1], preset: preset)
    check("\(preset.label) does not intercept a three-key shortcut",
          [(preset.chord, true), (preset.chord, false), ([], true)], toggles: [], preset: preset)
    check("\(preset.label) ignores the default chord", [(chord, true), ([], true)], toggles: [], preset: preset)
}
check("shortcut disabled", [(chord, true), ([], true)], toggles: [], preset: .disabled)

let composed = UnicodeEncoding.composed.encode("a\u{0300}")
let decomposed = UnicodeEncoding.decomposed.encode("à")
precondition(composed.utf16.elementsEqual([0x00E0]))
precondition(decomposed.utf16.elementsEqual([0x0061, 0x0300]))
precondition(composed == decomposed)
print("PASS: composed and decomposed Unicode use the selected code units")

precondition(WordContext.canReplace(tracked: "ra", editorText: "ra", startsAtDocumentBoundary: true))
precondition(WordContext.canReplace(tracked: "va", editorText: " va", startsAtDocumentBoundary: false))
precondition(!WordContext.canReplace(tracked: "ra", editorText: "bra", startsAtDocumentBoundary: false))
precondition(!WordContext.canReplace(tracked: "ra", editorText: "_ra", startsAtDocumentBoundary: false))
precondition(!WordContext.canReplace(tracked: "ra", editorText: " ré", startsAtDocumentBoundary: false))
precondition(WordContext.canReplace(tracked: "và", editorText: " va\u{0300}", startsAtDocumentBoundary: false))
print("PASS: replacements require a matching word and boundary")


let replacementTag: Int64 = 0x5254454C4558
for keyCode: CGKeyCode in [0, 3, 14, 15, 37] {
    let original = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true)!
    original.flags = [.maskShift, .maskAlphaShift]
    original.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
    for encoding in UnicodeEncoding.allCases {
        for suffix in ["à", "Ề", "iệt", "đường", String(repeating: "a", count: 64)] {
            let text = encoding.encode(suffix)
            let events = ReplacementEvents.make(deleted: 2, suffix: text, original: original, tag: replacementTag)!
            precondition(events.count == 4 + 2 * text.unicodeScalars.count)
            for (index, event) in events.prefix(4).enumerated() {
                precondition(event.getIntegerValueField(.keyboardEventKeycode) == 123)
                precondition(event.type == (index.isMultiple(of: 2) ? .keyDown : .keyUp))
                precondition(event.flags == .maskShift)
            }
            var typed: [UniChar] = []
            for (index, event) in events.dropFirst(4).enumerated() {
                precondition(event.getIntegerValueField(.keyboardEventKeycode) == keyCode)
                precondition(event.type == (index.isMultiple(of: 2) ? .keyDown : .keyUp))
                precondition(event.flags.isEmpty)
                precondition(event.getIntegerValueField(.keyboardEventAutorepeat) == 0)
                var buffer = [UniChar](repeating: 0, count: 8)
                var length = 0
                event.keyboardGetUnicodeString(maxStringLength: buffer.count, actualStringLength: &length, unicodeString: &buffer)
                precondition(length == 1)
                if index.isMultiple(of: 2) { typed.append(buffer[0]) }
            }
            precondition(typed.elementsEqual(text.utf16))
            precondition(events.allSatisfy { $0.getIntegerValueField(.eventSourceUserData) == replacementTag })
            precondition(original.type == .keyDown && original.flags == [.maskShift, .maskAlphaShift])
        }
    }
}
print("PASS: replacement events type one Unicode scalar per paired down/up event")

let physical = CGEvent(keyboardEventSource: nil, virtualKey: 1, keyDown: true)!
for (deleted, suffix) in [(3, "ếng"), (1, ""), (0, "ư")] {
    let events = ReplacementEvents.make(deleted: deleted, suffix: suffix, original: physical,
                                        tag: replacementTag, backspace: true)!
    precondition(events.count == 2 * (deleted + suffix.count))
    for (index, event) in events.prefix(2 * deleted).enumerated() {
        precondition(event.getIntegerValueField(.keyboardEventKeycode) == 51)
        precondition(event.type == (index.isMultiple(of: 2) ? .keyDown : .keyUp))
        precondition(event.flags.isEmpty)
    }
    var typed = ""
    for event in events.dropFirst(2 * deleted) {
        precondition(event.getIntegerValueField(.keyboardEventKeycode) == 1)
        var buffer = [UniChar](repeating: 0, count: 8)
        var length = 0
        event.keyboardGetUnicodeString(maxStringLength: buffer.count, actualStringLength: &length, unicodeString: &buffer)
        let text = String(utf16CodeUnits: buffer, count: length)
        precondition(length == 1)
        if event.type == .keyDown { typed += text }
    }
    precondition(typed == suffix)
    precondition(events.allSatisfy { $0.getIntegerValueField(.eventSourceUserData) == replacementTag })
}
print("PASS: backspace replacement erases characters and types one character per key")


precondition(WordContext.replacingAutocompletion(
    value: "giavang.org", selection: NSRange(location: 3, length: 8),
    tracked: "gia", oldSuffix: "a", replacement: "á") == "giá")
precondition(WordContext.replacingAutocompletion(
    value: "mua giavang.org", selection: NSRange(location: 7, length: 8),
    tracked: "gia", oldSuffix: "a", replacement: "á") == "mua giá")
precondition(WordContext.replacingAutocompletion(
    value: "🙂 giavang.org", selection: NSRange(location: 6, length: 8),
    tracked: "gia", oldSuffix: "a", replacement: "a\u{0301}") == "🙂 giá")
precondition(WordContext.replacingAutocompletion(
    value: "giavang.org", selection: NSRange(location: 3, length: 0),
    tracked: "gia", oldSuffix: "a", replacement: "á") == nil)
precondition(WordContext.replacingAutocompletion(
    value: "giavang.org other", selection: NSRange(location: 3, length: 8),
    tracked: "gia", oldSuffix: "a", replacement: "á") == nil)
precondition(WordContext.replacingAutocompletion(
    value: "giavang.org", selection: NSRange(location: 3, length: 8),
    tracked: "ia", oldSuffix: "a", replacement: "á") == nil)
precondition(WordContext.replacingAutocompletion(
    value: "giavang.org", selection: NSRange(location: 3, length: 8),
    tracked: "gia", oldSuffix: "e", replacement: "ê") == nil)
print("PASS: autocomplete replacement edits the tracked prefix and removes the selected suggestion")

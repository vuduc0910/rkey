import CoreGraphics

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

import CoreGraphics

enum SwitchShortcut: String, CaseIterable, Identifiable {
    case commandShift, controlShift, optionShift, controlOption, disabled

    var id: Self { self }

    var label: String {
        switch self {
        case .commandShift: "⌘ + ⇧"
        case .controlShift: "⌃ + ⇧"
        case .optionShift: "⌥ + ⇧"
        case .controlOption: "⌃ + ⌥"
        case .disabled: "Tắt phím tắt"
        }
    }

    var chord: CGEventFlags {
        switch self {
        case .commandShift: [.maskCommand, .maskShift]
        case .controlShift: [.maskControl, .maskShift]
        case .optionShift: [.maskAlternate, .maskShift]
        case .controlOption: [.maskControl, .maskAlternate]
        case .disabled: []
        }
    }
}

struct LanguageShortcut {
    private var armed = false
    private var cancelled = false

    mutating func update(_ flags: CGEventFlags, modifierChanged: Bool, preset: SwitchShortcut = .commandShift) -> Bool {
        let modifiers = flags.intersection([.maskCommand, .maskShift, .maskControl, .maskAlternate, .maskSecondaryFn])
        let chord = preset.chord
        guard !chord.isEmpty else { return false }
        if modifiers.intersection(chord).isEmpty {
            let toggle = modifierChanged && modifiers.isEmpty && armed && !cancelled
            self = Self()
            return toggle
        }
        if !modifierChanged || !modifiers.subtracting(chord).isEmpty {
            cancelled = true
        }
        if modifiers == chord && !cancelled {
            armed = true
        }
        return false
    }
}

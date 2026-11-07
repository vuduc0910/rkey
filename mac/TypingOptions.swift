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

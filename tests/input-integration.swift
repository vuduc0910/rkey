// Run with RKEY enabled and Accessibility granted to the invoking terminal.
// Select Telex/Simple Telex, English restoration and old-style tone placement.
// For VNI, select VNI in RKEY and run with --vni. NFC and NFD are supported.
// This sends real key events to a temporary AppKit/WebKit fixture app.
import AppKit
import ApplicationServices

let testDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("rkey-input-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: testDirectory, withIntermediateDirectories: true)
let fixtureApp = testDirectory.appendingPathComponent("RKEY Input Fixture.app")
let contents = fixtureApp.appendingPathComponent("Contents")
let executables = contents.appendingPathComponent("MacOS")
try FileManager.default.createDirectory(at: executables, withIntermediateDirectories: true)
let fixtureSource = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("InputFixture.swift")
let compiler = Process()
compiler.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
compiler.arguments = ["swiftc", "-parse-as-library", fixtureSource.path, "-o", executables.appendingPathComponent("InputFixture").path]
try compiler.run()
compiler.waitUntilExit()
verify(compiler.terminationStatus == 0, "Fixture compilation failed")
let info: [String: Any] = ["CFBundleIdentifier": "local.rkey.input.fixture", "CFBundleName": "RKEY Input Fixture",
                          "CFBundleExecutable": "InputFixture", "CFBundlePackageType": "APPL"]
try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
    .write(to: contents.appendingPathComponent("Info.plist"))

func verify(_ condition: @autoclosure () -> Bool, _ message: String = "Assertion failed") {
    guard condition() else {
        print("FAIL \(message)")
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: "local.rkey.input.fixture")
            where app.bundleURL?.resolvingSymlinksInPath() == fixtureApp.resolvingSymlinksInPath() { app.terminate() }
        exit(1)
    }
}

func pause(_ seconds: TimeInterval) {
    RunLoop.current.run(until: Date().addingTimeInterval(seconds))
}

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    AXUIElementCopyAttributeValue(element, name as CFString, &value)
    return value
}

func findField(_ element: AXUIElement, label: String, depth: Int = 0) -> AXUIElement? {
    guard depth < 32 else { return nil }
    let role = attribute(element, kAXRoleAttribute) as? String
    let title = attribute(element, kAXTitleAttribute) as? String
    let description = attribute(element, kAXDescriptionAttribute) as? String
    if (role == "AXTextArea" || role == "AXTextField"),
       title == label || description == label { return element }
    for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
        if let field = findField(child, label: label, depth: depth + 1) { return field }
    }
    return nil
}

let keyCodes: [Character: CGKeyCode] = [
    "a":0,"b":11,"c":8,"d":2,"e":14,"f":3,"g":5,"h":4,"i":34,"j":38,
    "k":40,"l":37,"m":46,"n":45,"o":31,"p":35,"q":12,"r":15,"s":1,"t":17,
    "u":32,"v":9,"w":13,"x":7,"y":16,"z":6," ":49,",":43,".":47,
    "1":18,"2":19,"3":20,"4":21,"5":23,"6":22,"7":26,"8":28,"9":25,"0":29,
]
let eventSource = CGEventSource(stateID: .privateState)
func sendKey(_ code: CGKeyCode, flags: CGEventFlags = [], text: String? = nil) {
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: eventSource, virtualKey: code, keyDown: down)!
        event.flags = flags
        if let text {
            let units = Array(text.utf16)
            event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        }
        event.post(tap: .cghidEventTap)
    }
}

func focus(_ field: AXUIElement) {
    AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    var point = CGPoint()
    let position = attribute(field, kAXPositionAttribute) as! AXValue
    verify(AXValueGetValue(position, .cgPoint, &point))
    point.x += 25
    point.y += 25
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: eventSource, mouseType: type,
                mouseCursorPosition: point, mouseButton: .left)!.post(tap: .cghidEventTap)
    }
    pause(0.15)
}

func waitForText(_ field: AXUIElement, expected: String) -> String {
    var actual = ""
    for _ in 0..<100 {
        pause(0.03)
        // WebKit contenteditable exposes preserved trailing spaces as NBSP.
        actual = (attribute(field, kAXValueAttribute) as? String ?? "")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
        if actual == expected { return actual }
    }
    return actual
}

let isVni = CommandLine.arguments.contains("--vni")
let cases: [(String, String)] = isVni ? [
    ("a33bc a66bc u77bc d99bc ", "a3bc a6bc u7bc d9bc "),
    ("d9e62 d9e26 con2 va6y5 tie6ng1 Vie6t5 ", "đề đề còn vậy tiếng Việt "),
    ("a1 a2 a3 a4 a5 a61 a62 a63 a64 a65 ", "á à ả ã ạ ấ ầ ẩ ẫ ậ "),
    ("d9u7o7c5 ngu7o7i2, hoa2. ", "được người, hòa. "),
] : [
    ("dasd dawngsd duowcjd dieenjd dooisd ", "đá đắng được điện đối "),
    ("arrc tesst casse aaabc awword dddabc ", "arc test case aabc aword ddabc "),
    ("laf laaf laan lanf laam lamf ", "là lầ lân làn lâm làm "),
    ("ddeef ddefe conf vaayj tieengs Vieetj ", "đề đề còn vậy tiếng Việt "),
    ("as af ar ax aj aas aaf aar aax aaj ", "á à ả ã ạ ấ ầ ẩ ẫ ậ "),
    ("hawcj hoawcj ", "hặc hoặc "),
    ("awf eef oof owf uwf uowf ", "ằ ề ồ ờ ừ ườ "),
    ("dduowcj nguowif, hoaf. ", "được người, hòa. "),
    ("VIEETJ vieetj Vieetj ", "VIỆT việt Việt "),
    ("version export test case, vaf ", "version export test case, và "),
    ("🙂 vaf ", "🙂 và "),
]

verify(AXIsProcessTrusted() && CGPreflightPostEventAccess(), "Accessibility permission required")
var checked = 0
let open = Process()
open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
open.arguments = ["-n", fixtureApp.path]
try open.run()
open.waitUntilExit()
verify(open.terminationStatus == 0)
pause(1)
do {
    let appName = "InputFixture"
    let bundleID = "local.rkey.input.fixture"
    let labels = ["RKEY native", "RKEY textarea", "RKEY input", "RKEY contenteditable"]
    let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first { $0.bundleURL?.resolvingSymlinksInPath() == fixtureApp.resolvingSymlinksInPath() }!
    defer { app.terminate() }
    app.activate()
    let application = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetAttributeValue(application, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    pause(0.5)
    let windows = attribute(application, kAXWindowsAttribute) as? [AXUIElement] ?? []
    let window = windows.first { (attribute($0, kAXTitleAttribute) as? String ?? "").contains("RKEY input test") }!
    for label in labels {
        var candidate: AXUIElement?
        for _ in 0..<30 {
            candidate = findField(window, label: label)
            if candidate != nil { break }
            pause(0.1)
        }
        verify(candidate != nil, "Missing test field \(label)")
        let field = candidate!
        for delay in [0.01, 0.001] {
            for (keys, expected) in cases {
                print("CHECK \(label) \(delay) \(keys.debugDescription)")
                fflush(stdout)
                app.activate()
                DistributedNotificationCenter.default().postNotificationName(
                    Notification.Name("local.rkey.input.fixture.reset"), object: nil,
                    userInfo: nil, deliverImmediately: true
                )
                verify(waitForText(field, expected: "").isEmpty, "Failed to reset test field")
                focus(field)
                for key in keys {
                    verify(NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier,
                           "Test fixture lost keyboard focus")
                    sendKey(keyCodes[Character(key.lowercased())] ?? 0,
                            flags: key.isUppercase ? .maskShift : [], text: String(key))
                    pause(delay)
                }
                let actual = waitForText(field, expected: expected)
                verify(actual == expected,
                             "\(appName) \(label) \(delay)s \(keys.debugDescription) expected \(expected.debugDescription), got \(actual.debugDescription)")
                checked += 1
            }
        }
        print("PASS \(appName) \(label)")
    }
}
print("PASS \(checked) live keyboard cases")

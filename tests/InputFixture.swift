import AppKit
import WebKit

@main
final class InputFixture: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var resetObserver: NSObjectProtocol?

    static func main() {
        let app = NSApplication.shared
        let delegate = InputFixture()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.set(false, forKey: "NSAutomaticCapitalizationEnabled")
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 680))
        let scroll = NSScrollView(frame: NSRect(x: 20, y: 540, width: 760, height: 120))
        let text = NSTextView(frame: scroll.bounds)
        text.font = .systemFont(ofSize: 22)
        text.setAccessibilityLabel("RKEY native")
        text.isContinuousSpellCheckingEnabled = false
        text.isAutomaticSpellingCorrectionEnabled = false
        text.isAutomaticTextReplacementEnabled = false
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.isAutomaticTextCompletionEnabled = false
        scroll.documentView = text
        content.addSubview(scroll)

        let web = WKWebView(frame: NSRect(x: 20, y: 20, width: 760, height: 500))
        web.loadHTMLString("""
        <!doctype html><meta charset="utf-8"><title>RKEY input test</title>
        <style>body{font:18px system-ui}textarea,input,[contenteditable]{display:block;box-sizing:border-box;width:95%;height:100px;margin:15px;padding:10px;font:22px system-ui;border:1px solid gray}</style>
        <textarea aria-label="RKEY textarea" spellcheck="false" autocorrect="off" autocapitalize="off"></textarea>
        <input aria-label="RKEY input" spellcheck="false" autocorrect="off" autocapitalize="off">
        <div contenteditable="true" role="textbox" aria-label="RKEY contenteditable" spellcheck="false" autocorrect="off" autocapitalize="off"></div>
        """, baseURL: nil)
        content.addSubview(web)
        resetObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("local.rkey.input.fixture.reset"), object: nil, queue: .main
        ) { _ in
            text.string = ""
            web.evaluateJavaScript("""
            document.querySelectorAll('textarea,input').forEach(element => {
                element.value = '';
            });
            document.querySelector('[contenteditable]').textContent = '';
            """)
        }
        window = NSWindow(contentRect: content.bounds, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "RKEY input test"
        window.contentView = content
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

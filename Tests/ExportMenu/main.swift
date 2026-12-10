import AppKit
import WebKit

@MainActor
final class ExportMenuTest: NSObject, WKNavigationDelegate {
    let webView: WKWebView = {
        let configuration = WKWebViewConfiguration(); configuration.websiteDataStore = .nonPersistent()
        return WKWebView(frame: .zero, configuration: configuration)
    }()
    var scenario = 0
    let fixtures = [
        "<button onclick=\"document.body.dataset.exported='yes'\">Export CSV</button>",
        """
        <button aria-label="More actions for usage events" aria-expanded="false"
          onpointerdown="this.dataset.pointerPressed = 'yes'"
          onclick="if (!this.dataset.pointerPressed) { this.setAttribute('aria-expanded', 'true'); document.getElementById('menu').hidden = false }">More</button>
        <div id="menu" role="menu" hidden>
          <a href="#" role="menuitem" onclick="event.preventDefault(); document.body.dataset.exported='yes'">Export CSV</a>
        </div>
        """,
        "<div>No usage events found</div>",
        "<button aria-label='Unrelated actions' onclick=\"document.body.dataset.exported='wrong'\">More</button>"
    ]
    func run() { webView.navigationDelegate = self; load() }
    func load() { webView.loadHTMLString("<html><body>\(fixtures[scenario])</body></html>", baseURL: nil) }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { evaluate(first: true) }
    func evaluate(first: Bool) {
        webView.evaluateJavaScript(UsageExporter.triggerScript) { value, error in
            guard error == nil else { fatalError("Export script failed: \(error!)") }
            if self.scenario == 1 && first {
                guard value as? Bool != true else { fatalError("Opening the menu is not an export") }
                self.evaluate(first: false); return
            }
            let correct = self.scenario == 2 ? (value as? String == "empty") : (value as? Bool == (self.scenario < 2))
            guard correct else { fatalError("Unexpected export result in scenario \(self.scenario): \(String(describing: value))") }
            self.webView.evaluateJavaScript("document.body.dataset.exported || ''") { result, error in
                let exported = self.scenario < 2 ? "yes" : ""
                guard error == nil, result as? String == exported else { fatalError("Wrong action in scenario \(self.scenario)") }
                self.scenario += 1
                if self.scenario == self.fixtures.count { print("PASS: export button, menu, empty period and unrelated actions"); exit(0) }
                self.load()
            }
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared, test = ExportMenuTest()
    test.run()
    Timer.scheduledTimer(withTimeInterval: 15, repeats: false) { _ in print("FAIL: export fixture timed out"); exit(1) }
    app.run()
}

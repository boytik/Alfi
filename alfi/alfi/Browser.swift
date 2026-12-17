import SwiftUI
import WebKit

@Observable final class Browser: NSObject, WKNavigationDelegate {
    let web: WKWebView
    var failed = false
    var loading = true
    fileprivate var last = Settings.home

    override init() {
        let config = WKWebViewConfiguration()
        let script = """
        if (location.origin === 'https://\(Settings.home.host!)') {
            window.__native = {device_id: '\(DeviceRegistry.webDeviceID)'};
        }
        """
        config.userContentController.addUserScript(WKUserScript(
            source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = .clear
    }

    func load(_ url: URL) {
        last = url
        failed = false
        loading = true
        web.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
            failed = true
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if action.targetFrame?.isMainFrame == false { decisionHandler(.allow); return }
        if Settings.trusted(url) {
            if action.targetFrame == nil { decisionHandler(.cancel); load(url) }
            else { last = url; decisionHandler(.allow) }
        } else {
            decisionHandler(.cancel)
            if action.navigationType == .linkActivated && ["https","mailto","tel"].contains(url.scheme) {
                UIApplication.shared.open(url)
            }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript("""
            if (window.__native && typeof window.twSetNativeDeviceId === 'function') {
                window.twSetNativeDeviceId(window.__native.device_id);
            }
            """)
        loading = false
        failed = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { failed = true }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        self.webView(webView, didFailProvisionalNavigation: navigation, withError: error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { failed = true }
}

struct WebScreen: View {
    let browser: Browser
    @State private var offlineTool: Tool?
    private enum Tool: String, Identifiable {
        case practice, glossary
        var id: String { rawValue }
    }
    var body: some View {
        WebContainer(browser: browser).overlay {
            if browser.failed {
                ContentUnavailableView {
                    Label("Couldn’t load Alfie", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("Check your connection and try again.")
                } actions: {
                    VStack(spacing: 20) {
                        Button("Try again") { browser.load(browser.last) }.buttonStyle(.bordered)
                        Text("Available offline").font(.caption).foregroundStyle(.secondary)
                        HStack(spacing: 26) {
                            Button("Practice") { offlineTool = .practice }
                            Button("Glossary") { offlineTool = .glossary }
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).background(forest)
            } else if browser.loading {
                ProgressView("Opening Alfie…").frame(maxWidth: .infinity, maxHeight: .infinity).background(forest)
            }
        }
        .sheet(item: $offlineTool) { tool in
            VStack(spacing: 0) {
                HStack { Spacer(); Button("Done") { offlineTool = nil }.padding() }
                switch tool {
                case .practice: Practice()
                case .glossary: DictionaryView()
                }
            }.background(forest)
        }
        .onChange(of: browser.failed) { _, failed in
            if !failed { offlineTool = nil }
        }
    }
}

private struct WebContainer: UIViewRepresentable {
    let browser: Browser
    func makeUIView(context: Context) -> WKWebView { browser.web }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

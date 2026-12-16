import SwiftUI
import WebKit

@Observable final class Browser: NSObject, WKNavigationDelegate {
    let web = WKWebView()
    var failed = false
    var loading = true
    var back = false
    fileprivate var last = Settings.home

    override init() {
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

    func reload() { load(web.url ?? last) }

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
        loading = false
        back = webView.canGoBack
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
    var body: some View {
        WebContainer(browser: browser).overlay {
            if browser.failed {
                ContentUnavailableView {
                    Label("Couldn’t load Alfie", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("Check your connection and try again.")
                } actions: {
                    Button("Try again") { browser.load(browser.last) }
                }.background(forest)
            } else if browser.loading {
                ProgressView("Opening Alfie…").frame(maxWidth: .infinity, maxHeight: .infinity).background(forest)
            }
        }
    }
}

private struct WebContainer: UIViewRepresentable {
    let browser: Browser
    func makeUIView(context: Context) -> WKWebView { browser.web }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

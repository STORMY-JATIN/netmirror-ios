import SwiftUI
import WebKit

final class WebBrowserState: ObservableObject {
    @Published var canGoBack = false
    @Published var isLoading = true
    @Published var useNativePlayer = true
    @Published var activeStream: StreamRequest?
    @Published var adBlockReady = false

    weak var webView: WKWebView?

    func goBack() { webView?.goBack() }
    func reload() { webView?.reload() }
    func goHome() {
        webView?.load(URLRequest(url: AppConfig.homeURL))
    }

    func syncNativePlayerToggle() {
        let js = "window.__nmNativePlayerEnabled = \(useNativePlayer ? "true" : "false");"
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }
}

struct WebViewContainer: UIViewRepresentable {
    @ObservedObject var state: WebBrowserState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeUIView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "nmPlay")

        let toggleBoot = WKUserScript(
            source: "window.__nmNativePlayerEnabled = \(state.useNativePlayer ? "true" : "false");",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        contentController.addUserScript(toggleBoot)

        if let hookJS = AdBlocker.loadHookScript() {
            let script = WKUserScript(
                source: hookJS,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false
            )
            contentController.addUserScript(script)
        }

        let config = WKWebViewConfiguration()
        config.userContentController = contentController
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        // Use consistent mobile content mode on iPad so playback matches iPhone behavior
        config.defaultWebpagePreferences.preferredContentMode = .mobile

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        // Keep WebKit's native User-Agent so JS environment matches the reported iOS version
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 20/255, green: 20/255, blue: 20/255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.automaticallyAdjustsScrollIndicatorInsets = false
        webView.scrollView.bounces = true

        state.webView = webView

        AdBlocker.loadRuleList { ruleList in
            if let ruleList {
                config.userContentController.add(ruleList)
            }
            state.adBlockReady = true
            webView.load(URLRequest(url: AppConfig.homeURL))
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        state.syncNativePlayerToggle()
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "nmPlay")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let state: WebBrowserState

        init(state: WebBrowserState) {
            self.state = state
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.state.isLoading = true
                self.state.canGoBack = webView.canGoBack
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.state.isLoading = false
                self.state.canGoBack = webView.canGoBack
                self.state.syncNativePlayerToggle()
            }
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            DispatchQueue.main.async {
                self.state.isLoading = false
                self.state.canGoBack = webView.canGoBack
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if AppConfig.isBlockedURL(url) {
                decisionHandler(.cancel)
                return
            }

            // Route direct .m3u8 / .mp4 navigations straight into AVPlayer when enabled
            let ext = url.pathExtension.lowercased()
            if state.useNativePlayer && (ext == "m3u8" || ext == "mp4") {
                presentNativeStream(url: url, title: webView.title ?? "NetMirror", referer: AppConfig.playerReferer, docCookie: "", webView: webView)
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.allow)
        }

        // Suppress popunder windows completely (equivalent to nmweb.py window.open -> null)
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url, !AppConfig.isBlockedURL(url), AppConfig.isAllowedHost(url.host ?? "") {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "nmPlay",
                  state.useNativePlayer,
                  let body = message.body as? [String: Any],
                  let srcString = body["src"] as? String,
                  let webView = state.webView else {
                return
            }

            let resolvedURL: URL?
            if srcString.hasPrefix("//") {
                resolvedURL = URL(string: "https:" + srcString)
            } else if srcString.hasPrefix("/") {
                resolvedURL = URL(string: AppConfig.playerOrigin + srcString)
            } else {
                resolvedURL = URL(string: srcString)
            }

            guard let streamURL = resolvedURL else { return }

            let title = (body["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let referer = (body["referer"] as? String) ?? AppConfig.playerReferer
            let docCookie = (body["cookie"] as? String) ?? ""
            let userAgent = (body["userAgent"] as? String) ?? ""

            presentNativeStream(
                url: streamURL,
                title: (title?.isEmpty == false) ? title! : "NetMirror",
                referer: referer,
                docCookie: docCookie,
                userAgent: userAgent,
                webView: webView
            )
        }

        private func presentNativeStream(
            url: URL,
            title: String,
            referer: String,
            docCookie: String,
            userAgent: String = "",
            webView: WKWebView
        ) {
            webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                let host = url.host?.lowercased() ?? ""
                let matched = cookies.filter { cookie in
                    let dom = cookie.domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
                    return host == dom || host.hasSuffix("." + dom) || dom.hasSuffix("net11.cc") || dom.hasSuffix("net89.cc")
                }

                let storeHeader = matched.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
                let finalCookie = storeHeader.isEmpty ? docCookie : storeHeader

                DispatchQueue.main.async {
                    self.state.activeStream = StreamRequest(
                        url: url,
                        title: title,
                        referer: referer,
                        cookieHeader: finalCookie,
                        userAgent: userAgent
                    )
                }
            }
        }
    }
}

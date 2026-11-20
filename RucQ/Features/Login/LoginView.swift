import SwiftUI
import WebKit

struct LoginView: View {
    let onFinish: () -> Void

    var body: some View {
        LoginWebView(onFinish: onFinish)
            .ignoresSafeArea(edges: .bottom)
            .interactiveDismissDisabled()
    }
}

private struct LoginWebView: UIViewRepresentable {
    let onFinish: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.navigationDelegate = context.coordinator
        web.load(URLRequest(url: AppConfig.baseURL.appending(path: "api/me")))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onFinish: () -> Void
        private var finished = false

        init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard !finished, let url = webView.url, url.host == AppConfig.baseURL.host else { return }
            finished = true
            webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                for c in cookies { HTTPCookieStorage.shared.setCookie(c) }
                DispatchQueue.main.async { self.onFinish() }
            }
        }
    }
}

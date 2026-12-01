//
//  SuwonWebView.swift
//  SuwonCultureMap
//
//  WKWebView 를 SwiftUI 에서 쓰기 위한 감싸개.
//  SwiftUI 기본 WebView 는 당겨서 새로 고침(.refreshable)을 지원하지 않아 UIKit 으로 직접 만든다.
//  - 화면 왼쪽 끝에서 밀면 뒤로 가기, 오른쪽 끝에서 밀면 앞으로 가기
//  - 위에서 아래로 당기면 새로 고침
//  - 링크: 우리 사이트는 앱 안, 지도 · 카카오톡 등은 그 앱, 다른 사이트는 앱 안 사파리 창 (LinkRouter)
//  - 캘린더(.ics) → iOS 일정 추가 화면, 웹의 alert · confirm → iOS 알림창
//

import SafariServices
import SwiftUI
import WebKit

/// 웹 화면 상태 (로딩 막대 · 상단 바탕색)
struct WebState: Equatable {
    var progress: Double = 0
    var isLoading = false
    /// 웹 페이지 바탕색 — 상태 표시줄(노치) 뒤를 같은 색으로 칠한다 (웹 다크 모드 따라감)
    var pageBackground: UIColor?
}

struct SuwonWebView: UIViewRepresentable {
    let url: URL
    var onChange: (WebState) -> Void = { _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(onChange: onChange)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        #if DEBUG
        webView.isInspectable = true // 맥 사파리 > 개발 메뉴에서 웹 화면 점검
        #endif

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(Coordinator.handleRefresh(_:)),
            for: .valueChanged
        )
        webView.scrollView.refreshControl = refreshControl

        context.coordinator.attach(to: webView)
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onChange = onChange
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var onChange: (WebState) -> Void
        private weak var webView: WKWebView?
        private var observations: [NSKeyValueObservation] = []

        init(onChange: @escaping (WebState) -> Void) {
            self.onChange = onChange
        }

        func attach(to webView: WKWebView) {
            self.webView = webView
            observations = [
                webView.observe(\.estimatedProgress) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.reportState() }
                },
                webView.observe(\.isLoading) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.reportState() }
                },
                webView.observe(\.underPageBackgroundColor) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.reportState() }
                },
            ]
        }

        private func reportState() {
            guard let webView else { return }
            onChange(WebState(
                progress: webView.estimatedProgress,
                isLoading: webView.isLoading,
                pageBackground: webView.underPageBackgroundColor
            ))
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            webView?.reload()
        }

        private func endRefreshing() {
            webView?.scrollView.refreshControl?.endRefreshing()
        }

        // MARK: - 링크 처리

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            // targetFrame 이 없으면 새 창(target=_blank) — 화면 전체 이동으로 본다
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            let action = LinkRouter.action(for: url, isMainFrame: isMainFrame)
            if action == .allow {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
                perform(action, from: webView)
            }
        }

        /// target=_blank · window.open: 우리 사이트면 지금 화면에서, 아니면 LinkRouter 대로
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url {
                let action = LinkRouter.action(for: url, isMainFrame: true)
                if action == .allow {
                    webView.load(navigationAction.request)
                } else {
                    perform(action, from: webView)
                }
            }
            return nil
        }

        private func perform(_ action: LinkAction, from webView: WKWebView) {
            switch action {
            case .allow:
                break
            case .openExternalApp(let url):
                // 앱이 없으면 열리지 않음 → 웹의 openAppOrWeb 이 잠시 뒤 웹 주소로 넘어감
                UIApplication.shared.open(url)
            case .openMap(let url):
                // 지도 앱이 있으면 앱으로(유니버설 링크), 없으면 앱 안 사파리
                UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { [weak self, weak webView] opened in
                    guard !opened, let self, let webView else { return }
                    self.openInAppBrowser(url, from: webView)
                }
            case .openInAppBrowser(let url):
                openInAppBrowser(url, from: webView)
            case .addToCalendar(let url):
                addToCalendar(url, from: webView)
            }
        }

        private func openInAppBrowser(_ url: URL, from webView: WKWebView) {
            guard let presenter = webView.topPresenter else { return }
            let safari = SFSafariViewController(url: url)
            presenter.present(safari, animated: true)
        }

        private func addToCalendar(_ url: URL, from webView: WKWebView) {
            Task { @MainActor [weak webView] in
                guard let webView else { return }
                var request = URLRequest(url: url)
                let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
                HTTPCookie.requestHeaderFields(with: cookies.filter { url.host?.hasSuffix($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) ?? false })
                    .forEach { request.setValue($1, forHTTPHeaderField: $0) }
                do {
                    let (data, _) = try await URLSession.shared.data(for: request)
                    guard let text = String(data: data, encoding: .utf8),
                          let event = ICSParser.parseFirstEvent(text) else {
                        throw URLError(.cannotParseResponse)
                    }
                    if let presenter = webView.topPresenter {
                        CalendarImporter.shared.present(event, from: presenter)
                    }
                } catch {
                    showAlert(message: "일정을 불러오지 못했어요. 잠시 뒤 다시 시도해 주세요.", from: webView) {}
                }
            }
        }

        // MARK: - 로딩 끝

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            endRefreshing()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            endRefreshing()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            endRefreshing()
        }

        // MARK: - 웹의 alert · confirm · prompt → iOS 알림창 (웹뷰는 기본으로 아무것도 안 띄움)

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor () -> Void
        ) {
            showAlert(message: message, from: webView, done: completionHandler)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor (Bool) -> Void
        ) {
            guard let presenter = webView.topPresenter else { return completionHandler(false) }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "확인", style: .default) { _ in completionHandler(true) })
            presenter.present(alert, animated: true)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor (String?) -> Void
        ) {
            guard let presenter = webView.topPresenter else { return completionHandler(nil) }
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { $0.text = defaultText }
            alert.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in completionHandler(nil) })
            alert.addAction(UIAlertAction(title: "확인", style: .default) { [weak alert] _ in
                completionHandler(alert?.textFields?.first?.text)
            })
            presenter.present(alert, animated: true)
        }

        private func showAlert(message: String, from webView: WKWebView, done: @escaping @MainActor () -> Void) {
            guard let presenter = webView.topPresenter else { return done() }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "확인", style: .default) { _ in done() })
            presenter.present(alert, animated: true)
        }
    }
}

private extension UIView {
    /// 지금 맨 위에 떠 있는 화면 (알림창 · 사파리 창을 띄울 곳)
    var topPresenter: UIViewController? {
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

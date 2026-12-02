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
//  - 못 열면(오프라인 · 서버 연결 실패) loadError 를 알려 앱이 다시 시도 화면을 띄움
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
    /// 페이지를 못 열었을 때 이유 (nil 이면 정상)
    var loadError: LoadError?
}

/// 페이지를 못 연 이유
enum LoadError: Equatable {
    /// 인터넷 연결 없음 · 끊김 · 시간 초과 등 — 네트워크가 돌아오면 자동으로 다시 시도
    case offline
    /// 서버가 오류(5xx)를 돌려줌 — 점검 · 배포 중일 수 있음
    case server(status: Int)
    /// 그 밖의 이유 (인증서 등)
    case other(code: Int)

    /// 오프라인으로 보는 오류 코드 (NSURLError)
    static func from(_ error: Error) -> LoadError? {
        let nsError = error as NSError
        // 사용자가 다른 링크를 눌러 앞 요청이 취소된 것 · 앱이 링크를 가로챈 것은 오류가 아님
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return nil }
        if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 { return nil } // 정책으로 중단(가로챈 링크)
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost,
                 NSURLErrorTimedOut, NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost,
                 NSURLErrorDNSLookupFailed, NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff:
                return .offline
            default:
                break
            }
        }
        return .other(code: nsError.code)
    }

    /// 우리 사이트 화면이 서버 오류(5xx)면 오류로 본다. 4xx(없는 페이지 등)는 웹이 보여 주는 안내를 그대로 둔다
    static func from(httpStatus: Int, url: URL?) -> LoadError? {
        guard (500...599).contains(httpStatus),
              let host = url?.host?.lowercased(), AppConfig.appHosts.contains(host) else { return nil }
        return .server(status: httpStatus)
    }
}

extension DynamicTypeSize {
    /// 아이폰 설정 > 디스플레이 및 밝기 > 텍스트 크기 → 웹 화면 확대 비율 (기본 '크게' = 100%).
    /// 웹은 글자를 px 로 정해 두어 글자만 키우면 칸에서 넘칠 수 있어 화면 전체를 확대한다.
    /// 확대하면 웹이 보는 화면 폭이 그만큼 좁아지므로(390pt ÷ 1.3 ≈ 300px) 손쉬운 사용의 더 큰 크기도 130% 에서 멈춘다
    var webPageZoom: CGFloat {
        switch self {
        case .xSmall: 0.85
        case .small: 0.9
        case .medium: 0.95
        case .large: 1
        case .xLarge: 1.1
        case .xxLarge: 1.2
        case .xxxLarge: 1.25
        default: 1.3 // 손쉬운 사용 크기 (accessibility1~5)
        }
    }
}

struct SuwonWebView: UIViewRepresentable {
    let url: URL
    /// 값이 바뀌면 못 연 페이지를 다시 연다 (다시 시도 버튼 · 네트워크 복구)
    var retryToken = 0
    /// 값이 바뀌면 오래 묵은 화면을 새로 고친다 (백그라운드에서 오래 있다 돌아옴)
    var staleRefreshToken = 0
    /// 아이폰 설정의 글자 크기 → 웹 화면 확대 비율 (DynamicTypeSize.webPageZoom)
    var pageZoom: CGFloat = 1
    var onChange: (WebState) -> Void = { _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(onChange: onChange)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        // navigator.share → iOS 기본 공유 창
        configuration.userContentController.addUserScript(NativeShare.userScript)
        configuration.userContentController.addScriptMessageHandler(
            context.coordinator.shareHandler, contentWorld: .page, name: NativeShare.handlerName
        )
        // 행사 알림 → iOS 로컬 알림 (EventAlert.swift). 이 이름이 있으면 웹이 알림 단추를 보임
        configuration.userContentController.addScriptMessageHandler(
            context.coordinator.alertHandler, contentWorld: .page, name: EventAlert.handlerName
        )
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.pageZoom = pageZoom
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

        context.coordinator.attach(to: webView, homeURL: url)
        webView.load(URLRequest(url: url))
        context.coordinator.connectQuickActions() // 첫 화면 요청 뒤에 — 꺼져 있다 빠른 메뉴로 켜진 경우 첫 화면에 이어서 탭을 누름
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onChange = onChange
        // 앱을 쓰다가 설정(제어 센터)에서 글자 크기를 바꾸면 바로 따라감
        if webView.pageZoom != pageZoom {
            webView.pageZoom = pageZoom
        }
        if context.coordinator.retryToken != retryToken {
            context.coordinator.retryToken = retryToken
            context.coordinator.retry()
        }
        if context.coordinator.staleRefreshToken != staleRefreshToken {
            context.coordinator.staleRefreshToken = staleRefreshToken
            context.coordinator.refreshIfIdle()
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var onChange: (WebState) -> Void
        private weak var webView: WKWebView?
        private var observations: [NSKeyValueObservation] = []
        private var homeURL: URL?
        /// 못 연 주소 — 다시 시도할 때 연다
        private var failedURL: URL?
        private var loadError: LoadError?
        var retryToken = 0
        var staleRefreshToken = 0
        /// 빠른 메뉴로 누를 탭 — 첫 화면이 다 그려지면 누름 (didFinish)
        private var pendingTab: String?
        let shareHandler = NativeShareHandler()
        let alertHandler = EventAlertHandler()
        private let googleSignIn = GoogleSignIn()
        /// 캘린더 파일을 받는 동안 띄우는 표시 (일정 화면이 뜨기 전 빈 틈)
        private var calendarSpinner: UIActivityIndicatorView?

        init(onChange: @escaping (WebState) -> Void) {
            self.onChange = onChange
        }

        func attach(to webView: WKWebView, homeURL: URL) {
            self.webView = webView
            self.homeURL = homeURL
            shareHandler.webView = webView
            // 행사 알림을 누르면 그 행사 주소를 웹뷰에서 엶
            EventAlertCenter.shared.open = { [weak webView] url in
                webView?.load(URLRequest(url: url))
            }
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
                pageBackground: webView.underPageBackgroundColor,
                loadError: loadError
            ))
        }

        /// 못 연 페이지(없으면 처음 화면)를 다시 연다
        func retry() {
            guard let webView else { return }
            if let target = failedURL ?? webView.url ?? homeURL {
                webView.load(URLRequest(url: target))
            }
        }

        private func setLoadError(_ error: LoadError?, failedURL: URL?) {
            loadError = error
            self.failedURL = error == nil ? nil : failedURL
            reportState()
        }

        /// 오래 묵은 화면을 새로 고친다. 공유 · 일정 · 사파리 창 등이 떠 있거나 로딩 중 · 우리 사이트 밖이면 그대로 둔다
        func refreshIfIdle() {
            guard let webView, !webView.isLoading,
                  webView.window?.rootViewController?.presentedViewController == nil else { return }
            if loadError != nil {
                retry()
                return
            }
            guard let host = webView.url?.host?.lowercased(), AppConfig.appHosts.contains(host) else { return }
            webView.reload()
        }

        // MARK: - 홈 화면 빠른 메뉴 (QuickActions.swift)

        func connectQuickActions() {
            QuickActionCenter.shared.perform = { [weak self] action in
                self?.runQuickAction(action)
            }
        }

        private func runQuickAction(_ action: QuickAction) {
            guard let webView, let homeURL else { return }
            // 떠 있는 공유 · 사파리 창 등은 닫고 웹 화면으로
            webView.window?.rootViewController?.presentedViewController?.dismiss(animated: false)

            guard let tab = action.webTab else {
                webView.load(URLRequest(url: homeURL.appending(path: "mypage.html")))
                return
            }
            if webView.url == nil || (webView.isLoading && isFirstPage(webView.url)) {
                // 첫 화면을 여는 중 (꺼져 있다 켜짐) → 다 그려지면 누름
                pendingTab = tab
            } else if isFirstPage(webView.url) && loadError == nil {
                webView.evaluateJavaScript(QuickAction.clickTabScript(tab))
            } else {
                // 마이페이지 · 오류 화면 등 → 첫 화면을 열고 누름
                pendingTab = tab
                webView.load(URLRequest(url: homeURL))
            }
        }

        /// 아래 탭이 있는 웹 첫 화면인가 (/ · /events/번호)
        private func isFirstPage(_ url: URL?) -> Bool {
            guard let url, let host = url.host?.lowercased(), AppConfig.appHosts.contains(host) else { return false }
            let path = url.path
            return path.isEmpty || path == "/" || path == "/index.html" || path.hasPrefix("/events/")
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
            if isMainFrame { lastMainFrameMethod = navigationAction.request.httpMethod ?? "GET" }
            let action = LinkRouter.action(for: url, isMainFrame: isMainFrame)
            if action == .allow {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
                perform(action, from: webView)
            }
        }

        /// 마지막 화면 이동의 HTTP 방식 (5xx 화면은 GET 일 때만)
        private var lastMainFrameMethod = "GET"
        /// .ics 받기: 전체 15초 제한 (조금씩 흘려 보내는 서버에도 로딩 표시가 끝나게)
        private static let calendarSession: URLSession = {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 15
            config.timeoutIntervalForResource = 15
            return URLSession(configuration: config)
        }()

        /// 우리 사이트가 서버 오류(5xx)를 돌려주면 웹 오류 문서 대신 앱의 "다시 시도" 화면
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void
        ) {
            // GET 만: 폼 전송(POST) 오류는 웹 화면 그대로 (다시 시도가 GET 으로 바뀌면 안 되므로)
            if navigationResponse.isForMainFrame,
               lastMainFrameMethod.uppercased() == "GET",
               let response = navigationResponse.response as? HTTPURLResponse,
               let kind = LoadError.from(httpStatus: response.statusCode, url: response.url) {
                decisionHandler(.cancel) // 취소 → didFailProvisionalNavigation(102) 는 무시됨
                endRefreshing()
                setLoadError(kind, failedURL: response.url)
                return
            }
            decisionHandler(.allow)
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
            case .openAppLink(let url):
                // 지도 앱 · 카카오톡이 있으면 앱으로(유니버설 링크), 없으면 앱 안 사파리
                UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { [weak self, weak webView] opened in
                    guard !opened, let self, let webView else { return }
                    self.openInAppBrowser(url, from: webView)
                }
            case .openInAppBrowser(let url):
                openInAppBrowser(url, from: webView)
            case .addToCalendar(let url):
                addToCalendar(url, from: webView)
            case .googleSignIn(let url):
                signInWithGoogle(url, from: webView)
            case .googleLinkUnsupported:
                showAlert(message: "앱에서는 구글 계정 연동을 할 수 없어요. 사파리에서 suwonbible.com 에 로그인해 연동해 주세요.", from: webView) {}
            }
        }

        private func signInWithGoogle(_ loginURL: URL, from webView: WKWebView) {
            googleSignIn.start(loginURL: loginURL, from: webView.window) { [weak self, weak webView] outcome in
                guard let self, let webView else { return }
                switch outcome {
                case .exchange(let url):
                    // 토큰 교환 → 서버가 세션을 주고 첫 화면으로 보냄. 앱 표시 헤더는 서버가 요구함(다른 사이트 링크로는 못 붙임)
                    var request = URLRequest(url: url)
                    request.setValue("ios", forHTTPHeaderField: "X-Suwon-App")
                    webView.load(request)
                case .cancelled:
                    break
                case .failed:
                    self.showAlert(message: "구글 로그인에 실패했어요. 잠시 뒤 다시 시도해 주세요.", from: webView) {}
                }
            }
        }

        private func openInAppBrowser(_ url: URL, from webView: WKWebView) {
            guard let presenter = webView.topPresenter else { return }
            let safari = SFSafariViewController(url: url)
            presenter.present(safari, animated: true)
        }

        private func addToCalendar(_ url: URL, from webView: WKWebView) {
            guard calendarSpinner == nil else { return } // 받는 중 연타
            showCalendarSpinner(on: webView)
            Task { @MainActor [weak self, weak webView] in
                defer { self?.hideCalendarSpinner() }
                guard let webView else { return }
                var request = URLRequest(url: url, timeoutInterval: 15)
                let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
                HTTPCookie.requestHeaderFields(with: cookies.filter { url.host?.hasSuffix($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) ?? false })
                    .forEach { request.setValue($1, forHTTPHeaderField: $0) }
                do {
                    let (data, _) = try await Self.calendarSession.data(for: request)
                    guard let text = String(data: data, encoding: .utf8),
                          let event = ICSParser.parseFirstEvent(text) else {
                        throw URLError(.cannotParseResponse)
                    }
                    self?.hideCalendarSpinner()
                    if let presenter = webView.topPresenter {
                        CalendarImporter.shared.present(event, from: presenter)
                    }
                } catch {
                    self?.hideCalendarSpinner()
                    self?.showAlert(message: "일정을 불러오지 못했어요. 잠시 뒤 다시 시도해 주세요.", from: webView) {}
                }
            }
        }

        private func showCalendarSpinner(on webView: WKWebView) {
            let spinner = UIActivityIndicatorView(style: .large)
            spinner.color = .white
            spinner.backgroundColor = UIColor.black.withAlphaComponent(0.55)
            spinner.layer.cornerRadius = 14
            spinner.accessibilityLabel = "일정 불러오는 중"
            spinner.translatesAutoresizingMaskIntoConstraints = false
            webView.addSubview(spinner)
            NSLayoutConstraint.activate([
                spinner.centerXAnchor.constraint(equalTo: webView.centerXAnchor),
                spinner.centerYAnchor.constraint(equalTo: webView.centerYAnchor),
                spinner.widthAnchor.constraint(equalToConstant: 88),
                spinner.heightAnchor.constraint(equalToConstant: 88),
            ])
            spinner.startAnimating()
            UIAccessibility.post(notification: .announcement, argument: "일정 불러오는 중")
            calendarSpinner = spinner
        }

        private func hideCalendarSpinner() {
            calendarSpinner?.removeFromSuperview()
            calendarSpinner = nil
        }

        // MARK: - 로딩 끝

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            // 새 페이지가 그려지기 시작하면 오류 화면을 걷는다
            if loadError != nil { setLoadError(nil, failedURL: nil) }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            endRefreshing()
            if let tab = pendingTab {
                pendingTab = nil
                if isFirstPage(webView.url) {
                    webView.evaluateJavaScript(QuickAction.clickTabScript(tab))
                }
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            endRefreshing()
            // 이미 그려진 페이지의 나머지 로딩 실패 — 화면은 남아 있으니 오류 화면을 띄우지 않는다
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            endRefreshing()
            guard let kind = LoadError.from(error) else { return }
            let failingURL = (error as NSError).userInfo[NSURLErrorFailingURLErrorKey] as? URL
            setLoadError(kind, failedURL: failingURL ?? webView.url)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            // 메모리 부족 등으로 웹 화면 프로세스가 죽으면 흰 화면만 남는다 → 같은 주소를 다시 연다
            webView.reload()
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


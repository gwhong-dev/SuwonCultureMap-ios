//
//  SuwonWebView.swift
//  SuwonCultureMap
//
//  WKWebView 를 SwiftUI 에서 쓰기 위한 감싸개.
//  SwiftUI 기본 WebView 는 당겨서 새로 고침(.refreshable)을 지원하지 않아 UIKit 으로 직접 만든다.
//  - 화면 왼쪽 끝에서 밀면 뒤로 가기, 오른쪽 끝에서 밀면 앞으로 가기
//  - 위에서 아래로 당기면 새로 고침
//

import SwiftUI
import WebKit

struct SuwonWebView: UIViewRepresentable {
    let url: URL
    /// 로딩 진행률(0~1)과 로딩 중 여부를 화면에 알려 준다
    var onProgress: (Double, Bool) -> Void = { _, _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(onProgress: onProgress)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = context.coordinator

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
        context.coordinator.onProgress = onProgress
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var onProgress: (Double, Bool) -> Void
        private weak var webView: WKWebView?
        private var observations: [NSKeyValueObservation] = []

        init(onProgress: @escaping (Double, Bool) -> Void) {
            self.onProgress = onProgress
        }

        func attach(to webView: WKWebView) {
            self.webView = webView
            observations = [
                webView.observe(\.estimatedProgress) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.reportProgress() }
                },
                webView.observe(\.isLoading) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.reportProgress() }
                },
            ]
        }

        private func reportProgress() {
            guard let webView else { return }
            onProgress(webView.estimatedProgress, webView.isLoading)
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            webView?.reload()
        }

        private func endRefreshing() {
            webView?.scrollView.refreshControl?.endRefreshing()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            endRefreshing()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            endRefreshing()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            endRefreshing()
        }
    }
}

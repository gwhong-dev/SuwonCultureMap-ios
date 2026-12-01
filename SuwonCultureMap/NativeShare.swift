//
//  NativeShare.swift
//  SuwonCultureMap
//
//  웹의 navigator.share() → iOS 기본 공유 창 (메시지 · 카카오톡 · 인스타그램 · 메모 등 설치된 앱 모두).
//  웹뷰에 navigator.share 가 없거나 막혀 있어도 늘 같은 iOS 공유 창이 뜨도록 앱이 직접 채워 넣는다.
//  웹 쪽은 "navigator.share 가 있으면 '다른 앱으로 공유' 버튼을 보인다" 만 알면 된다.
//

import UIKit
import WebKit

enum NativeShare {
    /// 웹 → 앱 메시지 이름
    static let handlerName = "suwonShare"

    /// 문서 시작 때 심는 스크립트: navigator.share / canShare 를 앱 공유 창으로 바꾼다.
    /// 웹 표준과 같게 — 성공하면 resolve, 사용자가 닫으면 AbortError 로 reject.
    static let userScript = WKUserScript(
        source: """
        (function () {
          var handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.\(handlerName);
          if (!handler) return;
          function toPayload(data) {
            data = data || {};
            var url = data.url ? new URL(String(data.url), location.href).href : "";
            return { title: data.title ? String(data.title) : "", text: data.text ? String(data.text) : "", url: url };
          }
          var share = function (data) {
            var payload;
            try { payload = toPayload(data); } catch (e) { return Promise.reject(new TypeError("잘못된 공유 주소")); }
            if (!payload.title && !payload.text && !payload.url) return Promise.reject(new TypeError("공유할 내용이 없음"));
            return handler.postMessage(payload).then(
              function (result) {
                if (result !== "shared") throw new DOMException("공유 취소", "AbortError");
              },
              function (err) {
                var name = (err && err.message) || "AbortError"; // 앱이 돌려준 오류 이름 (NotAllowedError 등)
                throw new DOMException("공유 실패: " + name, name === "TypeError" ? "DataError" : name);
              }
            );
          };
          var canShare = function (data) {
            if (data && data.files && data.files.length) return false; // 파일 공유는 아직 지원 안 함
            try { var p = toPayload(data); return !!(p.title || p.text || p.url); } catch (e) { return false; }
          };
          try {
            Object.defineProperty(Navigator.prototype, "share", { value: share, configurable: true, writable: true });
            Object.defineProperty(Navigator.prototype, "canShare", { value: canShare, configurable: true, writable: true });
          } catch (e) {}
        })();
        """,
        injectionTime: .atDocumentStart,
        forMainFrameOnly: true
    )

    /// 공유 창에 넣을 항목 — 웹이 보낸 값
    struct Payload: Equatable {
        var title: String
        var text: String
        var url: URL?

        init?(_ body: Any) {
            guard let dict = body as? [String: Any] else { return nil }
            title = (dict["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            text = (dict["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            // http(s) 주소만 공유 (javascript: · file: 같은 주소는 버림)
            if let raw = dict["url"] as? String, let parsed = URL(string: raw),
               let scheme = parsed.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                url = parsed
            } else {
                url = nil
            }
            if title.isEmpty && text.isEmpty && url == nil { return nil }
        }

        /// 공유 창 항목: 글(제목 + 설명 한 덩어리) + 주소. 주소는 따로 넣어야 메시지 · 카카오톡이 미리보기를 만든다
        var activityItems: [Any] {
            var items: [Any] = []
            let message = [title, text].filter { !$0.isEmpty }.joined(separator: "\n")
            if !message.isEmpty { items.append(message) }
            if let url { items.append(url) }
            return items
        }
    }
}

/// 웹뷰가 강하게 붙잡지 않도록 따로 둔 메시지 받는 곳 (userContentController 는 핸들러를 강하게 잡음)
final class NativeShareHandler: NSObject, WKScriptMessageHandlerWithReply {
    weak var webView: WKWebView?
    /// 공유 창이 떠 있는 동안 두 번째 요청은 거절 (버튼 연타)
    private var isPresenting = false

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) async -> (Any?, String?) {
        // 우리 사이트 화면에서 온 것만 받는다
        guard message.frameInfo.isMainFrame,
              let host = message.frameInfo.request.url?.host?.lowercased(),
              AppConfig.appHosts.contains(host) else {
            return (nil, "NotAllowedError")
        }
        guard let payload = NativeShare.Payload(message.body) else { return (nil, "TypeError") }
        // 다른 창이 닫히는 중이면 present 가 조용히 실패해 영영 답이 없으므로 미리 거절
        guard !isPresenting, let webView, let presenter = webView.topPresenter,
              presenter.presentedViewController == nil, presenter.viewIfLoaded?.window != nil else {
            return (nil, "InvalidStateError")
        }
        isPresenting = true
        defer { isPresenting = false }

        let completed: Bool = await withCheckedContinuation { continuation in
            let sheet = UIActivityViewController(activityItems: payload.activityItems, applicationActivities: nil)
            sheet.completionWithItemsHandler = { _, completed, _, _ in
                continuation.resume(returning: completed)
            }
            // 아이패드는 팝오버라 기준 위치가 필요하다 → 화면 가운데 아래
            if let popover = sheet.popoverPresentationController {
                popover.sourceView = webView
                popover.sourceRect = CGRect(x: webView.bounds.midX, y: webView.bounds.maxY - 80, width: 1, height: 1)
                popover.permittedArrowDirections = []
            }
            presenter.present(sheet, animated: true)
        }
        return (completed ? "shared" : "cancelled", nil)
    }
}

extension UIView {
    /// 지금 맨 위에 떠 있는 화면 (알림창 · 사파리 창 · 공유 창을 띄울 곳)
    var topPresenter: UIViewController? {
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }
}

//
//  EventAlert.swift
//  SuwonCultureMap
//
//  행사 알림: 웹 상세 화면의 [🔔 알림] → JS 브리지(suwonAlert) → iOS 로컬 알림(UNUserNotificationCenter).
//  웹은 window.webkit.messageHandlers.suwonAlert 가 있을 때만(=앱 안) 알림 단추를 보인다. 사파리 · 웹에선 숨김.
//
//  웹 → 앱 메시지 (답은 Promise 로 돌아감):
//    { action: "list" }                                  → [{ eventId, fireAt(ms) }]  지금 걸려 있는 행사 알림
//    { action: "schedule", eventId, title, body, fireAt(ms), url } → "scheduled"
//        오류: 알림 권한 거절 = "NotAllowedError", 지난 시각 = "InvalidStateError", 잘못된 값 = "TypeError"
//    { action: "cancel", eventId }                       → "cancelled"
//  행사 하나에 알림 하나 (id = "event-번호"). 다시 걸면 바꿈.
//  알림을 누르면 그 행사 주소(/events/번호)를 웹뷰에서 연다.
//

import UIKit
import UserNotifications
import WebKit

enum EventAlert {
    /// 웹 → 앱 메시지 이름
    static let handlerName = "suwonAlert"
    static let idPrefix = "event-"

    static func identifier(for eventId: Int) -> String { "\(idPrefix)\(eventId)" }

    static func eventId(from identifier: String) -> Int? {
        guard identifier.hasPrefix(idPrefix) else { return nil }
        return Int(identifier.dropFirst(idPrefix.count))
    }

    /// 웹이 보낸 알림 하나
    struct Request: Equatable {
        var eventId: Int
        var title: String
        var body: String
        var fireAt: Date
        var url: URL?

        init?(_ dict: [String: Any]) {
            guard let id = (dict["eventId"] as? NSNumber)?.intValue, id > 0,
                  let ms = (dict["fireAt"] as? NSNumber)?.doubleValue, ms > 0 else { return nil }
            let title = (dict["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return nil }
            eventId = id
            self.title = String(title.prefix(200))
            body = String((dict["body"] as? String ?? "").prefix(500))
            fireAt = Date(timeIntervalSince1970: ms / 1000)
            // 우리 사이트 주소만 (누르면 웹뷰에서 엶)
            if let raw = dict["url"] as? String, let parsed = URL(string: raw),
               parsed.scheme?.lowercased() == "https",
               let host = parsed.host?.lowercased(), AppConfig.appHosts.contains(host) {
                url = parsed
            } else {
                url = nil
            }
        }
    }
}

/// 알림을 누르면 열 주소를 웹뷰에 넘기는 곳 (앱이 꺼져 있다 알림으로 켜지면 웹뷰가 생길 때까지 들고 있음)
@MainActor
final class EventAlertCenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = EventAlertCenter()

    /// 웹뷰가 붙으면 설정됨
    var open: ((URL) -> Void)? {
        didSet {
            if let open, let pendingURL {
                self.pendingURL = nil
                open(pendingURL)
            }
        }
    }
    private var pendingURL: URL?

    /// 앱 시작 때 1회
    func install() {
        UNUserNotificationCenter.current().delegate = self
    }

    // 앱을 보고 있을 때도 배너로 보여 줌
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard let raw = response.notification.request.content.userInfo["url"] as? String,
              let url = URL(string: raw) else { return }
        await MainActor.run {
            if let open = self.open {
                open(url)
            } else {
                self.pendingURL = url
            }
        }
    }
}

/// 웹뷰가 강하게 붙잡지 않도록 따로 둔 메시지 받는 곳
final class EventAlertHandler: NSObject, WKScriptMessageHandlerWithReply {
    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) async -> (Any?, String?) {
        // 우리 사이트 화면에서 온 것만
        guard message.frameInfo.isMainFrame,
              let host = message.frameInfo.request.url?.host?.lowercased(),
              AppConfig.appHosts.contains(host) else {
            return (nil, "NotAllowedError")
        }
        guard let dict = message.body as? [String: Any], let action = dict["action"] as? String else {
            return (nil, "TypeError")
        }
        let center = UNUserNotificationCenter.current()

        switch action {
        case "list":
            let pending = await center.pendingNotificationRequests()
            let items: [[String: Any]] = pending.compactMap { request in
                guard let id = EventAlert.eventId(from: request.identifier),
                      let trigger = request.trigger as? UNCalendarNotificationTrigger,
                      let date = trigger.nextTriggerDate() else { return nil }
                return ["eventId": id, "fireAt": (date.timeIntervalSince1970 * 1000).rounded()]
            }
            return (items, nil)

        case "schedule":
            guard let request = EventAlert.Request(dict) else { return (nil, "TypeError") }
            guard request.fireAt > Date().addingTimeInterval(30) else { return (nil, "InvalidStateError") }
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return (nil, "NotAllowedError") }

            let content = UNMutableNotificationContent()
            content.title = request.title
            content.body = request.body
            content.sound = .default
            if let url = request.url { content.userInfo = ["url": url.absoluteString] }
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: request.fireAt)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let notification = UNNotificationRequest(
                identifier: EventAlert.identifier(for: request.eventId), content: content, trigger: trigger
            )
            do {
                try await center.add(notification) // 같은 id 면 바꿈
                return ("scheduled", nil)
            } catch {
                return (nil, "UnknownError")
            }

        case "cancel":
            guard let id = (dict["eventId"] as? NSNumber)?.intValue, id > 0 else { return (nil, "TypeError") }
            center.removePendingNotificationRequests(withIdentifiers: [EventAlert.identifier(for: id)])
            return ("cancelled", nil)

        default:
            return (nil, "TypeError")
        }
    }
}

//
//  QuickActions.swift
//  SuwonCultureMap
//
//  홈 화면 빠른 메뉴: 앱 아이콘을 길게 누르면 [지도] [찜] [마이페이지].
//  메뉴 항목은 Config/Info.plist 의 UIApplicationShortcutItems (type = QuickAction 값).
//  - 지도 · 찜: 웹 첫 화면의 아래 탭 단추(#tabBar .tab-item[data-tab=…])를 누른다. 다른 화면이면 첫 화면을 열고 다 그려지면 누름
//  - 마이페이지: /mypage.html 을 연다
//  앱이 꺼져 있다 메뉴로 켜지면 웹뷰가 생길 때까지 들고 있다가 넘긴다 (EventAlertCenter 와 같은 방식)
//

import UIKit

enum QuickAction: String {
    case map
    case fav
    case my

    /// 웹 첫 화면의 아래 탭 이름 (마이페이지는 탭이 아니라 페이지)
    var webTab: String? {
        switch self {
        case .map: "map"
        case .fav: "fav"
        case .my: nil
        }
    }

    /// 탭 단추를 누르는 스크립트
    static func clickTabScript(_ tab: String) -> String {
        "document.querySelector('#tabBar .tab-item[data-tab=\"\(tab)\"]')?.click();"
    }
}

/// 빠른 메뉴를 웹뷰에 넘기는 곳
final class QuickActionCenter {
    static let shared = QuickActionCenter()

    /// 웹뷰가 붙으면 설정됨
    var perform: ((QuickAction) -> Void)? {
        didSet {
            if let perform, let pending {
                self.pending = nil
                perform(pending)
            }
        }
    }
    private var pending: QuickAction?

    @discardableResult
    func handle(_ item: UIApplicationShortcutItem) -> Bool {
        guard let action = QuickAction(rawValue: item.type) else { return false }
        if let perform {
            perform(action)
        } else {
            pending = action
        }
        return true
    }
}

/// SwiftUI 앱에서 빠른 메뉴를 받으려면 장면(scene) 대리자가 필요하다
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        // 앱이 꺼져 있다 빠른 메뉴로 켜짐
        if let item = options.shortcutItem {
            QuickActionCenter.shared.handle(item)
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = QuickActionSceneDelegate.self
        return configuration
    }
}

final class QuickActionSceneDelegate: NSObject, UIWindowSceneDelegate {
    // 앱이 떠 있을 때 빠른 메뉴를 고름
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(QuickActionCenter.shared.handle(shortcutItem))
    }
}

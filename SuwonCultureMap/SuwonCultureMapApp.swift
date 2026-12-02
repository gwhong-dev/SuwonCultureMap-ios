//
//  SuwonCultureMapApp.swift
//  SuwonCultureMap
//
//  Created by 홍경우 on 12/1/26.
//

import SwiftUI

@main
struct SuwonCultureMapApp: App {
    /// 홈 화면 빠른 메뉴 받기 (QuickActions.swift)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // 행사 알림을 눌렀을 때 · 앱을 보고 있을 때 알림 처리 (EventAlert.swift)
        EventAlertCenter.shared.install()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

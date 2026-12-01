//
//  LinkRouter.swift
//  SuwonCultureMap
//
//  웹뷰가 어떤 주소로 가려고 할 때 "앱 안에서 열지 / 다른 앱으로 넘길지" 를 정한다.
//

import Foundation

enum LinkAction: Equatable {
    /// 웹뷰 안에서 그대로 연다
    case allow
    /// 캘린더 파일(.ics) → iOS "일정 추가" 화면
    case addToCalendar(URL)
    /// 지도 앱 (카카오맵 · 네이버 지도 · 구글 지도 앱이 있으면 그 앱, 없으면 앱 안 사파리)
    case openMap(URL)
    /// 다른 사이트 → 앱 안 사파리 창 (닫으면 바로 앱으로 돌아옴)
    case openInAppBrowser(URL)
    /// 앱 주소(kakaomap:// · kakaolink:// · tel: · mailto: 등) → 그 앱
    case openExternalApp(URL)
}

enum LinkRouter {
    /// - isMainFrame: 화면 전체가 바뀌는 이동인지 (지도 SDK · 영상 같은 페이지 속 작은 창이면 false)
    static func action(for url: URL, isMainFrame: Bool) -> LinkAction {
        let scheme = url.scheme?.lowercased() ?? ""

        // 웹 안의 내부 주소(about:blank, data:, blob:)는 그대로
        if ["about", "data", "blob", "javascript"].contains(scheme) { return .allow }

        guard scheme == "http" || scheme == "https" else {
            return .openExternalApp(url)
        }

        let host = url.host?.lowercased() ?? ""

        if AppConfig.appHosts.contains(host) {
            if url.path.lowercased().hasSuffix(".ics") { return .addToCalendar(url) }
            return .allow
        }

        // 페이지 속 작은 창(카카오 지도 SDK · 공유 SDK 등)은 막지 않는다
        if !isMainFrame { return .allow }

        if AppConfig.loginHosts.contains(host) { return .allow }

        if isMapURL(url) { return .openMap(url) }

        return .openInAppBrowser(url)
    }

    static func isMapURL(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        if AppConfig.mapHosts.contains(host) { return true }
        // www.google.com/maps/...
        if host.hasSuffix("google.com") && url.path.hasPrefix("/maps") { return true }
        return false
    }
}

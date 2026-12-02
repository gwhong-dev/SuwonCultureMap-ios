import Foundation

enum AppConfig {
    /// 앱이 처음 여는 수원문화지도 웹 주소
    static let homeURL: URL = {
        #if DEBUG
        // 개발용: 실행 인자 -SuwonHomeURL <주소> 로 바꿔 열기 (예: 오프라인 화면 점검에 https://localhost:9)
        if let override = UserDefaults.standard.string(forKey: "SuwonHomeURL"),
           let url = URL(string: override) {
            return url
        }
        #endif
        return URL(string: "https://suwonbible.com")!
    }()

    /// 앱 안(웹뷰)에서 그대로 여는 우리 사이트 주소
    static let appHosts: Set<String> = {
        var hosts: Set<String> = ["suwonbible.com", "www.suwonbible.com"]
        if let host = homeURL.host?.lowercased() { hosts.insert(host) }
        return hosts
    }()

    /// 소셜 로그인 화면 — 웹뷰 안에서 그대로 진행 (로그인 뒤 우리 사이트로 돌아와야 해서)
    static let loginHosts: Set<String> = [
        "kauth.kakao.com", "accounts.kakao.com", "logins.daum.net",
        "nid.naver.com",
        "accounts.google.com",
    ]

    /// 지도 앱 주소 — 설치돼 있으면 그 앱으로, 없으면 앱 안 사파리 창으로
    static let mapHosts: Set<String> = [
        "map.kakao.com", "m.map.kakao.com", "place.map.kakao.com",
        "map.naver.com", "m.map.naver.com", "naver.me",
        "maps.google.com", "maps.app.goo.gl",
        "maps.apple.com",
    ]

    /// 앱을 여는 유니버설 링크 — 카카오 SDK 가 iOS 에서 카카오톡 공유 · 실행을 이 주소로 연다.
    /// 앱 안 사파리 창은 유니버설 링크로 앱을 못 열어 "카카오톡 설치" 화면이 뜨므로 앱으로 바로 넘긴다
    static let appLinkHosts: Set<String> = [
        "talk-apps.kakao.com",
    ]
}

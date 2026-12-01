import Foundation

enum AppConfig {
    /// 앱이 처음 여는 수원문화지도 웹 주소
    static let homeURL = URL(string: "https://suwonbible.com")!

    /// 앱 안(웹뷰)에서 그대로 여는 우리 사이트 주소
    static let appHosts: Set<String> = ["suwonbible.com", "www.suwonbible.com"]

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
}

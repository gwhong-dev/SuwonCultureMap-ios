//
//  GoogleSignIn.swift
//  SuwonCultureMap
//
//  구글 로그인: 구글은 웹뷰 안 로그인을 막는다(disallowed_useragent).
//  그래서 iOS 로그인 창(ASWebAuthenticationSession)으로 구글에 다녀온다.
//
//  1. 앱이 verifier(무작위 값)를 만들고 challenge = SHA-256(verifier) 만 서버에 보낸다
//  2. 로그인 창: /api/auth/google/login?app=ios&challenge=… → 구글 → 서버가 suwonbible://auth?token=… 로 돌려줌
//  3. 로그인 창은 쿠키가 웹뷰와 따로라, 웹뷰에서 /api/auth/app-login?token=…&verifier=… 를 열어
//     웹뷰 쪽에 세션 + 로그인 유지 쿠키를 받는다 (토큰은 60초 · 1회용, verifier 없이는 못 씀)
//

import AuthenticationServices
import CryptoKit
import Security
import UIKit

final class GoogleSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let callbackScheme = "suwonbible"

    /// 진행 중인 로그인 창 (끝날 때까지 붙잡아 둠, 연타 방지)
    private var session: ASWebAuthenticationSession?
    private weak var anchor: UIWindow?

    enum Outcome {
        /// 웹뷰에서 열 주소 (토큰 교환)
        case exchange(URL)
        /// 사용자가 창을 닫음 — 아무것도 안 함
        case cancelled
        case failed
    }

    /// - loginURL: 웹이 가려던 /api/auth/google/login 주소 (우리 사이트 주소를 그대로 따름 — 디버그 주소 바꾸기 포함)
    func start(loginURL: URL, from window: UIWindow?, completion: @escaping @MainActor (Outcome) -> Void) {
        guard session == nil else { return }
        let verifier = Self.makeVerifier()
        guard var start = URLComponents(url: loginURL, resolvingAgainstBaseURL: false) else {
            return completion(.failed)
        }
        start.query = nil
        start.queryItems = [
            URLQueryItem(name: "app", value: "ios"),
            URLQueryItem(name: "challenge", value: Self.challenge(for: verifier)),
        ]
        guard let startURL = start.url else { return completion(.failed) }

        let session = ASWebAuthenticationSession(
            url: startURL,
            callback: .customScheme(Self.callbackScheme)
        ) { [weak self] callbackURL, error in
            Task { @MainActor in
                self?.session = nil
                completion(Self.outcome(callbackURL: callbackURL, error: error, loginURL: loginURL, verifier: verifier))
            }
        }
        // 사파리에 구글 로그인이 남아 있으면 비밀번호 없이 계정만 고르면 되도록 공유 쿠키 사용
        session.prefersEphemeralWebBrowserSession = false
        session.presentationContextProvider = self
        anchor = window
        self.session = session
        if !session.start() {
            self.session = nil
            completion(.failed)
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        anchor ?? ASPresentationAnchor()
    }

    private static func outcome(callbackURL: URL?, error: Error?, loginURL: URL, verifier: String) -> Outcome {
        if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
            return .cancelled
        }
        guard let callbackURL,
              let items = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems else {
            return .failed
        }
        if items.first(where: { $0.name == "error" })?.value == "cancelled" { return .cancelled }
        guard let token = items.first(where: { $0.name == "token" })?.value, !token.isEmpty,
              var exchange = URLComponents(url: loginURL, resolvingAgainstBaseURL: false) else {
            return .failed
        }
        exchange.path = "/api/auth/app-login"
        exchange.query = nil
        exchange.queryItems = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "verifier", value: verifier),
        ]
        return exchange.url.map(Outcome.exchange) ?? .failed
    }

    // MARK: - verifier · challenge (서버 AppLoginTicketService 와 같은 계산)

    static func makeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64url(Data(bytes))
    }

    static func challenge(for verifier: String) -> String {
        base64url(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    private static func base64url(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

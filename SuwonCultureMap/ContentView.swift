//
//  ContentView.swift
//  SuwonCultureMap
//
//  수원문화지도 웹(suwonbible.com)을 앱 안에서 띄우는 화면 (A 방식)
//

import SwiftUI

struct ContentView: View {
    @State private var web = WebState()
    @State private var network = NetworkMonitor()
    @State private var retryToken = 0
    @State private var staleRefreshToken = 0
    @State private var backgroundedAt: Date?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 이만큼 넘게 백그라운드에 있다 돌아오면 행사 정보를 새로 받으려고 조용히 새로 고침
    private static let staleAfter: TimeInterval = 30 * 60

    var body: some View {
        SuwonWebView(url: AppConfig.homeURL, retryToken: retryToken, staleRefreshToken: staleRefreshToken,
                     pageZoom: dynamicTypeSize.webPageZoom) { web = $0 }
            .overlay(alignment: .top) {
                if web.isLoading && web.loadError == nil {
                    ProgressView(value: web.progress)
                        .progressViewStyle(.linear)
                }
            }
            .overlay {
                if let error = web.loadError {
                    LoadErrorView(error: error, isRetrying: web.isLoading) {
                        retryToken += 1
                    }
                    .transition(.opacity)
                }
            }
            .animation(.default, value: web.loadError)
            // 오프라인 화면이 떠 있을 때 인터넷이 돌아오면 자동으로 다시 연다
            .onChange(of: network.isConnected) { _, connected in
                if connected && web.loadError == .offline {
                    retryToken += 1
                }
            }
            // 오래(30분+) 백그라운드에 있다 돌아오면 새로 고침 — 어제 화면이 그대로 남아 있지 않게
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .background:
                    backgroundedAt = Date()
                case .active:
                    if let since = backgroundedAt, Date().timeIntervalSince(since) > Self.staleAfter {
                        staleRefreshToken += 1
                    }
                    backgroundedAt = nil
                default:
                    break
                }
            }
            // 일정 추가 화면(EventKit)을 미리 데워 처음 열 때의 빈 화면을 줄인다
            .task { CalendarImporter.shared.warmUp() }
            // 상태 표시줄 뒤를 웹 바탕색으로 (웹에서 다크 모드를 골라도 맞춰짐)
            .background {
                Color(uiColor: web.loadError == nil ? (web.pageBackground ?? .systemBackground) : .systemBackground)
                    .ignoresSafeArea()
            }
    }
}

#Preview {
    ContentView()
}

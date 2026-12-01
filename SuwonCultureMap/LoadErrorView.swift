//
//  LoadErrorView.swift
//  SuwonCultureMap
//
//  페이지를 못 열었을 때 웹뷰 위에 덮는 화면 (흰 화면 · 웹킷 기본 오류 대신).
//

import SwiftUI

struct LoadErrorView: View {
    let error: LoadError
    /// 다시 여는 중 (버튼 대신 진행 표시)
    let isRetrying: Bool
    let onRetry: () -> Void

    private var symbol: String {
        error == .offline ? "wifi.slash" : "exclamationmark.triangle"
    }

    private var title: String {
        error == .offline ? "인터넷에 연결되어 있지 않아요" : "수원문화지도를 열 수 없어요"
    }

    private var message: String {
        switch error {
        case .offline: "Wi-Fi 나 모바일 데이터를 켜면\n자동으로 다시 열어요."
        case .server: "서버를 점검하는 중일 수 있어요.\n잠시 뒤 다시 시도해 주세요."
        case .other: "잠시 뒤 다시 시도해 주세요."
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Group {
                if isRetrying {
                    ProgressView()
                        .accessibilityLabel("다시 여는 중")
                } else {
                    Button("다시 시도", action: onRetry)
                        .buttonStyle(.borderedProminent)
                        .tint(Color("AccentColor"))
                }
            }
            .frame(minHeight: 44)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
        .accessibilityElement(children: .contain)
    }
}

#Preview("오프라인") {
    LoadErrorView(error: .offline, isRetrying: false) {}
}

#Preview("서버 오류") {
    LoadErrorView(error: .server(status: 503), isRetrying: false) {}
}

#Preview("그 밖") {
    LoadErrorView(error: .other(code: -1202), isRetrying: false) {}
}

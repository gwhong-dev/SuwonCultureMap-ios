//
//  ContentView.swift
//  SuwonCultureMap
//
//  수원문화지도 웹(suwonbible.com)을 앱 안에서 띄우는 화면 (A 방식)
//

import SwiftUI

struct ContentView: View {
    @State private var web = WebState()

    var body: some View {
        SuwonWebView(url: AppConfig.homeURL) { web = $0 }
            .overlay(alignment: .top) {
                if web.isLoading {
                    ProgressView(value: web.progress)
                        .progressViewStyle(.linear)
                }
            }
            // 상태 표시줄 뒤를 웹 바탕색으로 (웹에서 다크 모드를 골라도 맞춰짐)
            .background {
                Color(uiColor: web.pageBackground ?? .systemBackground)
                    .ignoresSafeArea()
            }
    }
}

#Preview {
    ContentView()
}

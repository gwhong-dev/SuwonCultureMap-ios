//
//  ContentView.swift
//  SuwonCultureMap
//
//  수원문화지도 웹(suwonbible.com)을 앱 안에서 띄우는 화면 (A 방식)
//

import SwiftUI
import WebKit

struct ContentView: View {
    @State private var page = WebPage()

    var body: some View {
        WebView(page)
            .overlay(alignment: .top) {
                if page.isLoading {
                    ProgressView(value: page.estimatedProgress)
                        .progressViewStyle(.linear)
                }
            }
            .onAppear {
                if page.url == nil {
                    page.load(URLRequest(url: AppConfig.homeURL))
                }
            }
    }
}

#Preview {
    ContentView()
}

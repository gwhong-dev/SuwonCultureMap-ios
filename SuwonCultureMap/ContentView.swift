//
//  ContentView.swift
//  SuwonCultureMap
//
//  수원문화지도 웹(suwonbible.com)을 앱 안에서 띄우는 화면 (A 방식)
//

import SwiftUI

struct ContentView: View {
    @State private var progress = 0.0
    @State private var isLoading = false

    var body: some View {
        SuwonWebView(url: AppConfig.homeURL) { progress, isLoading in
            self.progress = progress
            self.isLoading = isLoading
        }
        .overlay(alignment: .top) {
            if isLoading {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
            }
        }
    }
}

#Preview {
    ContentView()
}

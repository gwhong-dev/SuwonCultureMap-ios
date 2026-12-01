# 작업 기록

| 날짜 | 작업 | 문제 | 해결 | 결과 | 비고 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-01 | Xcode 프로젝트 생성 · 저장소 첫 커밋 | 프로젝트가 ~/수원바이블에 생김, push가 이메일 비공개로 거절 | ~/dev 저장소로 옮김, 이 저장소만 noreply 이메일 사용 | 시뮬레이터에서 Hello, world! 확인 | |
| 2026-12-01 | 프로젝트 셋팅 (통합문서 · 스킬 · 토큰 설정 · CLAUDE.md) | — | — | 셋팅 PR | |
| 2026-12-01 | WebView 화면 (suwonbible.com) | — | SwiftUI 기본 WebView/WebPage 사용 (iOS 27.2 대상이라 UIKit 래퍼 불필요) | 시뮬레이터에서 홈 · 지도 탭 열림 확인 | |
| 2026-12-02 | 뒤로 가기 스와이프 · 당겨서 새로 고침 | SwiftUI 기본 WebView 에 .refreshable 을 붙여도 새로 고침이 안 됨 (로그에 재로딩 없음) | WKWebView 감싸개로 교체: allowsBackForwardNavigationGestures + UIRefreshControl | 시뮬레이터에서 상세 → 왼쪽 끝 스와이프로 뒤로, 당기기로 재로딩 확인 | |

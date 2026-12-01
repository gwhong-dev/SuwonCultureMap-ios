# 현재 상태 · 다음 할 일

**현재 상태 (2026-12-02)**
- Xcode 프로젝트(SwiftUI) 생성, 시뮬레이터에서 Hello, world! 확인
- 셋팅 완료: 통합문서 · project-artifact-tree 스킬 · 토큰 설정 · CLAUDE.md
- WebView 화면: 앱이 suwonbible.com 을 띄움 (로딩 막대) — 머지됨
- 뒤로 가기 스와이프 · 당겨서 새로 고침: WKWebView 감싸개(SuwonWebView.swift)로 교체. SwiftUI 기본 WebView 는 .refreshable 이 안 먹음
- 링크 처리(LinkRouter): 우리 사이트=앱 안, 지도=지도 앱 또는 앱 안 사파리, 카카오톡 등 앱 주소=그 앱, 다른 사이트=앱 안 사파리. 캘린더(.ics)=iOS 일정 추가 화면. 웹 alert · confirm=iOS 알림창

**다음 할 일**
1. (웹) 지도 탭 겹친 마커 목록 보기
2. 인터넷 끊김 오류 화면
3. 앱 아이콘 · 첫 실행 화면
4. 구글 로그인을 iOS 로그인 창으로 처리
5. 아이폰 실기기 설치 (사용자: 케이블 · 개발자 모드)

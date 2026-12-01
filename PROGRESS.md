# 현재 상태 · 다음 할 일

**현재 상태 (2026-12-02)**
- Xcode 프로젝트(SwiftUI) 생성, 시뮬레이터에서 Hello, world! 확인
- 셋팅 완료: 통합문서 · project-artifact-tree 스킬 · 토큰 설정 · CLAUDE.md
- WebView 화면: 앱이 suwonbible.com 을 띄움 (로딩 막대) — 머지됨
- 뒤로 가기 스와이프 · 당겨서 새로 고침: WKWebView 감싸개(SuwonWebView.swift)로 교체. SwiftUI 기본 WebView 는 .refreshable 이 안 먹음
- 링크 처리(LinkRouter): 우리 사이트=앱 안, 지도=지도 앱 또는 앱 안 사파리, 카카오톡 등 앱 주소=그 앱, 다른 사이트=앱 안 사파리. 캘린더(.ics)=iOS 일정 추가 화면. 웹 alert · confirm=iOS 알림창
- 오프라인 · 연결 실패 화면(#5) + 인터넷 복구 시 자동 다시 열기(NWPathMonitor). 디버그 실행 인자 `-SuwonHomeURL` 로 다른 주소 시험
- 앱 아이콘 3종(밝게 · 어둡게 · 색조) · 시작 화면 · 홈 이름 "수원바이블"(#6). 다시 만들기 = scripts/icon
- (웹) 지도 겹친 마커 → 이 장소 행사 목록 바텀시트: 웹 PR gwhong-dev/SuwonCultureMap#281

**다음 할 일**
1. 구글 로그인을 iOS 로그인 창으로 처리 (L — 사용자 "머지" 승인 필요)
2. 아이폰 실기기 설치 (사용자: 케이블 · 개발자 모드) → 실기기 확인: 인터넷 복구 자동 다시 열기 · 웹 목록 끌어 닫기
3. 남은 단점 재검토(사용자와): 네이티브 공유 · 세션 쿠키 유지 · 카카오 로그인 앱 전환 · 캘린더 빈 화면 1~2초 · 5xx 화면 · 번역 확인

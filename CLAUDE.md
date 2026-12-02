# 수원문화지도 iOS

수원문화지도 웹(suwonbible.com)을 WKWebView로 감싼 iOS 앱 (A 방식). SwiftUI · Swift, Xcode 프로젝트 `SuwonCultureMap.xcodeproj`.

- 대답은 한글로.
- 웹 화면 자체(CSS · 노치 가림 safe-area-inset 등)는 웹 저장소 gwhong-dev/SuwonCultureMap 에서 고친다. 이 저장소는 앱 껍데기만.
- 완료 기준: 빌드 성공 + 머지. 시뮬레이터 화면 확인은 하지 않고 사용자가 실제로 써 보며 확인한다 (12/2, 웹 저장소 docs/decisions/2026-12-02-lean-workflow.md).
- 흐름: 사용자가 노션 '해야할일'에서 메모를 오려 채팅에 붙여넣고 "메모 처리해" → 묶어서 브랜치 → 빌드 → PR → 바로 머지(CI 없음) → 3줄 보고(한 일 · PR · 써 볼 것).
- 머지는 묻지 않고 Claude 가 한다. 검증 에이전트는 쓰지 않는다 (로그인 · 저장 데이터 삭제를 건드릴 때만 sonnet 으로 바뀐 줄만).
- 분기 세션 · 병렬 에이전트 · 워크플로는 사용자가 요청할 때만. 기본 모델 Sonnet, 어려운 일은 "opus로".

## 기록 (노션은 사용자가 붙여넣는다)
- Claude 는 노션을 MCP 로 읽거나 쓰지 않는다. 노션 페이지 '수원문화지도 iOS' > '해야할일' · '개발 기록' 은 사용자가 관리하고, 정리 · 보고서는 노션 AI 로 한다.
- 할 일 = 노션 '해야할일'. 사용자가 채팅에 붙여넣은 것만 처리한다. 끝난 줄은 세션 끝 보고에 적어 사용자가 지우게 한다.
- 완료 · 의도 = PR 본문만: 한 일 · 결정 과정(홍경우 요청 원문 → Claude 제안 → 홍경우가 바꾼 점과 이유 → 최종) · 남은 것. PROGRESS-LOG.md 에는 더 쓰지 않는다 (12/02 까지의 기록).
- 세션 끝에 '노션 개발 기록에 붙여넣을 텍스트' 블록 하나를 준다: `[MM/DD · 기능 · PR #번호] PR 한 줄씩 + PR 없이 이야기로만 정한 결정 과정 + 최종`. 결정이 날 때마다 따로 주지 않는다. 자동 요약 직전 · 15만 토큰 전에는 먼저 준다.
- 통합문서(Claude Docs) 는 12/02 로 갱신을 멈춘다. project-artifact-tree 스킬은 쓰지 않는다.
- PROGRESS.md 는 다음 세션에 넘길 메모용으로만.

## 토큰 규칙
- 대화 길이 상한 20만 토큰: .claude/settings.json 의 CLAUDE_CODE_AUTO_COMPACT_WINDOW 로 자동 요약. 다음 할 일은 요약 전에 PROGRESS.md 에, 결정은 노션 붙여넣기 텍스트로 먼저 준다
- 주제가 바뀌면 새 세션. 한 세션을 며칠씩 이어 쓰지 않는다. 메인 세션은 15만 토큰을 넘으면 하던 PR 끝에 새 세션으로 넘긴다
- 새 세션으로 넘길 때: start_session 을 context "fresh" 로 연다 (fork · hand_off 는 대화를 통째로 복사해서 컨텍스트가 안 줄어 쓰지 않는다). 브리프는 PROGRESS.md 내용. 연 직후 detach_session 으로 최상위로 떼어 낸다 (옛 세션이 깨어나 토큰을 쓰거나 함께 보관되지 않게). 80% 경고 훅(.claude/hooks/context-warn.sh)이 이 순서를 알려 준다
- 세션 시작 컨텍스트를 줄이려고 안 쓰는 도구 서버(브라우저 · iOS 시뮬레이터 · 컴퓨터 사용 · Claude Docs · PDF 뷰어 · visualize)는 .claude/settings.json 의 permissions.deny 로 뺀다. 다시 필요하면 그 줄만 지운다
- 500줄 넘는 파일은 통째로 읽지 않는다: grep -n 으로 줄을 찾고 그 범위만. diff 는 --stat 먼저. 같은 범위 다시 읽기 금지 (자동 요약 뒤 · 파일 변경 뒤는 예외)
- 토큰이 많이 든다고 느끼면 짐작하지 말고 photo-video-manager 의 docs/개발-토큰-점검-가이드.md 스크립트로 집계부터 한다

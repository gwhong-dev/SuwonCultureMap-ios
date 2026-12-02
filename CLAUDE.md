# 수원문화지도 iOS

수원문화지도 웹(suwonbible.com)을 WKWebView로 감싼 iOS 앱 (A 방식). SwiftUI · Swift, Xcode 프로젝트 `SuwonCultureMap.xcodeproj`.

- 대답은 한글로.
- 웹 화면 자체(CSS · 노치 가림 safe-area-inset 등)는 웹 저장소 gwhong-dev/SuwonCultureMap 에서 고친다. 이 저장소는 앱 껍데기만.
- 완료 기준: 빌드 성공 + 머지. 시뮬레이터 화면 확인은 하지 않고 사용자가 실제로 써 보며 확인한다 (12/2, 웹 저장소 docs/decisions/2026-12-02-lean-workflow.md).
- 흐름: 사용자가 통합문서 "해야할일"에 메모 → "메모 처리해" → 묶어서 브랜치 → 빌드 → PR → 바로 머지(CI 없음) → 3줄 보고(한 일 · PR · 써 볼 것).
- 머지는 묻지 않고 Claude 가 한다. 검증 에이전트는 쓰지 않는다 (로그인 · 저장 데이터 삭제를 건드릴 때만 sonnet 으로 바뀐 줄만).
- 분기 세션 · 병렬 에이전트 · 워크플로는 사용자가 요청할 때만. 기본 모델 Sonnet, 어려운 일은 "opus로".

## 통합문서 트리 등록
- 통합문서: https://claude.ai/artifact/MHSr2T1seKKdrtz7rhQ3Gx
- 아티팩트(Docs · Design · HTML)를 만들면 작업 끝에 project-artifact-tree 스킬을 쓴다.
- 통합문서는 세션 끝에 한 번만 갱신: 처리한 해야할일 행을 지우고 '작업기록 > MM/DD (요일)' 에 PR 한 줄씩 (진행 중 단계는 거치지 않음).
- PR 마다 PROGRESS-LOG.md 에 한 줄(날짜 | 작업 | 문제 | 해결 | 결과 | 비고)을 같은 PR 안에 남긴다. 통합문서를 못 열면 비고에 "트리 반영 필요"를 적는다 (다음 채팅이 시작할 때 옮김).
- Claude Docs 를 열 수 없으면 PROGRESS-LOG.md 비고에 "트리 등록 필요: 제목 · 링크 · 탭"을 남기고 사용자에게 알린다.
- 스킬 원본은 계정 스킬 project-artifact-tree. 이 저장소 파일은 사본이다.

## 토큰 규칙
- 대화 길이 상한 20만 토큰: .claude/settings.json 의 CLAUDE_CODE_AUTO_COMPACT_WINDOW 로 자동 요약. 결정 · 다음 할 일은 요약 전에 PROGRESS.md 에 적는다
- 주제가 바뀌면 새 세션. 한 세션을 며칠씩 이어 쓰지 않는다. 메인 세션은 15만 토큰을 넘으면 하던 PR 끝에 새 세션으로 넘긴다
- 500줄 넘는 파일은 통째로 읽지 않는다: grep -n 으로 줄을 찾고 그 범위만. diff 는 --stat 먼저. 같은 범위 다시 읽기 금지 (자동 요약 뒤 · 파일 변경 뒤는 예외)
- 토큰이 많이 든다고 느끼면 짐작하지 말고 photo-video-manager 의 docs/개발-토큰-점검-가이드.md 스크립트로 집계부터 한다

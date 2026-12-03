#!/bin/bash
# 컨텍스트가 자동 요약 창(CLAUDE_CODE_AUTO_COMPACT_WINDOW)의 80% · 90% 를 넘으면 경고한다.
# UserPromptSubmit: 사용자에게 경고 + Claude 에게 마무리 지시 / Stop: 사용자에게 경고만.
# 기준보다 적으면 아무것도 출력하지 않는다. 실패해도 조용히 끝난다.

input=$(cat)
event=$(jq -r '.hook_event_name // "UserPromptSubmit"' <<<"$input")
transcript=$(jq -r '.transcript_path // empty' <<<"$input")
[ -f "$transcript" ] || exit 0

window=${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-200000}
warn_pct=${CONTEXT_WARN_PCT:-80}

# 메인 대화(사이드체인 제외)의 마지막 assistant 응답 usage = 지금 컨텍스트 크기
used=$(tail -n 400 "$transcript" \
  | jq -c 'select(.type=="assistant" and (.isSidechain|not) and .message.usage != null)
           | .message.usage | (.input_tokens//0)+(.cache_read_input_tokens//0)+(.cache_creation_input_tokens//0)' 2>/dev/null \
  | tail -1)
[ -n "$used" ] || exit 0

pct=$(( used * 100 / window ))
[ "$pct" -ge "$warn_pct" ] || exit 0

k=$(( used / 1000 ))
if [ "$pct" -ge 90 ]; then
  msg="⚠️ 컨텍스트 ${pct}% (${k}k/$((window/1000))k) — 곧 자동 요약됩니다. 지금 새 세션으로 넘기세요."
else
  msg="⚠️ 컨텍스트 ${pct}% (${k}k/$((window/1000))k) — 하던 PR 끝나면 새 세션으로 넘기세요."
fi

if [ "$event" = "UserPromptSubmit" ]; then
  ctx="[컨텍스트 ${pct}% 경고] 이 요청을 처리하되 새 큰 작업은 시작하지 말 것. 하던 PR 을 마무리(빌드 · PR · 머지)하고, 다음 할 일을 PROGRESS.md 에 적고, '노션 개발 기록에 붙여넣을 텍스트' 블록을 준 뒤, 새 세션을 start_session(context \"fresh\", 브리프=PROGRESS.md 내용)으로 열고 바로 detach_session 으로 최상위로 떼어 낸다. fork · hand_off_to_session 은 대화를 복사해서 쓰지 않는다."
  jq -n --arg m "$msg" --arg c "$ctx" \
    '{systemMessage:$m, hookSpecificOutput:{hookEventName:"UserPromptSubmit", additionalContext:$c}}'
else
  jq -n --arg m "$msg" '{systemMessage:$m}'
fi

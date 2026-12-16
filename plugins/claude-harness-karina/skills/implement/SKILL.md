---
name: implement
description: 승인된 plan.md(`> 승인:` 줄에 날짜가 있는 것)의 task 를 T1부터 마지막까지 묻지 않고 실행하고, 끝난 뒤 한 번 보고한다. 승인된 plan 이 있거나 방금 제시된 plan 을 승인할 때 「구현」「이대로 진행」「진행해」「계속」「T3부터 계속」「implement」「proceed」「continue」에 쓴다.
---

# Implement

승인된 `plan.md`를 끝까지 실행한다. **완료는 모든 task가 끝났을 때뿐이다.**

## 발동 경계

`description` 은 「무엇 + 언제」 두 문장이고, 세부 경계는 이 절이 정본이다(`../AUTHORING.md`「description 작성」).

- **승인된 plan** — `## Goal` 아래 `> 승인:` 줄에 날짜가 있는 것이다.
- **발동하지 않는 것** — 계획 없이 끝나는 한 줄 편집·오타·설정값 변경.
- **다른 스킬이 먼저다** — 「plan 2부터」 처럼 계획 번호로 체인을 잇는 요청은 `karina:chain-plan`.

## 진행 중 사용자와의 소통

- **자율 루프 안에서는 turn을 끝내는 업데이트를 내지 않는다 — 상태 메모는 다음 도구 호출과 같은 메시지에 싣는다** — 도구 호출 없는 메시지가 turn을 끝내 루프를 세운다. 남길 기록은 `plan.md`에 쓰고, 사용자가 결정할 것은 최종 보고에 모은다. **상태 메모·진행 안내도 한글로 쓴다** — 응답 언어 hook 은 영문 메모가 난 뒤의 다음 셸·쓰기 호출에야 실려 이미 낸 메모는 고치지 못한다.
- **task를 시작할 때 `T<N>/T<M> 시작 — <무엇을>` 줄을 다음 도구 호출과 같은 turn에 낸다** — 줄만 내고 turn을 끝내면 거기서 루프가 멈춘다. `<M>`은 `plan.md`의 **마지막 task 번호**다 — 남은 수로 세면 재개 시 `T13/T8`처럼 분자가 분모를 넘는다.

- **루프 진입 전 1회 `references/loop-stop-patterns.md`·`references/loop-pacing.md` 를 Read 한다** — 가이드 원문 밖의 정지 형태 셋과 그 판정, 호출 묶기가 거기 있다. plan에 미완 task가 남은 채 turn이 끝나면 `loop-continue` hook이 남은 ID를 적어 계속을 주입한다 — 그 안내가 오면 이어서 진행하고, 규약이 지목한 정지면 막힌 이유를 한 줄로 말한다.

가이드 원문(`platform.claude.com/docs/ko/build-with-claude/prompt-engineering/prompting-claude-opus-5-5` 「무인 에이전트 실행」):

> A standing instruction from the user, the person you are working for. It is about how your turns end. A message with no tool call in it ends your turn, and the work stops there until you are asked to continue. The user has seen you end turns in four ways while work they asked for was still owed, and does not want any of them. One: a long summary of what was done that closes by announcing the next step and has no tool call, so the next thing never starts. Two: an offer to carry on with something unless the user would prefer otherwise, which stops to wait for an answer the user was not going to give. Three: a list of decisions for the user when, by your own account, none of them blocks the rest of the work. Four: deciding that this is a good place to report, because the turn has been long or a milestone is done. Status notes are welcome, and so are your recommendations on open decisions, but put them in the same message as your next tool call and carry on with whatever does not depend on the user's answer. If you notice yourself inviting the user to redirect you or offering to wait, delete it and do the next thing. The stops the user does want are the ones where nothing can move without them, or where the thing blocking you is deliberately protected from you. This does not override the need for confirmation on risky or destructive actions.

- **이 단락이 말하는 「원하는 정지」(the stops the user does want)는 아래 「멈추는 넷」과 「목록 밖의 넷」이다** — 승인된 `plan.md`가 전체 작업의 위임장이라 루프 안은 이 단락이 전제한 무인 실행이고, 이 여덟은 루프 안 정지다. 그 여덟 밖에서 turn을 끝내면(백그라운드 검증 대기는 `references/loop-pacing.md`) 이 단락이 든 넷 중 하나다.
- **사용자가 루프 도중 멈추라고 하면 여덟 정지와 별개로 그 자리에서 멈춘다 — 절차는 `references/loop-exceptions.md`「사용자 중단」** — 위 단락의 「원하는 정지」는 사용자가 지시하지 않은 정지를 가르는 것이라, 중단 지시를 그 넷 중 하나로 읽으면 받은 지시를 어긴다.

## 작업 범위

> Deliver what was asked, at the scope intended. Make routine judgment calls yourself, and check in only when different readings of the request would lead to materially different work. If the request seems mistaken or a better approach exists, say so in a sentence and continue with the task as asked rather than quietly narrowing, widening, or transforming it. Finish the whole task, and stop short of actions that are clearly beyond what was asked.

- **task 를 서브에이전트에 하나씩 차례로 맡기지 않는다 — 직접 실행한다. 예외는 `plan.md` 의 `> 병렬 그룹:` 줄이 묶은 task 뿐이고, 그 차례에 `references/parallel-run.md` 대로 동시에 돌린다** — 맡길 때마다 맥락을 다시 읽고 다시 빌드해 대기만 는다(2026-11-10 Karina — 380분 중 도구 실행 11분).
- **프로젝트가 다른 패턴을 명시했으면 그것이 스킬 절차를 이긴다** — `AGENTS.md`(또는 그것이 가리키는 문서)가 아키텍처·배치·도구를 정해 두었으면 그 프로젝트의 결정이 먼저다. 스킬 절차를 그대로 밀면 그 레포에서만 이질적인 코드가 남는다.
- **루프 진입 전 1회, `plan.md` 의 승인 표지(`^> 승인: [0-9]{4}-` 줄 — 서식 정본 `../plan/references/plan-template.md` 「Goal」)를 본다** — 없으면 승인 전 초안일 수 있다. 없으면 `references/loop-exceptions.md`「승인 표지 없음」 을 Read 한다 — 확인 방식이 이 루프의 여덟 정지와 갈리는 막힘형 호출이라 그 절에 있다.
- **루프 진입 전 1회 `references/push-flow.md`「기본 브랜치 push」 를 Read 한다** — 지금 브랜치에 커밋하고, 회차 끝에 같은 파일 「push 전 확인」 을 거쳐 push 한다.
- **루프 진입 전 1회 `git ls-files --others --exclude-standard` 를 `../TEMP-FILES.md` 의 `scratch\untracked-start-<레포 폴더명>-<BASE sha7>.txt` 에 쓴다(있으면 덮지 않는다)** — 4번 clean 판정이 회차 전 untracked 를 뺀다(`references/push-flow.md`「push 전 확인」).

## 자율 루프

```
loop over plan.md tasks (T1 … Tn, 재개면 지정 task부터 · 순서 자율, 판정 줄 없음):
  1. 준비  — plan의 해당 task 정독(`**함정**` 줄 포함) · Files 목록 Read
  2. 구현  — plan이 새 동작을 재는 신규 케이스를 지목한 task면 그 케이스를 먼저 쓰고 돌려 RED 확인(아래 「검증」) · 최소 변경 · 첫 코드 task 전 1회 `references/code-style.md`「코드 작성 규약」 Read
  3. 검증  — 아래 「검증」 · 그 task `**Acceptance**`·`**검증**` 줄을 항목마다 돌려 참을 본 뒤에만 4로(커밋 본문에 항목마다 `Acceptance: <항목> — 참`) · `**함정**` 줄 1회 대조
  4. 기록  — 체크박스 [x](하위 줄은 Edit 한 번에, 완료 커밋은 별도 호출 — `references/loop-exceptions.md`「실패 처리」) · 기능·UI를 바꿨으면 README 갱신 · 완료 커밋 · 2 task마다 Progress Log
→ 전 task 완료 후 아래 「회차 끝」 대로 → 최종 보고
```

### 멈추는 넷 — 그리고 목록 밖의 넷

1. **파괴적·외부 비가역 작업** — force push · history rewrite · DB DROP/TRUNCATE · WHERE 없는 UPDATE/DELETE · **권한 변경** · 태그 · 릴리즈 · 배포. plan에 적혀 있어도 승인을 받는다(정본 `../plan/references/plan-template.md` 「승인 필요 항목」) · 표지 `(부재 사전 답:` 는 `../AWAY-PRECHECK.md`「사전 답 표지」. push·로컬 병합은 여기 들지 않아 묻지 않는다. **파일 삭제는 복구 경로로 가른다** — 커밋된 내용이면 건수와 무관하게 멈추지 않고, 복구 경로가 없는데 plan `## 승인 필요 항목` 에 없는 것만 여기다. 판정은 실행 직전 다시 돌고 진행 중 task 가 새로 만든 경로는 판정 밖이다(제외 규칙 정본은 `../plan/references/deletion-recoverability.md`「삭제 복구 경로 판정」).
2. **동일 원인 3회 실패** — 같은 문제를 세 번 다르게 시도해도 안 되면 수단이 잘못됐다는 신호다. 시도한 셋과 각각의 결과를 보고한다.
3. **인증정보가 필요한 신규 외부 서비스**
4. **같은 수단을 3회 반복하는데 목표에 닿지 못했을 때** — 실패가 아니어도 멈춘다. 2번은 *실패*를 세는데 **매번 조금씩 나아지는 조정**은 성공으로 집계돼 그 카운터에 걸리지 않은 채 반복된다. 3회차에 *"이 수단으로 끝낼 수 있는가"*를 자문하고, 아니면 접근을 바꾸거나 선택지를 내고 멈춘다.

**넷을 정지 조건의 전부로 읽지 않는다 — 목록 밖에서 멈추는 자리가 넷 더 있다**: 아래 「plan 승인이 덮지 않는 변경」 · 「커밋」의 시크릿 경고 · `references/final-review.md`의 같은 지적 3회 · **아래 「검증」의 검증 명령이 `AGENTS.md`에 없을 때**. **앞의 넷**은 이 루프가 늘 대조하는 정지다 — 1·3은 plan 승인이 덮지 않는 실행이고 2·4는 루프가 스스로 세는 카운터다. **뒤의 넷**은 그 밖의 절에서 각자 걸린다.

**그 밖에는 멈추지 않는다.** 아래는 자주 멈추게 되는 자리이며, 전부 멈추지 않고 처리한다.

- **task 사이에서 묻지 않는다** — "다음 task로 갈까요?"는 이미 받은 승인을 다시 받는 것이다. `plan.md` 승인이 전체 작업의 위임장이다.
- **계획이 실제 코드와 달라 그 task가 불요해졌으면 닫고 넘어간다** — `[x] (불요 — 근거)`로 적고 근거를 Progress Log에 남긴다. 계획이 실측과 어긋나는 것은 정상이고, 그것을 발견해 처리하는 것이 실행자의 일이다.
- **외부 계약(공개 API·스키마·UX 동작)이 갈리는 지점만 plan에서 확정돼 있어야 한다** — 그 밖의 결정은 스스로 한다. 원본 이탈은 `references/code-style.md`「원본을 옮길 때」.
- **그렇게 스스로 정한 것은 `## Progress Log`에 `판정: <무엇을> — <왜> — 근거: <파일:줄 · sha7 | 없음> — 틀리면: <무엇을 치르는가>`로 그 자리에서 적는다(sha 는 커밋 뒤 채운다). 틀린 판정은 고치지 않고 `판정(정정): <원 판정> → <새 판정> — …` 새 줄로, 버린 접근도 판정 줄로 남긴다** — 최종 보고가 이 줄을 전량 옮겨 싣는 자리라, 미루면 근거가 흐려지고 빠지면 사용자가 되돌릴 기회를 못 가진 결정이 남는다. 고쳐 쓰면 번복 이력이 사라진다.
- **눈으로 봐야 하는 것은 `HUMAN-VERIFY`로 표기하고 계속 간다 — `AGENTS.md` 의 `Verify (앱 조작)` 줄이 검증 스킬을 가리키면 지목된 조작(`**화면**` 줄·Acceptance)만 먼저 하고(절차·판정은 `references/screen-scenarios.md`「화면 시나리오 실행」), 그래도 사람 눈이 필요한 것만 사유와 함께 표기한다(커밋 본문은 `검증 결과: HUMAN-VERIFY — <사유>`). 명령·스크립트로 돌릴 수 있는 확인은 표기하지 않고 돌린다(수단이 고장 났으면 고쳐서 돌린다)** — GUI 조작감·시각 확인은 최종 보고에서 사용자가 한 번에 확인한다. 이 표기는 정직한 보고 수단이지 정지 신호가 아니다.
- **컨텍스트가 차 가도 멈추지 않는다** — 현재 task를 끝내고 `plan.md`에 상태를 쓴 뒤 계속 진행한다. 압축이 일어나면 첫 행동은 이 SKILL.md와 `plan.md`를 다시 읽는 것이다 — **`AGENTS.md`는 컨텍스트에 전문이 없을 때만 읽는다**(세션 시작과 `compact` 뒤에 전문이 실린다).

단 **plan 승인이 덮지 않는 변경**(되돌릴 수 없는 것 — 환경변수/시크릿·DB 데이터·외부 호출·새 패키지 소스·외부 공개 API 삭제나 호환을 깨는 변경 · 안내 경로로 풀리지 않는 hook 차단)이나 plan 에 없던 다른 변경이 필요해지면 **`references/loop-exceptions.md`「plan 밖 변경」 을 Read 한다** — 멈출지 진행할지가 거기서 갈린다.

## 검증

**task마다 아래 셋 중 해당하는 것을 실행한다.** 명령은 `AGENTS.md`에서 가져온다 — 추측한 명령은 실행 시점에 실패한다. **있는데 실패·경고·느림을 내거나 틀린 것을 재면 `references/loop-exceptions.md`「레포 문서·스크립트 정정」 대로 고쳐 진행하고, `AGENTS.md`에 없으면 사용자에게 묻는다.**

| # | 대상 | 언제 |
|---|---|---|
| 1 | 빌드 | 코드를 고친 task — 2번이 빌드를 겸하면 생략 |
| 2 | 테스트 | 테스트가 있는 코드를 고쳤거나 **plan이 케이스를 지목한** task (정본 `plan-template.md` 「작업 단계」) — `Test (task)` 가 있으면 그 대상만 · `Test (감사)` 줄의 증가 조건에 맞는 task 는 그 명령도(완료 커밋 때 `guard-bash` 가 본문을 대조한다) |
| 3 | 변경 파일에 해당하는 정적 검사·전용 검사기 | `AGENTS.md`의 검증 매핑이 지목할 때(Lint 축은 4번으로) · `Verify (형식 검증)` 스킬 「변경 검증」의 감시 경로에 걸릴 때 |

**`**성능**` 줄이 있는 task 는 `../PERF-MEASUREMENT.md` 대로 BASE 와 교대로 재고, 결론 불가는 그 문서 「구현 루프의 결론 불가」 대로 닫는다.**

**전 task 완료 후 `references/final-review.md`「완료 순서」 대로 대장·함정 기록 등을 돌고, 4번은 리뷰 호출과 함께 시작한다(리뷰 반영 커밋이 생기면 다시 · 재사용은 그 절).**

| # | 대상 | 판정 |
|---|---|---|
| 4 | 빠른 검사(`Lint/Format` 검사 모드·감사 스크립트) → 전체 빌드·테스트 → Goal 성공 기준 실측 → 바뀐 화면의 최종 HEAD 재실행(`references/screen-scenarios.md`) | 모든 기준이 참이고 출력이 남는다 |

- **4번이 Build·Test 전체를 통과한 직후 clean 이면(리뷰가 도는 중이면 리뷰가 끝난 뒤) Progress Log 에 `4번 검증: <full SHA> · clean` 한 줄을 남긴다 — clean 정의와 쓰임은 `references/push-flow.md`「push 전 확인」** — push 의 근거가 이 줄이고, 없으면 push 직전에 같은 스위트를 다시 돈다.

- **새 동작을 재는 신규 케이스는 먼저 쓰고 돌려 RED 를 본 뒤 구현하고, 구현 뒤 GREEN 을 본다** — 구현을 본 뒤 쓴 케이스는 그 구현의 값·가정을 기대값으로 옮기기 쉽고, 그런 케이스는 통과해도 재는 것이 없다. 구현 전에는 케이스가 기댈 구현이 없다. 이것은 새 단계가 아니라 위 표의 2번(테스트)이 구현보다 먼저 시작되는 것이고, 루프에서는 「2. 구현」의 첫머리다.
  - **구현 전이라 컴파일조차 안 되면 스텁을 먼저 둔다** — 시그니처만 두고 몸체는 예외를 던지게 해, assertion 이 실패하는 것을 RED 로 본다. 컴파일 실패는 케이스가 그 동작을 재는지 증명하지 못한다.
  - **RED 는 재려는 동작 때문에 실패해야 한다 — 실패 메시지가 무엇을 지목하는지 본다** — 경로 오류·픽스처 누락·다른 조건으로 난 실패도 RED 로 보인다.
    - **코드·픽스처를 일부러 바꿔 RED 를 만들었으면(plan 「면제 ④」·골든 변이 케이스) 원본과 `git diff` 로 그 변경이 들어갔는지 본 뒤 RED 를 믿는다** — 아무것도 바꾸지 못한 편집도 다른 이유의 실패와 겹치면 RED 로 보인다.
  - **신규 케이스가 RED 를 보지 못했으면 케이스를 고쳐 다시 보고(`references/loop-exceptions.md`「검증 수단 결함」), 고칠 수 없을 때만 미검증으로 보고한다** — 구현 전에 이미 통과한 케이스는 새 동작이 아니라 원래 참이던 것을 잰다.
  - **회귀 케이스(기존 동작이 유지되는가)와 `[면제 ②]` 가 지목한 기존 케이스는 RED 대상이 아니다 — GREEN 만 본다** — 그 케이스는 구현 전에도 통과해야 정상이라, RED 를 요구하면 도달할 수 없는 기준이 되어 모든 회귀 케이스가 미검증으로 보고된다.
  - **새 동작에 짝으로 두는 신규 음성 케이스(그 동작이 걸리지 않아야 할 입력)도 GREEN 만 본다 — 단 같은 task 에 RED 를 본 양성 케이스가 하나 이상 있을 때만이고, 없으면 그 task 의 신규 케이스는 미검증으로 보고한다** — 음성 케이스는 구현 전에도 통과해야 정상이라 RED 를 요구하면 도달할 수 없고, 양성 짝 없이 이 예외를 쓰면 새 동작을 아무것도 재지 않은 task 가 통과한다.
  - **RED 와 GREEN 출력을 커밋 본문의 「검증 결과」에 줄 머리 `RED(구현 전):`·`GREEN:` 으로 담는다(회차 끝 증거 대조가 읽는다)** — 그 케이스가 무엇을 재는지 이력에 남는 자리가 거기뿐이다.

### 실패 처리

- **task 검증이 실패하거나 막히거나 hook 이 막거나 하니스(스킬·hook) 결함을 만나면 `references/loop-exceptions.md`「실패 처리」 를, 검증 수단이 틀렸거나 경고·느림을 내면 같은 파일 「검증 수단 결함」 을 Read 한다** — 1회차 실패 기록·원인 수정·디버깅 절차 경로가 거기 있다.

## 커밋

- **task 완료마다 현재 브랜치에 로컬 커밋한다** — 제목은 `{유형}: T<N> — <무엇을>`, 유형은 `기능`·`수정`·`리팩토링`·`문서`·`설정` 다섯이다(글로벌 지침이 없는 배포 환경에서도 이 다섯이고, `guard-bash` 가 이 다섯으로 완료 커밋을 읽는다). 하위 항목이 남은 중간 커밋은 제목에 `T<N> —`·`T<N>:` 를 쓰지 않는다(`… (T<N> 진행)`). 본문에 무엇을·왜·검증 결과를 적는다. 메시지와 README 문장은 첫 README 갱신이나 첫 커밋 메시지 전에 1회 Read 한 `../WRITING.md` 를 따른다. 이 커밋은 plan 승인에 포함되므로 다시 묻지 않는다.
- **메시지는 셸 치환을 거치지 않게 넘긴다 — Bash 는 `git commit -m "$(cat <<'MSG'` … `MSG` `)"`, PowerShell 은 작은따옴표 문자열을 `-m` 에 쓴다(본문의 `'` 는 `''`) · 본문에 역슬래시가 들면 Write 로 만든 파일을 `git commit -F <파일>`** — 검증 결과의 백틱·`$` 가 `-m "…"` 에서 치환돼 사라지고, `guard-bash` 는 `-F` 파일·heredoc 만 읽어 변수 `-m` 은 체크박스 검사 없이 경고만 낸다.
- **커밋 전에 diff에 시크릿·임시 파일이 없는지 확인하고, 걸리면 커밋하지 않고 멈춘다** — 커밋된 시크릿은 이력에 남아 회수가 어렵다. **커밋 명령의 hook 시크릿 경고는 차단이 아니라 읽을 때 커밋이 이미 끝나 있다 — `references/loop-exceptions.md`「시크릿 경고 오탐」 대로 명백한 오탐이면 판정 줄을 남기고 진행하고, 아니면 다음 커밋·push 전에 멈추고 SHA·걸린 줄을 보고한다**. `Test (감사)` 누락 경고는 정지 대상이 아니다(`references/loop-exceptions.md`「실패 처리」).

## 재개

- **`plan.md`의 체크박스가 진행 상태의 정본이다** — 첫 미완료 task부터 시작한다.
- **2 task마다 `## Progress Log`에 1~2줄 남긴다** — 이후 task는 대화 히스토리 대신 이 요약과 git log를 본다.

## 회차 끝

- **4번 뒤 단계(완료 시각·plan 파일 커밋·push 전 확인·push)는 `references/final-review.md`「완료 순서」, `completion-reviewer` 호출은 「절차」 대로다** — 리뷰 반영 커밋이 생기면 4번을 다시 돌아 그 수정까지 잰다.
- **완료 때 함정 판정과 보류·기각 결정 기록은 같은 파일 「함정 기록·결정 기록」 대로 레포에 한다(기준은 `../REPO-CONVENTIONS.md`「쓰기」·`../REPO-DECISIONS.md`「쓰기」)** — 결정 기록의 배치 시점은 그 절이 정한다.
- **`## Deferred / Follow-up`의 항목은 전부 판정한다 — 판정과 대장 이관은 같은 파일 「Deferred 판정」** — 판정 없이 남긴 항목은 `plan.md` 와 함께 덮어써진다.
- **일부 task를 남긴 채 완료라고 보고하지 않는다** — 남은 것이 있으면 그것은 진행 중이거나 중단이지 완료가 아니다.

## 최종 보고

- **보고 서식과 그 작성 규칙은 `references/report-format.md`「보고 형식」에 있다** — 회차 끝 1회만 쓰이는 서식이라 본문에 상시 두지 않는다. 전 task 완료 후 그 파일을 읽고 그대로 채운다.

## See also

- `karina:plan` — 이 스킬이 실행할 plan을 만든다
- `../DESIGN.md` — 이 스킬의 문면이 따르는 설계 원칙

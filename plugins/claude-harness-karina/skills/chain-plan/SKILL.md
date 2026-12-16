---
name: chain-plan
description: 사용자가 나눠 준 계획 목록(plan 1, plan 2, …)을 계획마다 Orca 워커에서 karina:plan → karina:implement 로 순서대로 끝낸다. 「계획 체인」「plan 1·plan 2 순서대로」「계획마다 새 세션에서」「chain plans」「run these plans in order」와 「plan 3부터 다시」 같은 체인 재개에 쓴다.
---

# Chain Plan

사용자가 준 계획 목록을 **계획마다 새 세션(Orca 워커)에서** 계획 → 구현까지 순서대로 끝낸다.

- **`references/` 문서는 Read 로 연다 — `grep -n '^## '` 줄 번호로 필요한 절만 offset·limit** — 셸 통째 출력은 파일로 빠져 다시 읽는다.

## 발동 경계

`description` 은 「무엇 + 언제」 두 문장이고, 세부 경계는 이 절이 정본이다(`../AUTHORING.md`「description 작성」).

- **전제** — Orca 터미널 안의 세션이다(아래 「전제조건」).
- **다른 스킬이 먼저다** — 계획 없이 워커·메시지만 다루는 조작은 Orca 의 orchestration 스킬이다.

## 전제조건

- **이 세션에서 체인 발동 전에 체인과 무관한 작업을 했으면 `references/fresh-session.md`「새 세션 권고」 를 먼저 따른다.**
- **착수 전에 셋을 확인하고, 하나라도 아니면 사유를 말하고 멈춘다** — 워커에서 막히면 그 화면은 아무도 보지 않는다.
  - ⓐ Orca 실행 — `<CLI> status --json` 의 `result.app.running` 이 `true` 다(`ok: false` 면 `references/cli-errors.md`「오류 응답」 으로 판정)
  - ⓑ 이 세션이 Orca 터미널 — 환경변수 `ORCA_TERMINAL_HANDLE` 가 있다(Run 의 코디네이터 핸들이고, Orca 가 이 세션을 깨우는 자리다)
  - ⓒ `python --version` 이 3.x 를 낸다 — 코디네이터 검증 래퍼(`references/continuation.md`「코디네이터 검증」)가 쓴다
- **`<CLI>` 는 ⓐ 확인 전에 한 번 해석해 spec 에 싣는다 — `ORCA_CLI_COMMAND` 가 있으면 그 값, 없고 `ORCA_DEV_REPO_ROOT` 가 있으면 `orca-dev`, 둘 다 없으면 `orca` 다. 고른 실행 파일이 실행되지 않으면 오류 원문을 보고하고 멈춘다 — 다른 실행 파일로 넘어가지 않는다** — 다른 실행 파일은 다른 Orca 빌드로 가서 Run·워커 상태가 갈린다. 해석 순서의 정본은 Orca orchestration 스킬 스텁 「Resolve the CLI for this session」 이다.
  - **명령 문법·플래그의 정본은 Orca 가이드(`<CLI> skills get orchestration` — 조건부 절은 `--reference references/<파일>.md`)다** — 이 스킬은 명령을 쓰는 단계와 그 판정만 적고, 문법을 옮겨 적으면 CLI 가 바뀔 때 이쪽만 낡는다.
  - **이 PC 의 Orca 로 보내는 명령(`run-create`·`task-create`·`task-list`·`worker-start`·`worker-list`)에는 `--environment local` 을 붙인다** — `ORCA_ENVIRONMENT`·페어링 코드가 셸에 있으면 그것 없이 보낸 명령은 다른 Orca 서버로 간다(Orca 가이드 「Recipe」).

## 계획 목록

- **계획 목록은 사용자가 준다 — `plan 1: … / plan 2: … / plan 3: …` 형태이고, 없으면 묻고 멈춘다** — 경계를 이 스킬이 자르면 순서 의존이 어긋나도 아무도 모른다.
- **args 첫 블록이 `회차 경계:` 이면 `karina:plan` 이 회차를 나눠 넘긴 것이다 — 블록 서식은 `references/handoff.md`「넘김 args」, 계획마다의 확인 화면·요청 밖 후보 질문은 `references/handoff.md`「확인 인터뷰」 를 읽고 따른다** — 경계는 그 단계가 사용자와 확정했고, 회차별 확인은 여기서 받는다.
- **「plan N부터」로 불리면 N 앞의 계획은 건너뛰고 `references/resume.md`「재개」 를 읽고 따른다.**

## 인터뷰

- **워커를 띄우기 전에 계획마다 사용자와 인터뷰를 끝낸다 — 절차는 `../plan/references/interview.md` 2-0~2-6 그대로이고, 결과는 계획마다 재진술 6항목이다** — 워커 화면은 사용자가 보지 않아, 거기서 인터뷰하면 질문이 추측으로 메워진다. **2-0 시작 재진술은 요청 전체에 1회이고(`목표:` 는 계획마다 한 줄 · `문제:` 는 공통) 동의를 기다린다 — `회차 경계:` 넘김 경로는 원 세션이 받았으므로 하지 않는다(`references/handoff.md`「확인 인터뷰」)** — 계획마다 하면 동의 왕복이 계획 수만큼 늘고, 2-0 이 확인하는 것은 요청 전체에 대한 이해다. **단 2-6 의 재진술은 계획마다 보이되 동의는 기다리지 않는다 — 체인 승인이 겸한다** — 같은 성공의 모습·범위 밖을 두 번 승인받지 않게 한다.
- **체인 시작은 이번 발동의 `[karina 작업 시작]` 줄 시각(`회차 경계:` 넘김이면 그 `karina:plan` 시각)을 objective 에 적는다 — 줄이 없으면 `references/report.md`「체인 시작 시각」** — 끝의 소요 기준이다.
- **재료는 대상 레포 `AGENTS.md`(컨텍스트에 전문이 없을 때만 Read)와 계획마다의 실측이다 — `회차 실측:` 이 없거나 `미측정` 칸이 있는 계획은 `references/measure.md`「계획 실측」 으로 먼저 잰다(계획마다 `Explore` 서브에이전트)** — 실측 없이 나눈 계획은 워커가 처음 재는 순간 빈틈이 드러나 `[요청 밖]` 질문으로 사용자를 다시 부른다. **후보 라운드 전에 대상 레포의 `docs/decisions.md`·`docs/decisions-archive.md` 를 후보 키워드로 grep 해 기각·보류 이력과 겹치는 후보를 뺀다**(`../REPO-DECISIONS.md` 「읽기」 · 두 파일이 없으면 생략하고 체인 승인에 그 사실 한 구).
- **실측 뒤 나란한 두 계획의 task 초안 수 합이 6 이하면 다른 질문보다 먼저 `references/merge.md`「계획 묶기」 를 따른다.**
- **묻는 것은 실측이 드러낸 작업 갈림길이다 — 답에 따라 만들 것이 달라지는 동작·UX·데이터 형식·범위를 계획마다 갈림길은 2-2 대로(한 번에 하나), 요청 밖·대장 겹침·설계 결함·추가 기능 후보는 `../plan/references/interview.md`「후보 목록」 목록으로 한 번에 묻는다. 후보의 답은 `references/handoff.md`「확인 인터뷰」 를 따른다** — 근거로 정해지는 것을 묻는 인터뷰는 작업 대신 자동 진행의 허락만 받는다.
- **재진술 `결과` 는 구현 부품이 아니라 목표로 쓴다 — 부품은 `실측 요지:` 의 task 초안에 둔다** — 부품을 나열하면 같은 목표의 다른 갈래가 요청 밖이 된다.
- **`AGENTS.md` 에 아키텍처 선언이 없으면 `GUESS:` 한 질문으로 확정해 재진술의 제약조건에 싣는다** — `../plan/SKILL.md` Step 1 이 이것을 인터뷰의 몫으로 두는데, 중계 모드의 워커는 인터뷰를 하지 않는다.
- **계획마다 인터뷰 문답을 원문(`Q:`·`선택지:` 이름 — (권장) 포함, 자유 질문은 `GUESS:` 요지·화면 결정은 변형 경로도(`references/handoff.md`)·`A:`, 없으면 `Q/A: 없음`)으로 남긴다 — spec 의 「원문:」 블록이 된다** — 워커 `plan.md` 의 `> 요구:` 가 인용할 원문이 없으면 `plan-reviewer` 가 「확정 요구가 재진술뿐」으로 지적한다.
- **아래 셋은 묻지 않고 근거로 정해 `(근거: <파일:줄 | 실측 | Q/A>)` 와 함께 spec·체인 승인에 싣고(②는 `DB 변경` 줄), 근거가 없을 때만 묻는다** — 워커 질문을 이 세션이 기록으로 답하는 재료다. 「원문:」에는 사용자가 답한 것만 둔다.
  - ① 계획 간 의존 — 실측의 앞 계획 산출물을 쓰는 자리(`references/continuation.md`「남은 일 판정」이 쓴다)
  - ② DB 변경 — 기본 `금지`. 요청이나 실측에 DB 쓰기가 보일 때만 대상 DB·테이블·연산·조건을 묻는다 — `금지` 가 틀려도 워커가 멈춘다(`../plan/references/relay-mode.md`「중계 모드」). spec 의 `DB 변경` 줄이 된다
  - ③ 검증 — `AGENTS.md` 의 빌드·테스트 명령과 완료 판정(「늘지 않는 것」 감사는 `references/continuation.md`「코디네이터 검증」)
- **근거가 붙지 않은 값은 빈 것이다** — 짐작을 찬 것으로 보면 사용자가 답한 적 없는 DB 변경이 확정 요구로 워커에 간다. 사용자가 「앞 계획 결과에 따른다」고 답한 원문은 찬 것이다 — 실제 값은 실행 중 워커의 `ask` 가 메운다.
- **계획마다 `판정 원칙:` 을 묻지 않고 요청 원문·`AGENTS.md`·레포 규약 문서에서 근거로 정해 체인 승인과 spec 에 싣는다 — 워커 갈림길에서 고를 기준이다(예: 원본 이식 규약이면 「원본과 다르면 원본 동작」). 근거가 없으면 「없음」이다** — 기준이 화면에 없으면 판정이 재진술 문구에 묶여 사용자에게 넘어간다.

## 체인 승인

인터뷰가 전부 끝나면 Run 을 만들기 전에 **한 번** 낸다. **`Y` 가 모든 워커의 `plan.md` 승인을 미리 위임한다** — 계획마다 승인을 받으면 체인이 계획 수만큼 멈춘다.

- **화면은 `references/approval-screen.md`「체인 승인 화면」 서식대로 채워 내고, 답이 `E`·`N` 이면 같은 파일 「답 갈래」 를 따른다** — 체인 시작에 한 번 내는 화면이라 본문에 상시 두지 않는다.

- **`바뀌는 영역`·`승인 필요 항목` 은 실측(`회차 실측:` 또는 `references/measure.md` 결과)에서만 채우고, 그 계획의 실측이 실패했을 때만 「워커 실측 후 확정」이다** — 실측 밖의 값은 추측이다.

- **위임되지 않는 것이 있다 — `../plan/references/plan-template.md` 「승인 필요 항목」의 「실행 시점에 별도 승인」 목록이다** — 체인 승인에 적혀 있어도 그 실행은 그때 사용자에게 간다. 목록 안의 DB 변경이라도 파괴적 형태는 여기에 든다. 사용자가 부재 전에 이름으로 답해 둔 것은 그 답으로 답한다(`../AWAY-PRECHECK.md`「체인」). 단 병렬 그룹의 worktree 로컬 병합은 `references/parallel.md`「병렬 그룹」 대로 `Y` 가 위임한다.
- **`Y` 는 `판정 범위:` 줄에 대한 동의이기도 하다 — 글로벌 「범위 확인」의 외부 공개 API 삭제·호환 파괴 승인 항목 밖의 API·설정 변경을 이 줄이 채운다** — 외부 공개 API 를 깨는 변경은 사용자 몫 ④ 로 남는다.

## Run·Task

체인 승인을 받으면 Run 하나와 계획마다 Task 하나를 만든다. 뒤 Task 는 `--deps '["<앞 task id>"]'`(JSON 배열)로 앞 Task 에 건다 — **첫 Task 는 `--deps` 를 뺀다**.

- **모든 `<CLI>` 응답이 `ok: false` 면 `references/cli-errors.md`「오류 응답」 을 읽고 따른다** — 재전송·재실행으로 복구되는 코드가 있다.
- **응답 키를 읽는 `orchestration` 호출에는 `--full` 을 붙인다** — 기본 출력은 간결한 보기라 이 문서들이 읽는 키가 빠질 수 있다. 결과에 `next` 가 있으면 그것을 따른다(Orca 가이드 「Recipe」).

```
<CLI> orchestration run-create --environment local --json --full --objective '<계획 목록 한 줄> [미지정: plan <N> <한 줄> · 문답 <k>건; …(있을 때만)] [체인 시작: <시각>] [미답 시한: <N>분] [체인 승인: <사용자 답 원문>]'
<CLI> orchestration task-create --environment local --json --full --task-title "plan <N>/<총> — <한 줄>" --deps '["<앞 task id>"]' --spec-file "<spec 파일 경로>"
```

- **task 를 만들기 전에 `references/spec-format.md`「spec 서식」 을 Read 해 채운다** — 계획마다 한 번 쓰는 서식이라 본문에 상시 두지 않는다.
- **압축 뒤 체인 승인 답 원문·task·dispatch id 가 안 보이면 `references/compaction.md`「압축 뒤 복원」 을 따른다.**
- **`--task-title` 을 반드시 준다** — 없으면 배정문의 Task 줄이 spec 전문을 되풀이한다.
- **spec·`reply` 본문은 `Write` 도구로 `../TEMP-FILES.md` 의 `scratch\` 에 파일(`chain-spec-<Run id>-plan<N>.md`·`chain-reply-<메시지 id>.md`)을 만들어 `--spec-file`·`--body-file` 로 넘기고, objective 는 한 줄이라 작은따옴표로 감싼다(본문의 `'` 는 `’` 로 바꾼다)** — Orca 가이드가 heredoc·here-string 을 금지한다(셸이 멈출 수 있다). 셸 인자로 넘기면 본문의 백틱·`$`·따옴표가 변조된다.

## 워커 루프

계획 하나씩, 앞 계획의 `worker_done`(succeeded)을 받은 뒤에만 다음을 띄운다. 병렬 그룹은 Task 부터 `references/parallel.md` 를 따른다.

```
<CLI> orchestration worker-start --environment local --json --full --task <task id> --agent claude --worktree "path:<대상 레포 경로>"
```

- **계획의 첫 `worker-start` 직전 HEAD 를 결정 기록에 남긴다(`references/chain-decisions.md`「결정 기록」 — 이어받기는 다시 재지 않는다). `worker-start` 결과의 `dispatchId`·`taskId` 는 받는 즉시 같은 파일에 `- plan <N> · dispatch <dispatchId> · task <taskId>` 로 덧붙인다(이어받기·병합 준비 재배정 포함)** — 워커 목록에는 계획 번호가 없어, 압축 뒤 워커를 계획에 짝짓는 재료가 이 줄이다(`references/compaction.md`「압축 뒤 복원」).
- **대상 레포 경로는 대상 레포에서 `git rev-parse --show-toplevel` 로 얻는다 — `<작업 폴더 경로>` 는 그 뒤에 spec `작업 폴더:`(`references/spec-format.md`「spec 서식」)를 붙인 경로이고, `plan.md`·`AGENTS.md`·인계 경로·검증 명령 cwd 는 그것을, 그 밖(`worker-start`·병렬·git 범위)은 대상 레포 경로를 쓴다** — `current` 는 셸 cwd 를 감싸는 Orca 워크스페이스라 코디네이터가 다른 레포에서 돌면 다른 레포에 뜬다.
- **`worker-start` 가 실패하면 다시 보내지 않고 `references/cli-errors.md`「시작 이상 응답」 을 따른다(`ok: false` 는 「오류 응답」)** — 성공 경로만 두면 배정문을 못 받은 워커를 끝없이 기다린다.
- **워커를 띄운 뒤에는 무엇을 기다리는지(plan N/총 · dispatch) 한 줄 알리고 turn 을 끝낸다 — Orca 가 워커의 메일(`question`·`worker_done`·`escalation`·`status`)로 이 세션을 깨운다. 깨우기가 `check` 명령을 가리키면 그 명령을 돌려 배치를 읽는다** — Orca 가이드가 폴링·감시 스크립트를 금지한다: 스크립트의 `check` 가 메일을 가져가면 Orca 가 이 세션을 깨울 것이 남지 않는다. 한 `check` 배치는 다 처리한 뒤 다음 `check` 를 한다.
- **사용자에게 넘긴 질문이 열려 있는 동안의 시한은 `references/user-relay.md`「미답 기본값」 을 따른다.**
- **`question` 이 오면 아래 「답하는 기준」으로 답하고 `reply --id <메시지 id> --body-file <파일>` 로 보낸다(본문 파일은 「Run·Task」 의 자리)** — 메시지 id 는 각 메시지의 `id` 다.
- **`escalation` 이 오면 `stopReason` 으로 가른다 — 워커가 `worker_done` 없이 멈춘 것이다.**
  - 권한 프롬프트(승인 id 가 실린 것)는 사용자 몫 ①(실행 시점 승인 — `references/user-relay.md`「사용자 몫」)로 넘긴다 — 거절은 `deny --dispatch <id> --prompt <승인 id> --reason '<사유>'` 이고, 허용은 사용자가 허락할 때만이다(Orca `deny --help`).
  - `lost` 는 먼저 `worker-show` 로 본다 — 원래 agent 가 아직 돌 수 있고, `unverifiable` 생존은 메일·재시도의 근거가 아니다. 가를 수 없으면 그 불확실을 보고하고 멈춘다.
  - `exited` 는 종료가 확인된 것이다 — 아래 `failed` 처럼 멈춘다.
  - 그 밖은 `send --to dispatch:<id>` 로 방향을 주거나, 가를 수 없으면 아래 `failed` 처럼 멈춘다.
- **`worker_done` 의 `succeeded` 면 본문을 보고의 정본으로 받고, 곧바로(병렬 그룹은 `references/parallel.md`「닫기」 — 병합 커밋 뒤) `references/release.md`「닫기」 를 따르고 다음 계획으로 간다**.
  - **병렬 밖이면 닫은 뒤 `references/continuation.md`「코디네이터 검증」 부터 한다** — 본문의 검증은 작성자의 주장이다.
  - **`남은 일` 이 「없음」이 아니면 다음 계획 전에 `references/continuation.md`「남은 일 판정」 을 따른다 — 넘김 사유·대장 표지가 없는 남은 일은 뒤 계획에 넘기지 않고 이어받기로 이 계획 안에서 끝낸다** — `succeeded` 라도 계획이 미완일 수 있다.
- **`failed` 면 `worker-keep-open --dispatch <id>` 로 워커를 남기고 체인을 멈춘다 — 다음 계획은 띄우지 않는다** — 계획이 순서 의존이라 N 이 미완인 채로 N+1 을 시작할 수 없고, 남긴 워커는 사용자가 들여다본다.
- **`status` 의 제목이 `사후 완료 — ` 로 시작하면 `references/manual-resume.md`「사후 완료」 를 따른다.**
- **그 밖의 메시지 유형은 요지를 한 줄 알리고 turn 을 끝낸다.**
- **침묵·시간 초과만으로는 워커가 멈췄다고 보지 않는다** — Orca 가이드 「Safety」. 사용자가 진행을 물으면 `worker-read --dispatch <id>` 로 최근 출력을 보여 준다.

## 답하는 기준

- **재진술 6항목·인터뷰 기록(`근거로 정한 것:`·`판정 원칙:` 포함)·사용자의 처음 지시·그 질문에 인용된 코드 사실에서 문면으로 답이 나오면 그것으로 답한다** — 사용자가 이미 답한 것이다.
- **실행해 보면 답이 나오는 사실 질문(라이브러리 동작·출력 형식·타이밍·성능)은 판정하지 않고 `실험해서 확정한다 — relay-mode.md 갈림길 (코디네이터 판정 — 사실 질문)` 으로 되돌린다** — 판정 재료(원문·원칙·재진술)는 사실을 담지 않아, 판정하면 짐작이 확정된다.
- **사용자 몫은 다섯이다 — ① 실행 시점 승인 ② 사용자 답 뒤집기 ③ 요청 범위 변경 ④ 이미 있는 것을 깨는 변경 ⑤ 뒤 계획이 전제로 쓰는 화면 갈림길. 이것만 사용자에게 넘기고, 다른 참조 파일은 넘김 범주를 더하지 않는다. 질문이 이 다섯인지 가를 때 `references/user-relay.md`「사용자 몫」 을 Read 한다** — 넘김 범주가 여러 파일에 흩어지면 규칙이 겹치는 자리마다 넘김으로 풀려 체인이 선다.
- **그 밖은 판정해 `<답> (코디네이터 판정 — <근거>)` 로 답한다 — 재료는 사용자 원문 → `판정 원칙:` → 재진술 목표·제약 → 워커 권장안 순이고, 서로 맞으면 권장안으로 답한다** — 새 화면·기능의 UX 갈림길(⑤ 밖), 코디네이터가 근거로 정한 값의 정정, 새로 만드는 DB 의 위치·이름(연산 목록이 같을 때), 새 API·설정 추가가 여기다. 근거로 정한 제약을 넘거나 좁혀야 하면 회피 설계를 먼저 지시하고 없을 때 판정한다. 판정마다 근거와 틀리면 치를 것을 그때 정해 `references/report.md` 서식의 `코디네이터 판정:` 줄에 모은다 — 체인은 사용자 개입 없이 끝까지 가고, 사용자는 끝에 판정을 몰아 검토한다.
- **다섯 중 하나인지 애매하면 되돌리기 어려운 것만(복구 경로 없는 삭제·기존 데이터·외부에 공개되는 것) 사용자 몫이고, 그 밖에 애매하면 판정하고 기록한다** — 애매함을 모두 넘기면 규칙이 조금만 겹쳐도 체인이 선다.
- **워커의 `plan.md` 승인 요청은 봉투를 대조해 답한다 — 대조와 어긋날 때는 `references/user-relay.md`「봉투 대조」·「봉투 밖 승인 요청」 을 읽고 따른다** — 사용자는 체인 승인에서 이미 답했고, 봉투 밖이라는 사실만으로 사용자에게 넘기지 않는다.
- **앞 워커에게 답한 질문이 컨텍스트에 있으면 `references/prior-answers.md`「앞선 답」, 사용자에게 넘길 때는 `references/user-relay.md`「사용자에게 넘기기」 를 읽고 따른다.**
- **답하기 전·뒤에 `references/chain-decisions.md`「결정 기록」 을 따른다** — 압축 뒤에도 앞 결정이 남는다.

## 보고

체인이 끝나거나 멈추면 한 번 낸다.

- **서식은 `references/report.md`「보고 서식」 을 읽고 그대로 채운다** — 체인 끝 1회만 쓰이는 서식이라 본문에 상시 두지 않는다.
- **워커가 받은 승인 필요 항목(태그·릴리즈 등)은 모아서 싣고 이 세션에서 실행하지 않는다** — 그 항목의 승인은 체인 승인에 들어 있지 않다.

## 하지 않는 것

- **파일 수정** — 산출물은 워커가 만든다. 이 세션이 고치면 워커의 `plan.md` 가 모르는 변경이 생긴다. 예외는 체인이 끝난 뒤의 인계 파일 삭제(`references/report.md`「인계 파일 정리」)와 병렬 병합 커밋(`references/parallel.md`「병합」)·코디네이터 검증의 부모 worktree `chain-parent-<N>`(`references/continuation.md`「코디네이터 검증」 — 만들고 지움)와 push(`references/chain-end-push.md`「체인 끝 push」)다.
- **멈춘 워커의 자동 재개** — 재개는 사용자가 「plan N부터」로 부른다. 중단·무관한 요청은 `references/interrupt.md`「사용자 중단」·「무관한 요청」 을 따른다. 사용자가 `escalation`·`failed` 로 멈춘 워커를 직접 이어 가게 했다고 알리면 `references/manual-resume.md`「직접 재개」 를, 멈춘 뒤 그 워커가 보낸 메일로 깨어났으면 같은 파일 「스스로 재개」 를 따른다. **멈춘 계획에 새 워커를 띄우는 선택지도 내지 않는다** — 새 워커는 계획을 처음부터 다시 실측해 앞 워커의 진척을 버린다. 새 워커는 사용자가 「plan N부터」로 부를 때만이다.

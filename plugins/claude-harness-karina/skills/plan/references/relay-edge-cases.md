# 중계 모드 — 드문 조건

> `relay-mode.md`「중계 모드」 의 트리거가 걸렸을 때만 해당 절을 읽는다 — 워커가 매번 읽는 중계 규칙에서 드문 조건에만 쓰는 규칙을 떼어 둔 자리다. `<CLI>` 와 `ask` 명령은 `relay-mode.md`「중계 모드」 의 것이다.

## 아키텍처 선언 부재

- **`AGENTS.md` 에 아키텍처 선언이 없으면 재진술 제약조건에 실린 선언을 쓰고, 거기도 없으면 `relay-mode.md`「중계 모드」 의 `ask` 로 묻는다** — `../SKILL.md` Step 1 은 그것을 Step 2 의 질문으로 확정하는데 중계 모드는 Step 2 를 건너뛰고, 코디네이터가 인터뷰에서 확정해 제약조건에 싣는다(`../../chain-plan/SKILL.md`「인터뷰」). `../../AGENTS-BOUNDARY.md`「AGENTS.md 최소 생성」이 말하는 「Step 2의 답」 자리도 이것이 대신한다.

## ask 만료

- **`ask` 를 보낸 뒤에는 turn 을 끝내고 Orca 가 답 메일로 깨울 때까지 다시 묻지 않는다** — 새로 `ask` 하면 같은 질문이 코디네이터에 둘 쌓인다. 깨우기가 `check` 명령을 가리키면 그것을 돌려 답을 읽는다. 질문 id 는 `ask` 결과의 메시지 id 다.
- **`ask` 가 오류를 출력하면(`ok:false`·비정상 exit 와 함께 낸 오류 출력) 같은 명령을 한 번만 다시 보내고(오류가 요청 ID 를 이름 대면 `--retry-request <id>` 로), 연속 두 번이면 `worker_done --outcome failed`(사유: 오류 원문 · 질문 id)로 멈춘다** — 즉시 끝나는 오류를 상한 없이 다시 보내면 기다림 없이 turn 만 돈다.
- **답이 몇 시간 늦어도 「코디네이터 무응답」 으로 멈추지 않는다** — 계획은 이 세션의 컨텍스트에 그대로 있고, 멈추면 체인이 새 워커로 계획을 처음부터 다시 돌린다(2026-10-13 Karina 레포 체인 plan 2 — 37분 뒤 무응답 정지 → 새 워커 재실행). 코디네이터가 죽었으면 사용자가 이 워커에서 끊는다. 이미 보낸 질문의 답을 기다리며 막혀야 하면 `ask --resume <질문 id> --wait --timeout-ms 1800000`(상한 30분)이고, 시간 초과는 질문을 열린 채 두므로 같은 명령으로 잇는다.
- **Orca 의 status 「Your coordinator stopped without answering your question and has no worker running for it. Decide it yourself …」 를 받아도 판단으로 메우지 않는다 — 열린 `ask` 가 있는 동안 구현·원격 실행·회차 끝 절차·`worker_done` 을 하지 않고 turn 을 끝내 답을 기다린다** — 코디네이터는 사용자 몫 질문을 넘기면 사용자 답을 기다리며 turn 을 끝내고, Orca 는 그것을 「답 없이 멈춤」 으로 알린다(같은 status 의 「If an answer comes later, it still reaches you」 대로 답은 나중에 온다). 2026-12-08 run_be134ec8e3e9 — plan 1·2 워커는 승인을 스스로 Y 로 채워 구현했고, plan 3 워커는 실제 설치 승인을 기다리다 마무리 뒤 `worker_done` 을 보내 dispatch 가 닫혀, 코디네이터가 옮긴 승인 답이 `dispatch_inactive` 로 닿지 못하고 이어받기 워커를 새로 띄웠다.

## 회차와 이어받기

- **중계 모드는 회차를 나누지 않는 것이 기본이다 — 그래도 나누면 남은 회차를 `worker_done` 의 `남은 일` 에 `[다음 회차]` 로 싣는다** — 워커 화면의 인계 프롬프트는 아무도 보지 않아, 거기만 두면 남은 회차가 사라진다. 코디네이터는 그 표식을 보고 같은 계획의 이어받기 워커를 띄운다(`../../chain-plan/references/continuation.md`「이어받기」).
- **이 계획의 남은 회차만 적는다 — spec `다른 회차:` 의 계획은 `[다음 회차]` 로 적지 않는다** — 그 계획은 체인이 따로 돌린다.
- **spec 머리(또는 args)에 `이어받기: <k>` 가 있으면 이어받기 워커다 — 작업 task 는 `실측 요지:` 항목뿐이고(인계 절은 같은 마무리 마지막 커밋으로 쓴다 — `relay-mode.md` 인계 절의 생략 조건 제외), 인계 절 이름은 `## plan <N> 이어받기 <k>` 다** — 원 계획의 나머지는 앞 워커가 이미 커밋했다.

## 실행 시점 승인

- **`karina:implement` 「멈추는 넷」의 「파괴적·외부 비가역 작업」(실행 시점 승인 항목)은 `failed` 대신 `ask` 로 승인을 요청한다 — 본문은 무엇을·왜·영향 범위·되돌리는 방법이다** — 코디네이터가 그것을 사용자에게 잇는다(`../../chain-plan/SKILL.md`「답하는 기준」). 답이 오기 전에는 구현·원격 실행·마무리·`worker_done` 을 하지 않는다(위 「ask 만료」). `Y` 면 실행한다. `N` 이면 실행하지 않고 그 항목에 의존하지 않는 task 를 끝낸 뒤, 의존 task 가 남으면 `--outcome failed`(사유: 거절된 항목·남은 task), 남지 않으면(태그·릴리즈 등) `succeeded` 의 `승인 필요 항목` 에 싣는다 — 미완인 계획 위에 다음 계획이 뜨지 않게 한다.
- **`karina:implement`「커밋」 의 시크릿 경고는 `../../implement/references/loop-exceptions.md`「시크릿 경고 오탐」 으로 먼저 가른다 — 명백한 오탐이면 묻지 않고 판정 줄을 남겨 진행하고, 그 밖이면 `failed` 대신 `ask` 로 묻는다. hook 경고는 비차단이라 그 커밋은 이미 끝나 있으니 본문은 경고 요지·대상 파일·커밋 SHA 다. `Y` 면 그대로 진행하고, `N` 이면 `git reset --soft HEAD~1` 로 되돌린 뒤 `--outcome failed`(사유: 시크릿 경고 — 대상 파일)로 보고한다** — 커밋할지는 사용자가 정한다(코디네이터 쪽 기준은 `../../chain-plan/references/user-relay.md`「사용자 몫」 ①).

## 사후 완료

- **`worker_done` 이 거절되면(`failed` 보고 뒤 사용자가 이 워커에서 이어 가게 해 끝까지 간 경우) 같은 본문 파일로 `<CLI> orchestration send --json --type status --subject '사후 완료 — plan <N>' --body-file <그 파일>` 을 보낸다(`--to` 없음 — 코디네이터로 간다)** — `failed` 로 정산된 배정은 `worker_done` 을 받지 않아, 코디네이터가 이 유형을 완료로 받는다(`../../chain-plan/references/manual-resume.md`「사후 완료」).

## 위임 경로를 바꿀 때

- **이 취급이 기대는 경로를 바꿀 때는 위임부터 다시 설계한다** — 지금 답은 Orca 가 이 세션에 넣는 메일(`ask` 의 답)로 온다(`../../chain-plan/references/spec-format.md`「spec 서식」 진행 2). 반면 Claude Code 기본 세션 간 메시지(`SendMessage`·agent teams)는 공식 문서상 다른 세션이 보낸 메시지를 사용자 동의로 세지 않는다(https://code.claude.com/docs/en/cross-session-messaging). 그래서 질문 경로를 그것으로 옮기면 위임·판정 답이 승인으로 통하지 않을 것으로 본다(추정 — 옮긴 뒤를 재보지 않았다).

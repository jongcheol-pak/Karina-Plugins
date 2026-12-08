# CLI 오류 응답 (`karina:chain-plan`)

> `../SKILL.md` 가 `<CLI>` 응답이 `ok: false` 일 때(「오류 응답」), `worker-start` 결과가 실패 단계(`failedStage`)를 내거나 시작을 증명하지 못했을 때(「시작 이상 응답」)만 이 파일을 연다. 코드의 뜻과 처방의 정본은 Orca 가이드(`<CLI> skills get orchestration` 과 그 `--reference references/recovery-and-cleanup.md`)이고, 여기는 그 처방을 체인 맥락에 맞춘 것이다.

## 오류 응답

- **판정은 `ok: false` 와 `code` 다** — 오류도 stdout 의 JSON 으로 온다.
- **가이드가 복구 동작을 정했고 코디네이터가 수행할 수 있는 코드는 그 동작을 따른다.**
  - `runtime_unavailable` — Orca 가 바쁘거나 재시작 중인 일시 상태다. 몇 초 뒤 다시 보낸다. 무언가를 바꾸는 명령은 다시 보내기 전에 이미 반영됐는지(`request-show`·`worker-list`·`task-list`) 보고, 오류가 요청 ID 를 이름 대면 `--retry-request <id>` 로 다시 보낸다 — 새 ID 로 보내면 워커·task 가 둘이 된다. `<CLI> open` 은 사용자 화면 위로 창을 띄우므로 재시도 수단으로 쓰지 않는다.
  - `runtime_access_denied` — 샌드박스가 연결을 막은 것이다. 같은 명령을 Bash 도구 `dangerouslyDisableSandbox: true` 로 다시 실행하고, 그 뒤의 `<CLI>` 는 처음부터 그렇게 실행한다. 샌드박스 밖에서도 같은 코드면 곧바로 멈춘다. Orca 를 열거나 재시작하지 않는다.
  - `invalid_argument` — 플래그를 고쳐 다시 보낸다. 같은 명령을 그대로 다시 보내지 않는다.
  - `send`·`reply`·`worker-start` 가 실패하면 CLI 가 출력한 것만 한다 — 스스로 다시 보내거나 새 ID 로 보내지 않는다(Orca 가이드 「Recipe」).
- **같은 명령에 위 복구를 해도 세 번째까지 오류면 멈춘다** — 수는 `../../implement/SKILL.md`「멈추는 넷」 4번의 것이다. 보고에 마지막 요청 ID 와 「명령이 이미 실행됐을 수 있다 — `worker-list` 로 확인」을 싣는다. 감독 없는 워커가 남았는지 사용자가 확인할 수단이 그것이다.
- **그 밖의 코드는 코드와 `error` 문장을 보고하고 멈춘다.** 응답이 이름 댄 워커·dispatch 는 `report.md` 「보고 서식」의 남은 워커 줄에 싣는다.
  - `circuit_broken` — 같은 Task 의 시작이 세 번 실패해 Task 가 실패로 닫혔다. 새 Run·Task 로 우회하지 않는다(Orca 가이드 recovery-and-cleanup 「User-directed recovery after the breaker」).
  - `dispatch_inactive`·`terminal_handle_stale` 등 — 이 세션이 받은 id 가 어긋났다. 이어 가면 상태 추적이 깨진다.
  - **예외 — `reply` 가 `dispatch_inactive` 면 그 워커가 답을 받기 전에 끝난 것이다. `<CLI> orchestration check --json` 으로 그 dispatch 의 `worker_done` 을 찾아 `../SKILL.md` 「워커 루프」 대로 처리한다 — `succeeded` 에 남은 일이 있으면 `continuation.md`「남은 일 판정」→「이어받기」 로 가고, 보내려던 답은 이어받기 spec `실측 요지:` 와 결정 기록에 싣는다. `worker_done` 이 없을 때만 위대로 보고하고 멈춘다** — 2026-12-08 run_be134ec8e3e9 plan 3 — 사용자 승인 답의 `reply` 가 `dispatch_inactive` 로 거절됐는데 워커는 이미 `worker_done`(succeeded, 남은 일 「승인 대기」)을 보낸 뒤였고, 이어받기 워커로 끝냈다.
- **`user-relay.md`「사용자에게 넘기기」 의 워커 통지 `send` 가 `ok:false` 면 다시 보내지 않고 멈추지 않는다** — 통지는 보완이고 답을 기다리는 규칙은 워커 쪽이 정본이라, 통지 실패로 체인을 세우면 사용자 질문이 묻힌다.
- **`<CLI> status --json` 이 연결하지 못하거나 `result.app.running` 이 `false` 고 `result.app.restarting` 이 없으면 Orca 미실행이다 — 실행은 사용자 몫이라 보고하고 멈춘다.**

## 시작 이상 응답

- **`worker-start` 가 실패하면 다시 보내지 않는다 — 결과의 `failedStage` 를 읽고 `<CLI> skills get orchestration --reference references/recovery-and-cleanup.md` 를 따른다** — 재시도는 원인이 바뀐 뒤 `--retry-of <dispatch id>` 로 같은 Task 에 한다. 원인이 사람이 답해야 하는 화면(trust·sign-in)이거나 `agent_readiness` 시간 초과(agent CLI 미설치)면 코디네이터가 고칠 수 없어 보고하고 멈춘다.
- **결과에 `next` 가 있으면 그것을 따른다.**
- **시작했는지 모르는 워커(`unverifiable` 생존·침묵)는 그것만으로 멈춤·재시도·정리하지 않는다 — `worker-show`·`worker-read` 로 살펴 살아 있으면 turn 을 끝내 Orca 의 깨우기를 기다리고, 그래도 가를 수 없으면 그 불확실을 보고하고 멈춘다** — 침묵·시간 초과·`unverifiable` 은 종료의 증명이 아니다(Orca 가이드 「Safety」).

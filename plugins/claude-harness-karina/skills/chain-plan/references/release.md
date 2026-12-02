# 닫기 (`karina:chain-plan` — succeeded 뒤)

> `../SKILL.md` 「워커 루프」가 `worker_done` 의 `succeeded` 를 받았을 때 이 파일을 연다 — 보고의 정본은 `worker_done` 본문이라 곧바로 그 워커를 닫는다(「닫기」) — 병렬 그룹은 병합 커밋 뒤다(`parallel.md`「닫기」). 워커는 인계·plan 커밋을 마친 뒤 최종 보고 텍스트보다 먼저 `worker_done` 을 보내므로, 닫으면 잘리는 것은 아무도 다시 읽지 않는 화면 텍스트뿐이다. `continuation.md` 의 이어받기·`resume.md`「재개」·사후 완료 status(`manual-resume.md`「사후 완료」)도 「닫기」 를 쓴다. 종료 단계(정산·휴면·파괴)의 정본은 `<CLI> skills get orchestration --reference references/worker-teardown.md` 다.

## 닫기

- **병렬 그룹의 워커는 `parallel.md`「병합」 의 병합 커밋이 끝난 뒤에 닫고, 그 워커의 마지막 dispatch(병합 준비를 재배정했으면 그 dispatch)로 닫는다** — 충돌을 그 워커에 되돌려야 할 수 있다(`parallel.md`「닫기」).
- **`worker_done` 이 정산한 워커는 Orca 가 쉬는 동안 스스로 닫는다 — `worker-list --environment local --run <Run id> --json --full` 에서 그 행에 `next` 가 있으면 그것을 따르고, 없으면 끝이다** — 같은 worktree 의 열린 워커가 다음 워커와 한 폴더를 함께 고치지 않도록 남은 것만 닫는다.
- **열어 둔 워커(`worker-keep-open` 했거나 새 worktree 라 `keepOpenByDefault`)는 `worker-release --dispatch <id>` 로 닫는다 — 결과가 `retained`(사용자가 열어 둔 것)면 닫지 않는다** — 사용자의 열어 두기를 거스르지 않는다. 그 워커는 보고의 남은 워커 줄에 「입력하지 말고 닫을 것 — 같은 폴더에서 다음 워커가 돈다」와 함께 싣는다 — 옛 세션은 같은 워킹트리에 살아 있어, 거기에 입력하면 두 세션이 한 폴더를 함께 고친다.
- **`release_pending` 은 Orca 가 나중에 다시 시도하므로 기다리지 않고 다음으로 간다. `release_unknown` 이면 `worker-show` 로 본 뒤 `--retry-request` 없이(새 요청 ID 로) `worker-release` 를 한 번 더 보낸다 — `terminal close` 로 넓게 닫지 않는다.**
- **그래도 닫히지 않으면 멈추지 않고 그 워커를 남은 워커 줄에 싣고 `../SKILL.md` 「워커 루프」 의 succeeded 이후 순서(병렬 밖이면 `continuation.md`「코디네이터 검증」 부터)로 간다** — 정산은 이미 끝나 Task 는 `completed` 다. 닫기는 자원 정리라 체인을 세울 이유가 아니다.

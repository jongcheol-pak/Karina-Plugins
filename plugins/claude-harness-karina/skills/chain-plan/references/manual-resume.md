# 멈춘 워커의 직접 재개 (`karina:chain-plan`)

> `../SKILL.md` 가 세 자리에서 이 파일을 연다 — 체인이 `escalation`·`failed` 로 멈춘 뒤 사용자가 그 계획의 워커를 직접 이어 가게 했다고 알릴 때(「하지 않는 것」 → 「직접 재개」), 멈춘 뒤 그 워커가 보낸 메일로 Orca 가 이 세션을 깨웠을 때(「스스로 재개」), 그리고 「워커 루프」가 제목이 `사후 완료 — ` 로 시작하는 `status` 를 받았을 때(「사후 완료」)다. 사용자가 「멈춰」로 멈춘 체인은 여기가 아니라 `interrupt.md`「사용자 중단」 이다.

## 직접 재개

- **사용자가 「plan <N> 워커 재개」처럼 멈춘 워커를 이어 가게 했다고 알리면, 멈춘 그 dispatch 를 다시 진행 중으로 보고 `../SKILL.md` 「워커 루프」로 돌아간다 — 그 뒤 그 워커의 메일은 그 루프 규칙대로 처리한다** — 사용자가 부른 재개라 「하지 않는 것」이 금지한 자동 재개가 아니다. 멈춘 것으로 두면 워커의 질문·승인 `ask` 에 아무도 답하지 않아 워커가 그 질문에서 계속 기다린다(2026-10-08 Karina 레포 체인).
- **`failed` 로 멈췄던 dispatch 면 먼저 `<CLI> orchestration check --json` 을 한 번 돌려, 이미 와 있는 배치를 「워커 루프」 규칙대로 처리한다(사후 완료면 아래 「사후 완료」)** — 워커가 재개 알림보다 먼저 끝났을 수 있다.
- **`ok: false` 면 `cli-errors.md`「오류 응답」 을 따른다.**
- **재개한 체인이 끝나거나 다시 멈추면 보고는 `report.md`「보고 서식」 을 처음부터 다시 채운다** — 앞서 낸 멈춤 보고는 그 시점의 것이라, 덧붙이면 끝난 계획이 멈춘 채로 남아 보인다.

## 스스로 재개

- **`escalation` 으로 멈춘 뒤 그 워커의 메일이 이 세션을 깨웠으면 「plan <N> 워커가 스스로 이어 가 보낸 <메시지 유형>을 받아 체인을 잇는다」를 한 줄 알리고, 사용자가 「직접 재개」를 알린 것과 같이 `../SKILL.md` 「워커 루프」로 돌아가 그 메일을 그 규칙대로 처리한다** — `succeeded` 면 닫기·코디네이터 검증·다음 계획, `question` 이면 답하고, `failed` 면 `worker-keep-open` 하고 멈춘다. 2026-10-29 Karina 레포 체인 plan 10 은 멈춤 뒤 워커가 `worker_done` 을 보냈지만 받을 자리가 없어 사용자가 말할 때까지 체인이 섰다.
- **이것은 「하지 않는 것」의 자동 재개가 아니다** — 코디네이터는 워커를 다시 움직이지 않았고, 워커가 스스로 보낸 것을 받을 뿐이다.
- **한 배치에 `runId` 가 다른 메시지가 섞였으면 그 메시지는 처리하지 않고 요지만 한 줄 알린다** — 앞 Run 의 메일도 이 세션을 깨운다(Orca coordinator-loop 「Several Runs」).
- **사용자가 「멈춰」로 중단한 뒤면 여기가 아니라 `interrupt.md`「사용자 중단」 이고, 체인이 끝나거나 다시 멈출 때의 보고는 위 「직접 재개」 마지막 불릿과 같다.**

## 사후 완료

- **`status` 의 제목이 `사후 완료 — plan <N>` 이면 `--body` 를 그 계획의 `worker_done`(succeeded) `--body` 로 받는다** — `failed` 로 정산된 배정에는 `worker_done` 이 거절돼, 워커가 같은 본문을 이 유형으로 보낸다(`../../plan/references/relay-edge-cases.md`「사후 완료」).
- **순서는 셋이다 — ① `<CLI> orchestration task-update --json --id <task id> --status completed --result '<결과 줄>'` ② `release.md`「닫기」 ③ 「워커 루프」의 succeeded 이후(병렬 밖이면 `continuation.md`「코디네이터 검증」 을 먼저 하고, `남은 일` 이 「없음」이 아니면 `continuation.md`「남은 일 판정」, 아니면 다음 계획)** — ① 을 빼면 뒤 task 가 `--deps` 로 `failed` task 에 걸려 `worker-start` 가 `deps_not_ready` 로 막힌다. 응답의 `offTable: true` 는 표 밖 전이(failed → completed)를 알릴 뿐 정상이다. ② 는 `failed` 때 `worker-keep-open` 한 워커라 `release.md`「닫기」 의 열어 둔 워커 갈래로 닫힌다.
- **병렬 그룹의 계획이면 ③ 대신 `parallel.md`「중단·이어받기·사후 완료」 를 따른다** — 다음 계획 전에 그 worktree 브랜치를 병합해야 한다.
- **`ok: false` 는 `cli-errors.md`「오류 응답」 을 따르고, 복구되지 않으면 보고하고 멈춘다.**
- **보고의 그 plan 결과에 `사후 완료` 를 적고, `report.md`「인계 파일 정리」 에서는 succeeded 로 센다** — 계획은 끝까지 갔고, 실패로 닫힌 것은 보고 경로뿐이다.

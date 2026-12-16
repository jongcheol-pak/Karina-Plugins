# 완료 리뷰의 전사 대조

> `final-review.md`「절차」 가 전사 요약을 넘긴 완료 리뷰에서만 읽힌다 — `completion-reviewer` 가 이 절대로 지적하고, 호출자는 `final-review.md`「필터 패스」 로 거른다.

## 전사 대조

`completion-reviewer` 가 전사 요약 경로를 받았을 때 이 절대로 본다. 출처는 pstack show-me-your-work 「Audit the log against the transcript」 다 — 고정 위치 `https://github.com/cursor/plugins/blob/ae5650febf4320793844c12c4adaa937f417f8da/pstack/skills/show-me-your-work/SKILL.md` · *"A fork, pivot, or abandoned approach that shaped the work but isn't logged is a gap. Add it."*

- **대조 범위는 요약의 마지막 plan 진입 표지 뒤에 오는 첫 implement 진입 표지 뒤다 — plan 표지가 없으면 첫 implement 표지 뒤, 둘 다 없으면 전체** — 표지는 `T: Skill karina:<이름>` 줄과 `<command-name>/karina:<이름>` 이 든 `U:` 줄이다. 그 앞의 인터뷰 결정은 plan Decisions·인터뷰 줄이 담고, 마지막 implement 표지에서 자르면 정지 뒤 재발동한 회차의 앞 구간이 빠진다.
- **지적 대상은 `A:` 줄의 갈림길 선택·방향 전환·버린 접근과 `T: Bash` 의 되돌림 명령(`git restore`·`git checkout --`·`git revert`·`git reset`) 가운데 Progress Log `판정:`·`판정(정정):` 줄이나 plan Decisions 에 짝이 없는 것이다** — plan task 를 그대로 수행한 단계·기계적 재시도·이미 판정 줄이 있는 것은 대상이 아니다. 판정 줄은 실행 세션만 쓰고 최종 보고가 그 줄을 옮겨 실으므로, 짝이 없는 결정은 리뷰도 보고도 지나지 않고 사라진다.
- **반대 방향도 본다 — 대조 범위 안 Progress Log `판정:` 줄 가운데 요약에 대응이 없는 것(그 갈림길의 `A:` 줄·명령이 없다)을 지적한다** — 전사에 없는 판정 줄은 사후에 지어낸 근거라, 사용자는 일어나지 않은 결정을 검토하게 된다. pstack show-me-your-work *"Check that every row maps to a real decision or action."*(같은 고정 위치). 줄 근거(sha·파일:줄)의 실재를 기계로 재는 것은 아니다(`docs/decisions.md` 2026-12-09 기각) — 결정이 전사에 있었는가만 본다.
- **등급은 MINOR 이고, 근거 칸에 요약 줄 원문을 인용한다** — 산출물이 아니라 기록이 빠진 것이라 완료를 막지 않는다. 인용이 없으면 호출자가 그 갈림길을 찾지 못한다.
- **대조 범위 안 `TIMER:` 줄(검증 응답 뒤에도 끄지 않은 시한 타이머 — `screen-scenarios.md`「화면 시나리오 실행」 위반)도 인용해 MINOR 로 지적한다** — 타이머는 이미 끝나 고칠 파일이 없어 호출자는 필터 패스 ⓑ 로 버린다.
- **위 대조 범위 안에 `A: [한글 없음]` 줄이 있으면 그 줄을 인용해 MINOR 로 지적한다 — 요약 머리 `# 한글 없는 A:` 는 세션 전체 수라 판정에 쓰지 않는다** — 한 세션에서 회차가 여럿 돌면 앞 회차·plan 단계의 줄까지 세어 오탐한다. `../SKILL.md`「진행 중 사용자와의 소통」 의 「상태 메모·진행 안내도 한글로」 를 어긴 줄이다. 표지는 응답 언어 hook 의 교정·차단을 받지 않은 메모에만 붙는다 — 교정(다음 셸·쓰기 호출)·차단·Stop 고쳐 쓰기 줄이 뒤따른 메모는 요약 스크립트가 표지하지 않는다. 호출자는 필터 패스 ⓑ 로 버린다(이미 나간 메모라 고칠 파일이 없다).
- **대조 범위 안 `SLOW: Bash` 줄에 같은 검증 명령이 2회 이상이거나 task 검증 출력에 경고·0 이 아닌 종료 코드가 있는데 Progress Log `도구 점검:`·`판정:` 줄에 그 처리(고친 커밋 · 느림의 대장 등재 줄 · 경고가 대상이 아닌 근거)가 없으면 그 줄을 인용해 MINOR 로 지적한다** — 도구 점검 단계(`final-review.md`「완료 순서」)를 건너뛴 회차를 잡는 자리이고, 호출자는 필터 패스 ⓐ 로 그 도구를 고친다.
- **호출자는 필터 패스 ⓐ 로 빠진 판정 줄을 Progress Log 끝에 덧붙이고 줄 끝에 `(완료 리뷰 전사 대조)` 를 단다 — 앞 줄을 고쳐 쓰지 않는다** — *"Correct the log, not the story."* 사후에 붙였다는 표지가 있어야 그 자리에서 쓴 판정과 갈린다.


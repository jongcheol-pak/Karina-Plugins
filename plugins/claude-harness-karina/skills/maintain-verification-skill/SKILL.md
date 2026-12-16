---
name: maintain-verification-skill
description: 프로젝트 검증 스킬의 기능 지도를 앱 변경에 맞춰 다시 맞추고, 모든 기능을 실제로 조작해 증명된 수정만 낸다.
disable-model-invocation: true
---

# Maintain a verification skill

> 출처는 Cursor pstack 의 maintain-verification-skill 이다 — 고정 위치 `https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/maintain-verification-skill/SKILL.md`. Copyright (c) 2026 Lauren Tan · MIT(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/LICENSE`). 원문 문장은 영문 그대로 두고 karina 가 더하거나 바꾼 것만 한글로 쓴다. 옮기며 대상 위치를 Claude Code 프로젝트 스킬로, 원문의 PR 하나를 karina 의 기본 브랜치 커밋·push(`../implement/references/push-flow.md`)로 바꿨고, 기능 파일마다 하나씩 띄우던 서브에이전트를 기능이 적으면 하나로 묶으며, `AGENTS.md` `UI 경로` 줄 선언·점검(7번)을 더했다.

A feature map rots the moment the app changes. 이 스킬은 `/karina:create-verification-skill` 이 만든 스킬(또는 기능 지도를 가진 다른 프로젝트 검증 스킬)의 유지 루프다. **The unit of rigor is the feature, not every sentence: cover every feature file from source and exercise every feature live, without terminalising every bullet.**

## 결과

Pick one, and say which:

- **clean** — every feature got source and live coverage; nothing worth shipping. — 지도 커밋도 없다(7번 커밋은 별개다).
- **changed** — 증명된 문서·하네스·지도 수정을 지도 커밋 하나로 낸다(원문의 PR 하나 대신).
- **blocked** — coverage could not finish or a proven fix could not ship safely. Say exactly what blocked it.

## 편집 범위

**Only edit the verification skill's own directory (its SKILL.md, features/, and any harness scripts it owns).** — 하네스 스크립트는 `helpers/` 아래다. 예외는 7번의 `AGENTS.md` `UI 경로` 줄 하나다 — 지도 커밋과 따로 경로 한정 커밋으로 낸다. **Never edit product code during a run: a behavior the map describes that the app no longer does is either doc drift (fix the map) or a product regression (report it, don't paper over it in docs).**

## 진행

0. **대상을 찾는다** — 본문에 Launch·Drive 절과 기능 지도를 가진 프로젝트 스킬(보통 `.claude/skills/verify-*/`, `AGENTS.md` 의 `Verify (앱 조작)` 줄이 가리키는 것)이다. **Several candidates → ask which one; none → stop and point at `/create-verification-skill` instead of inventing a target.** — karina 에서는 `/karina:create-verification-skill` 이다.
1. **색인을 정리한다** — 지도 `features/README.md` 를 읽고 같은 폴더의 파일과 대조한다. **Fix missing, extra, duplicate, or dead entries. Lightweight; no generated inventory.** 「닿는 코드」 열의 경로는 3번 대조 뒤 2번이 돌려준 소스 진입점·화면 파일로 고친다.
2. **소스 웨이브** — 기능 파일을 읽기 전용 `Explore` 서브에이전트에 나눠 맡긴다 — 기능이 많을 때만 여러 개를 **한 메시지에서 동시에** 띄우고, 적으면 하나에 묶어 생성 수를 낮게 둔다. 웨이브 전후 작업 트리 확인은 `../READONLY-SUBAGENTS.md`「호출 전후 확인」 대로다. *"Each explains "how does this user-facing feature work?" from source, flags likely doc drift with citations, and returns one concise live-verification recipe."* **Children never drive the app and never edit files.** 반환 형태: 기능 요약 / 소스 진입점 / 화면 파일(그 기능의 화면을 그리는 소스 — 무엇이 그리는지 인용 근거와 함께) 또는 없음 / 드리프트 후보 또는 없음 / 조작법 하나. 화면 파일은 7번의 `UI 경로` 후보와 점검 입력이다 — 소스 진입점은 화면을 그리지 않는 파일일 수 있어 쓰지 않는다.
3. **Reconcile.** **Every feature file has a returned summary. Merge overlapping recipes into as few app states as practical. Spot-check cited drift; don't re-prove clean claims. Sweep recent churn for user-facing surfaces missing from the map — require a concrete source path before calling one missing.** — 최근 변경은 `git log` 로 훑는다.
4. **Live pass.** **Required even when source looks clean. The coordinator owns all driving; follow the verification skill's own launch model — one long-lived instance driven serially for servers and UIs, or a fresh isolated session per drive for short-lived CLIs (the skill's Launch section decides, not this one). Exercise every feature at least once, and hold three invariants the whole pass, whatever the failure:** — coordinator 는 이 세션이다.
   - **(1) never drive an instance you haven't health-checked since it last did something surprising — doctor before first drive, doctor on each fresh session where sessions are the unit, doctor again after any failed drive, and where doctor can't see the failure (a wedged UI state on a healthy process), reset to a known state or relaunch rather than hoping**
   - **(2) evidence captured so far survives every cleanup, checked at its named location, not assumed**
   - **(3) nothing a drive started outlives that drive's usefulness — failed-iteration residue is cleaned whether the session is stuck, exited, or shared (for a shared instance, clean the residue, not the instance)**
   - **A doctor failure caused by skill drift is drift: fix it under edit scope and retry once — restart whatever the fix invalidated, nothing more — before calling the pass `blocked`.**
   - **A feature that can't be reached is `verified-unreachable` only with the concrete prerequisite (auth, entitlement, OS, external state) and the route attempted; if the map omits that prerequisite, that's drift.**
   - **Any harness fix from triage gets re-driven live before it ships. Final teardown happens after the last drive of the run — including those re-proofs — so nothing outlives the run (evidence stays, per the skill).**
5. **Triage.** **Wrong or missing user-POV description → doc drift, fix it. Working behavior the harness can't drive → harness gap, fix it; a harness fix follows the same helpers rule as generation (scripts executable, invocation documented in the skill body).** — karina 생성 규칙은 `helpers/` 아래 · 되풀이된 일회용 조작 스크립트는 제어 CLI 로 승격까지다. 촬영 헬퍼가 생성 때의 촬영 기준(스크린샷 한 장 = 호출 한 번 · 앱 창 단위 · JSON 출력)을 따르지 않아도 **하네스 공백** → 고친다. Doctor·Cleanup 이 생성 스킬 2단계의 빌드 일치 셋(`build-matches-head`·`tree-unchanged-since-launch`·`exe-not-rebuilt-since-launch`)·자식 프로세스 규칙을 따르지 않거나, 앱이 격리 불가인데 Launch·Drive 가 `../create-verification-skill/references/drive-recipes.md`「격리 불가 앱 (단일 인스턴스 · 공유 데이터 폴더 · 같은 이름의 실사용 판)」 을 따르지 않아도 **하네스 공백** → 고친다. **App behavior that's actually broken → product gap; record it for the user, keep it out of this PR.** — 이 PR 은 karina 에서 지도 커밋이다. 「변경 검증」 절이 `../create-verification-skill/SKILL.md` 2단계의 형식(화면 시나리오 입력 · 레포 루트를 인자로 받는 Launch)을 따르지 않으면 **형식 드리프트** → 그 형식으로 고치고, 고친 Launch 는 4 의 실제 조작에서 다른 worktree 경로로 한 번 돌려 증명한다 — 옛 형식이면 `karina:implement` 가 계획의 시나리오를 그 스킬로 돌리지 못한다. Evidence 위치가 `../TEMP-FILES.md` 보관 루트의 `verify\<app>\<실행 id>\`(`%LOCALAPPDATA%\karina-plugin\…`)가 아니면(예: `%TEMP%/verify-<app>/` · 임시 루트 아래의 `verify\<app>\`) 이것도 **형식 드리프트** → 그 위치로 고친다 — 옛 위치는 세션 시작 정리가 보지 않아 증거가 쌓이거나, OS 임시 파일 정리가 기한 전에 지운다. Launch 가 이미 Launch 기록이 있는 실행 폴더를 다시 쓰면(같은 실행 id 재사용을 거부하지 않으면) 이것도 **형식 드리프트** → 거부하게 고친다 — 다른 실행 증거가 한 폴더에 섞인다. 색인에 「닿는 코드」 열이 없어도(`../create-verification-skill/SKILL.md` 3단계) **형식 드리프트** → 2번의 소스 진입점·화면 파일로 그 열을 채운다 — 없으면 「입력 없음」 변경 검증이 기능을 고를 근거가 없다. 스킬 본문 어디든(전제·변경 검증 등) BASE 빌드·BASE worktree 로 다시 Launch 해 같은 조작을 도는 절차나 그것을 전제한 참조(괄호로 단 BASE 대조 표지 등)가 남아 있어도 **형식 드리프트** → 지운다 — 시나리오는 HEAD 에서만 돈다(`../implement/references/screen-scenarios.md`「화면 시나리오 실행」). 같은 작업 트리의 편집 전 기준선 촬영과 바뀐 파일을 고르는 `git diff --name-only <BASE>...HEAD` 는 대상이 아니다.
6. **내거나 멈춘다** — changed 면 고친 파일을 모두 다시 읽은 뒤:
   - 브랜치를 바꾸지 않고 `git add -- .claude/skills/verify-<app>` 뒤 경로 한정 로컬 커밋 `git commit -m "문서: 검증 스킬 verify-<app> 지도 보정" -- .claude/skills/verify-<app>` 를 한다(`add` 가 없으면 색인 정리·하네스 공백 수정이 새로 만든 파일이 커밋에서 빠진다 · `git check-ignore -q --no-index .claude/skills/verify-<app>/SKILL.md` 가 0 이면 그 폴더가 무시 경로인데 `add -f` 로 추적된 것이라 `git add -f --` 를 쓴다 — `--no-index` 가 없으면 추적된 파일은 늘 1 이 나온다(2026-10-18 실측)). 커밋 본문에 덮은 기능 수와 실제로 조작한 기능을 적는다.
   - 그 뒤 `../implement/references/push-flow.md`「기본 브랜치 push」 의 push 만 하고 보고한다 — 진행 중 `plan.md` 가 있으면 push 하지 않고 그 회차 끝에 함께 간다. **`git rev-list --count origin/<기본>..HEAD` 가 이번 실행이 만든 커밋 수(6·7번 합 — 7번이 커밋하면 push 는 7번 뒤 한 번)와 같을 때만 push 하고, 아니면 push 하지 않고 `건너뜀 — 미push 커밋 <N>개` 로 보고한다** — 이 push 는 push 전 확인(`../implement/references/push-flow.md`)을 거치지 않아, 보류된 미push 커밋이 남아 있으면 함께 공개된다.
   - clean·blocked 는 지도 커밋이 없다 — 결과와 덮은 범위를 정직하게 보고한다.
7. **`AGENTS.md` 의 `UI 경로` 줄을 결과와 무관하게 맞춘다 — 줄이 있든 없든 먼저 `git status --porcelain -- AGENTS.md` 를 보고, 비어 있지 않으면 고치지도 커밋하지도 않고 보고한다** — 경로 한정 커밋도 그 파일의 다른 미커밋 변경까지 담는다. **보고에는 그 미커밋 변경이 지운 등록 줄을 아래 블록(`AGENTS.md` 폴더에서 돌린다)으로 재서 싣는다 — HEAD 에만 있는 `- **라벨**:` 마다 `removed <라벨>` 이다** — 등록 줄이 말없이 사라지면 계획 검사·검증 경로가 꺼진 것을 아무도 모른다(2026-11-17 Karina — 미커밋 변경이 `UI 경로`·`Test (감사)` 를 지웠다).
     ```powershell
     [Console]::OutputEncoding = [Text.UTF8Encoding]::new()
     $rx = '^- \*\*(.+?)\*\*:'
     $head = @(git show HEAD:./AGENTS.md | ForEach-Object { if ($_ -match $rx) { $Matches[1] } }) | Sort-Object -Unique
     $now = @(Get-Content -LiteralPath AGENTS.md -Encoding utf8 | ForEach-Object { if ($_ -match $rx) { $Matches[1] } }) | Sort-Object -Unique
     $head | Where-Object { $_ -notin $now } | ForEach-Object { "removed $_" }
     ```
   - **줄이 없으면 2번이 돌려준 화면 파일을 `(진입점)` 후보로, `../create-verification-skill/SKILL.md`「5. 등록하고 유지 루프를 안내한다」 의 「`karina:record-project-fact` 로 `AGENTS.md` 의 `Verify (앱 조작)` 줄에 … 적는다」 항목의 `UI 경로` 후보·확정 절차로 더하고 `git commit -m "설정: UI 경로 선언" -- AGENTS.md` 로 경로 한정 커밋한다(push 는 6번과 같다)** — 이 줄이 생기기 전에 만든 검증 스킬의 레포는 계획 검사가 화면 줄 없는 UI 수정을 잡지 못한다.
   - **줄이 있으면 `$entries` 에 2번이 돌려준 화면 파일 경로(`AGENTS.md` 폴더 기준)를 담고 아래 블록을 `AGENTS.md` 폴더에서 돌린다 — `stale <패턴>` 은 맞는 파일이 없는 패턴, `missing <경로>` 는 어느 패턴에도 안 걸리는 화면 파일, `unbacked <패턴>` 은 화면 파일이 하나도 안 걸리는 패턴이다(`$entries` 가 비면 내지 않고, `stale` 과 겹쳐 내지 않는다). 출력이 있으면 create 의 같은 후보·확정 절차로 넘기되 `stale`·`missing` 은 고칠 후보로, `unbacked` 는 「화면 코드인지 · 지도에 없는 화면인지」 확인만 받아 자동으로 빼지 않는다. 사용자가 확정한 값으로 줄을 고쳐 `git commit -m "설정: UI 경로 갱신" -- AGENTS.md` 로 경로 한정 커밋하고, 출력이 없거나 고치지 않기로 하면 손대지 않는다** — 확정 뒤 아무도 줄을 다시 재지 않으면 정적 자산 패턴이 남고 새 화면 폴더가 빠진다(Karina 2026-11-16 `assets/character/*` 확정 · 화면 파일 10개 미포함). `missing` 이 잡는 범위는 지도에 있는 기능의 화면 파일이고, 지도가 덮지 않는 화면 폴더는 `unbacked` 로만 드러난다. 판정은 `-like` 로 계획 검사(`../plan/scripts/check-plan.ps1`)와 같다.
     ```powershell
     [Console]::OutputEncoding = [Text.UTF8Encoding]::new()
     $v = (Select-String -LiteralPath AGENTS.md -Pattern '^- \*\*UI 경로\*\*:\s*(.*)$' -Encoding utf8).Matches[0].Groups[1].Value
     $pats = @([regex]::Matches($v, '`([^`]+)`') | ForEach-Object { $_.Groups[1].Value.Replace('\', '/') })
     $files = @(git -c core.quotepath=off ls-files)
     $stale = @($pats | Where-Object { $p = $_; -not @($files | Where-Object { $_ -like $p }).Count })
     $stale | ForEach-Object { "stale $_" }
     foreach ($e in $entries) { if (-not @($pats | Where-Object { $e -like $_ }).Count) { "missing $e" } }
     if (@($entries).Count) { $pats | Where-Object { $p = $_; $p -notin $stale -and -not @($entries | Where-Object { $_ -like $p }).Count } | ForEach-Object { "unbacked $_" } }
     ```

Keep concise run notes (features covered, unreachable prerequisites, confirmed drift, outcome) in a scratch location; don't commit them. — 위치는 `../TEMP-FILES.md` 의 `scratch\` 다.

## 보고

결과(clean · changed · blocked — blocked 면 막은 것) · 대상 스킬 경로 · 기능 수와 실제로 조작한 기능 · `verified-unreachable` 과 그 전제 · 고친 드리프트·하네스 공백 · 사용자에게 넘기는 제품 공백 · 7번 결과(`UI 경로` 커밋 sha · 점검 출력과 사용자 결정 · 미커밋으로 멈췄으면 `removed` 줄) · 커밋 sha 와 push 결과(또는 건너뛴 사유). 문장은 `../WRITING.md` 를 따른다.

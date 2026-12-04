---
name: maintain-verification-skill
description: 프로젝트 검증 스킬의 기능 지도를 앱 변경에 맞춰 다시 맞춘다 — 기능마다 소스를 읽고 모든 기능을 실제로 조작해, 증명된 수정만 지도 커밋 하나로 낸다. 사용자 호출 전용.
disable-model-invocation: true
---

# Maintain a verification skill

> 출처는 Cursor pstack 의 maintain-verification-skill 이다 — 고정 위치 `https://github.com/cursor/plugins/blob/ae5650febf4320793844c12c4adaa937f417f8da/pstack/skills/maintain-verification-skill/SKILL.md`. Copyright (c) 2026 Lauren Tan · MIT(`https://github.com/cursor/plugins/blob/ae5650febf4320793844c12c4adaa937f417f8da/pstack/LICENSE`). 한글로 옮기며 대상 위치를 Claude Code 프로젝트 스킬로, 원문의 PR 하나를 karina 의 기본 브랜치 커밋·push(`../implement/references/push-flow.md`)로 바꿨고, 기능 파일마다 하나씩 띄우던 서브에이전트를 기능이 적으면 하나로 묶으며, `AGENTS.md` `UI 경로` 줄 선언·점검(7번)을 더했다.

기능 지도는 앱이 바뀌는 순간 낡는다(*"A feature map rots the moment the app changes."*). 이 스킬은 `/karina:create-verification-skill` 이 만든 스킬(또는 기능 지도를 가진 다른 프로젝트 검증 스킬)의 유지 루프다. 엄밀함의 단위는 문장이 아니라 **기능**이다 — 모든 기능 파일을 소스로 덮고 모든 기능을 실제로 조작하되, 불릿 하나하나를 터미널로 재지는 않는다.

## 결과

셋 중 하나를 고르고, 어느 것인지 말한다.

- **clean** — 모든 기능이 소스와 실제 조작으로 덮였고 고칠 것이 없다. 지도 커밋도 없다(7번 커밋은 별개다).
- **changed** — 증명된 문서·하네스·지도 수정을 지도 커밋 하나로 낸다.
- **blocked** — 덮기를 끝내지 못했거나 증명된 수정을 안전하게 내지 못했다. 무엇이 막았는지 정확히 말한다.

## 편집 범위

**검증 스킬 자기 폴더만 고친다** — 그 SKILL.md · `features/` · 그 스킬이 가진 `helpers/` 스크립트. 예외는 7번의 `AGENTS.md` `UI 경로` 줄 하나다 — 지도 커밋과 따로 경로 한정 커밋으로 낸다. 실행 중에 제품 코드를 고치지 않는다 — 지도가 적은 동작을 앱이 더는 하지 않으면, 그것은 지도 드리프트(지도를 고친다)이거나 제품 회귀(보고하고, 문서로 덮지 않는다)다.

## 진행

0. **대상을 찾는다** — 본문에 Launch·Drive 절과 기능 지도를 가진 프로젝트 스킬(보통 `.claude/skills/verify-*/`, `AGENTS.md` 의 `Verify (앱 조작)` 줄이 가리키는 것)이다. 후보가 여럿이면 어느 것인지 묻고, 없으면 대상을 지어내지 않고 멈춰 `/karina:create-verification-skill` 을 안내한다.
1. **색인을 정리한다** — 지도 `features/README.md` 를 읽고 같은 폴더의 파일과 대조해 빠진 항목·남는 항목·중복·죽은 링크를 고친다. 「닿는 코드」 열의 경로는 3번 대조 뒤 2번이 돌려준 소스 진입점·화면 파일로 고친다. 가볍게 — 따로 목록을 생성하지 않는다.
2. **소스 웨이브** — 기능 파일을 읽기 전용 `Explore` 서브에이전트에 나눠 맡긴다 — 기능이 많을 때만 여러 개를 **한 메시지에서 동시에** 띄우고, 적으면 하나에 묶어 생성 수를 낮게 둔다. 웨이브 전후 작업 트리 확인은 `../READONLY-SUBAGENTS.md`「호출 전후 확인」 대로다. 각자 「이 사용자 기능이 소스에서 어떻게 동작하는가」를 설명하고, 인용과 함께 드리프트로 보이는 곳을 짚고, 실제 조작용 조작법 하나를 돌려준다. **서브에이전트는 앱을 조작하지 않고 파일을 고치지 않는다.** 반환 형태: 기능 요약 / 소스 진입점 / 화면 파일(그 기능의 화면을 그리는 소스 — 무엇이 그리는지 인용 근거와 함께) 또는 없음 / 드리프트 후보 또는 없음 / 조작법 하나. 화면 파일은 7번의 `UI 경로` 후보와 점검 입력이다 — 소스 진입점은 화면을 그리지 않는 파일일 수 있어 쓰지 않는다.
3. **대조한다** — 모든 기능 파일에 요약이 돌아왔는지 본다. 겹치는 조작법은 가능한 한 적은 앱 상태로 합친다. 인용된 드리프트는 표본으로 확인하고, 깨끗하다는 주장은 다시 증명하지 않는다. 최근 변경 이력(`git log`)에서 지도에 없는 사용자 표면을 훑되, 빠졌다고 부르려면 구체적인 소스 경로가 있어야 한다.
4. **실제 조작** — 소스가 깨끗해 보여도 **반드시** 한다. 조작은 이 세션 하나가 맡고, 검증 스킬 자신의 Launch 모델을 따른다 — 서버·UI 는 오래 사는 인스턴스 하나를 차례로, 수명이 짧은 CLI 는 조작마다 격리된 새 세션(어느 쪽인지는 그 스킬의 Launch 절이 정한다). 모든 기능을 적어도 한 번 조작하고, 어떤 실패가 나든 불변식 셋을 지킨다.
   - **놀라운 일이 있은 뒤에는 Doctor 를 다시 돌리기 전까지 그 인스턴스를 조작하지 않는다** — 첫 조작 전, 세션이 단위면 새 세션마다, 조작이 실패한 뒤마다 Doctor 를 돈다. Doctor 가 못 보는 실패(프로세스는 정상인데 UI 가 끼인 상태)면 기대하지 말고 알려진 상태로 되돌리거나 다시 띄운다.
   - **이번 실행이 남긴 증거는 어떤 정리 뒤에도 남는다** — 가정하지 말고 그 이름 댄 위치에서 확인한다.
   - **조작이 띄운 것은 그 조작이 쓸모를 다한 뒤 남지 않는다** — 세션이 끼었든 끝났든 공유든, 실패한 시도의 잔여를 치운다(공유 인스턴스는 인스턴스가 아니라 잔여를 치운다).
   - Doctor 가 스킬 드리프트 때문에 실패하면 그것도 드리프트다 — 편집 범위 안에서 고치고, 그 수정이 무효로 만든 것만 다시 띄워 한 번 더 시도한 뒤에야 `blocked` 로 부른다.
   - 닿지 못한 기능은 구체적인 전제 조건(인증·권한·OS·외부 상태)과 시도한 경로가 있을 때만 `verified-unreachable` 이다. 지도가 그 전제를 빠뜨렸으면 그것이 드리프트다.
   - 분류(5)에서 나온 하네스 수정은 내기 전에 다시 실제로 조작한다. 마지막 정리는 그 재증명까지 포함한 이번 실행의 마지막 조작 뒤에 한다(증거는 그 스킬대로 남는다).
5. **분류한다** — 사용자 관점 설명이 틀렸거나 빠졌으면 **지도 드리프트** → 고친다. 동작은 하는데 하네스가 조작하지 못하면 **하네스 공백** → 고친다(생성 때와 같은 헬퍼 규칙 — 실행 가능 · 호출 방법을 본문에 · `helpers/` 아래 · 되풀이된 일회용 조작 스크립트는 제어 CLI 로 승격). 촬영 헬퍼가 생성 때의 촬영 기준(스크린샷 한 장 = 호출 한 번 · 앱 창 단위 · JSON 출력)을 따르지 않아도 **하네스 공백** → 고친다. Doctor·Cleanup 이 생성 스킬 2단계의 빌드 일치 셋(`build-matches-head`·`tree-unchanged-since-launch`·`exe-not-rebuilt-since-launch`)·자식 프로세스 규칙을 따르지 않거나, 앱이 격리 불가인데 Launch·Drive 가 `../create-verification-skill/references/drive-recipes.md`「격리 불가 앱 (단일 인스턴스 · 공유 데이터 폴더 · 같은 이름의 실사용 판)」 을 따르지 않아도 **하네스 공백** → 고친다. 앱 동작이 실제로 깨졌으면 **제품 공백** → 사용자에게 기록하고 이 커밋에는 넣지 않는다. 「변경 검증」 절이 `../create-verification-skill/SKILL.md` 2단계의 형식(화면 시나리오 입력 · 레포 루트를 인자로 받는 Launch)을 따르지 않으면 **형식 드리프트** → 그 형식으로 고치고, 고친 Launch 는 4 의 실제 조작에서 다른 worktree 경로로 한 번 돌려 증명한다 — 옛 형식이면 `karina:implement` 가 계획의 시나리오를 그 스킬로 돌리지 못한다. Evidence 위치가 `../TEMP-FILES.md` 보관 루트의 `verify\<app>\<실행 id>\`(`%LOCALAPPDATA%\karina-plugin\…`)가 아니면(예: `%TEMP%/verify-<app>/` · 임시 루트 아래의 `verify\<app>\`) 이것도 **형식 드리프트** → 그 위치로 고친다 — 옛 위치는 세션 시작 정리가 보지 않아 증거가 쌓이거나, OS 임시 파일 정리가 기한 전에 지운다. Launch 가 이미 Launch 기록이 있는 실행 폴더를 다시 쓰면(같은 실행 id 재사용을 거부하지 않으면) 이것도 **형식 드리프트** → 거부하게 고친다 — 다른 실행 증거가 한 폴더에 섞인다. 색인에 「닿는 코드」 열이 없어도(`../create-verification-skill/SKILL.md` 3단계) **형식 드리프트** → 2번의 소스 진입점·화면 파일로 그 열을 채운다 — 없으면 「입력 없음」 변경 검증이 기능을 고를 근거가 없다. 스킬 본문 어디든(전제·변경 검증 등) BASE 빌드·BASE worktree 로 다시 Launch 해 같은 조작을 도는 절차나 그것을 전제한 참조(괄호로 단 BASE 대조 표지 등)가 남아 있어도 **형식 드리프트** → 지운다 — 시나리오는 HEAD 에서만 돈다(`../implement/references/screen-scenarios.md`「화면 시나리오 실행」). 같은 작업 트리의 편집 전 기준선 촬영과 바뀐 파일을 고르는 `git diff --name-only <BASE>...HEAD` 는 대상이 아니다.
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

실행 메모(덮은 기능 · 닿지 못한 기능의 전제 · 확인된 드리프트 · 결과)는 레포 밖 임시 위치(`../TEMP-FILES.md` 의 `scratch\`)에 짧게 남기고 커밋하지 않는다.

## 보고

결과(clean · changed · blocked — blocked 면 막은 것) · 대상 스킬 경로 · 기능 수와 실제로 조작한 기능 · `verified-unreachable` 과 그 전제 · 고친 드리프트·하네스 공백 · 사용자에게 넘기는 제품 공백 · 7번 결과(`UI 경로` 커밋 sha · 점검 출력과 사용자 결정 · 미커밋으로 멈췄으면 `removed` 줄) · 커밋 sha 와 push 결과(또는 건너뛴 사유). 문장은 `../WRITING.md` 를 따른다.

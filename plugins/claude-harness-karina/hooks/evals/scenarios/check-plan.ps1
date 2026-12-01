# scenarios/check-plan.ps1 — check-plan 시나리오 (dot-source 전용, 단독 실행 금지)
# 호출자(run-hook-evals.ps1)의 공용 헬퍼(Assert-Case)와 공유 변수($pluginRoot·$work)를 그대로 쓴다.
# 정상 plan 하나를 두고 케이스가 한 군데씩 망가뜨린다 — 정상 형상이 여러 벌이면 한쪽만 고친 채 갈린다.
# 대상은 hook 이 아니라 스킬 로컬 헬퍼라 `Invoke-Hook` 을 쓰지 않고 인자를 넘기는 자식 셸을 직접 띄운다.
if (Test-HookSelected @('check-plan')) {

$cpPath = Join-Path $pluginRoot 'skills/plan/scripts/check-plan.ps1'
$cpRoot = Join-Path $work 'check-plan'
New-Item -ItemType Directory -Path $cpRoot -Force | Out-Null
$cpSeq = 0

$cpBase = @'
# plan — demo

> 요구: 데모 기능을 추가해줘

## Goal

> BASE: <sha>
> 승인: <date>
> 시작: 2026-01-01 00:00
> 완료: <done>

목표 문단.

| # | 기준 | 측정 방법 |
|---|---|---|
| G1 | 참 | `run` |

## Out of Scope

- 없음

## Investigation Log

| 주장 | 실행한 명령 | 출력 요지 |
|---|---|---|
| 규약 조회 — decisions | `grep x decisions.md` | 0 |
| 크기 | `wc -c a.ps1` | 10 |

## 작업 단계

### T1. 하나

- [ ] **T1-1** 한다
- **Files**: `a.ps1` · 케이스 `t.ps1` (RED)
- **Acceptance**: `grep -c x a.ps1` ≥1 (착수 0)
- **검증**: `run` → OK

## 검증 방법

| task | 명령 | 판정 |
|---|---|---|
| T1 | `run` | 통과 |

## Deferred / Follow-up

없음
'@
# 이 파일은 CRLF 로 저장돼 here-string 도 CRLF 다 — 케이스의 `n 치환이 맞도록 LF 로 맞춘다.
$cpBase = $cpBase -replace "`r`n", "`n"

# 정상 본문에서 한 군데를 바꾼 plan 을 새 폴더에 쓰고 검사한다. $Exe 는 pwsh(7) 또는 powershell(5.1).
function Invoke-CheckPlan([string]$Text, [string]$Dir = '', [string]$Exe = 'pwsh') {
    Assert-EvalParentAlive
    if (-not $Dir) {
        $script:cpSeq++
        $Dir = Join-Path $cpRoot ('p' + $script:cpSeq)
        New-Item -ItemType Directory -Path $Dir -Force | Out-Null
    }
    $file = Join-Path $Dir 'plan.md'
    [System.IO.File]::WriteAllText($file, $Text, (New-Object System.Text.UTF8Encoding($false)))
    $out = & $Exe -NoProfile -ExecutionPolicy Bypass -File $cpPath $file 2>&1
    return @{ code = $LASTEXITCODE; out = (($out | Out-String)).Trim() }
}
$cpScreen = '- **화면**: 시나리오 메뉴에서 데모 열기 · 스크린샷 demo.png · 통과 조건 데모 창이 보인다'
function New-ScreenPlan([string]$Line) { return $cpBase.Replace('- **Acceptance**:', ($Line + "`n- **Acceptance**:")) }
$cpWinPs = Get-Command powershell.exe -ErrorAction SilentlyContinue

if (Test-ScenarioUnit 1) {
$r = Invoke-CheckPlan $cpBase
Assert-Case -Name "check-plan: 정상 plan 은 위반 0 으로 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'

# ---- A1 명령 칸 ----
$r = Invoke-CheckPlan ($cpBase.Replace('| 크기 | `wc -c a.ps1` | 10 |', '| 크기 |  | 10 |'))
Assert-Case -Name "check-plan: A1 명령 칸이 빈 Log 행을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'empty-command'
$r = Invoke-CheckPlan ($cpBase.Replace('| 크기 | `wc -c a.ps1` | 10 |', ('| 크기 | ' + [char]0x2014 + ' | 10 |')))
Assert-Case -Name "check-plan: A1 명령 칸이 줄표뿐인 행도 빈 칸으로 본다" -R $r -ExpectExit 1 -ExpectContains 'empty-command'
$r = Invoke-CheckPlan ($cpBase.Replace('| 크기 | `wc -c a.ps1` | 10 |', '| a \| b |  | 10 |'))
Assert-Case -Name "check-plan: A1 주장 칸의 이스케이프 파이프에 칸이 밀리지 않는다" -R $r -ExpectExit 1 -ExpectContains 'empty-command'

$cpGit = Join-Path $cpRoot 'git-repo'
New-Item -ItemType Directory -Path (Join-Path $cpGit 'docs/plans') -Force | Out-Null
[System.IO.File]::WriteAllText((Join-Path $cpGit 'docs/plans/deferred-closed.md'), "# closed`n", (New-Object System.Text.UTF8Encoding($false)))
& git -C $cpGit init -q 2>$null
& git -C $cpGit add -A 2>$null
$r = Invoke-CheckPlan $cpBase $cpGit
Assert-Case -Name "check-plan: 종결 대장이 추적돼도 Log 에 조회 흔적을 요구하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'

$r = Invoke-CheckPlan $cpBase
Assert-Case -Name "check-plan files: Files 경로 합집합 수를 한 줄로 낸다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: files 2'
$cpTwoTask = $cpBase.Replace("## 검증 방법`n", "### T2. 둘`n`n- [ ] **T2-1** 한다`n- **Files**: ``a.ps1`` · ``b.ps1`` · 케이스 ``t.ps1`` (RED)`n- **Acceptance**: 참`n- **검증**: ``run`` → OK`n`n## 검증 방법`n")
$r = Invoke-CheckPlan $cpTwoTask
Assert-Case -Name "check-plan files: 두 task 가 같이 적은 경로는 한 번만 센다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: files 3'
$r = Invoke-CheckPlan ($cpBase.Replace('케이스 `t.ps1` (RED)', '케이스 `t.ps1` (RED) · [면제 ② `old.ps1`]'))
Assert-Case -Name "check-plan files: 첫 면제 뒤 백틱은 세지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: files 2'
$r = Invoke-CheckPlan ($cpBase.Replace('| 크기 | `wc -c a.ps1` | 10 |', '| 크기 |  | 10 |'))
$cpOutLines = @($r.out -split "`r?`n")
$r = @{ code = $r.code; out = ($cpOutLines[-1] + ' | ' + (@($cpOutLines | Where-Object { $_ -like 'check-plan: files *' }) -join ',')) }
Assert-Case -Name "check-plan files: 위반이 있어도 files 줄이 나오고 마지막 줄은 위반 수다" -R $r -ExpectExit 1 -ExpectContains 'check-plan: 1 problems | check-plan: files 2'

# ---- A4 Open Questions ----
$r = Invoke-CheckPlan ($cpBase.Replace('## Investigation Log', "## Open Questions`n`n- [ ] 미정인 질문`n`n## Investigation Log"))
Assert-Case -Name "check-plan: A4 Open Questions 에 남은 [ ] 를 잡는다" -R $r -ExpectExit 1 -ExpectContains 'open-question'

# ---- A5 · A6 ----
$r = Invoke-CheckPlan ($cpBase.Replace('`grep -c x a.ps1` ≥1 (착수 0)', '`grep -c x a.ps1` ≥1'))
Assert-Case -Name "check-plan: A5 명령이 있는 Acceptance 에 착수값이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'acceptance-baseline T1'
$r = Invoke-CheckPlan ($cpBase.Replace('`a.ps1` · 케이스 `t.ps1` (RED)', '`a.ps1`'))
Assert-Case -Name "check-plan: A6 Files 에 케이스 표시도 면제도 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'case-mark T1'

# ---- B1 · B2 ----
$r = Invoke-CheckPlan ($cpBase.Replace("## 검증 방법`n", "`n"))
Assert-Case -Name "check-plan: B1 필수 절이 빠지면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'missing-section verification'
$r = Invoke-CheckPlan ($cpBase.Replace("> 승인: <date>`n", ''))
Assert-Case -Name "check-plan: B2 Goal 머리 줄이 빠지면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'goal-head approval'
$r = Invoke-CheckPlan ($cpBase.Replace("> 요구: 데모 기능을 추가해줘`n", ''))
Assert-Case -Name "check-plan: B2 첫 절 앞의 요구 줄이 빠지면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'goal-head request'
$r = Invoke-CheckPlan ($cpBase.Replace("## Out of Scope`n`n- 없음`n`n", ''))
Assert-Case -Name "check-plan: 경량 표지가 없으면 Out of Scope 누락을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'missing-section out-of-scope'
}

if (Test-ScenarioUnit 2) {
$cpLight = $cpBase.Replace("> 완료: <done>`n", "> 완료: <done>`n> 경량: 파일 2 · 새 공개 표면 없음 · 승인 필요 없음 · DB/외부 없음`n").Replace("## Out of Scope`n`n- 없음`n`n", '').Replace("## 검증 방법`n`n| task | 명령 | 판정 |`n|---|---|---|`n| T1 | ``run`` | 통과 |`n`n", '')
$r = Invoke-CheckPlan $cpLight
Assert-Case -Name "check-plan 경량: Out of Scope·검증 방법 없는 경량 plan 은 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan ($cpLight.Replace("## Investigation Log`n", "`n"))
Assert-Case -Name "check-plan 경량: Investigation Log 는 경량에도 필수다" -R $r -ExpectExit 1 -ExpectContains 'missing-section investigation-log'
$r = Invoke-CheckPlan ($cpLight.Replace("> 승인: <date>`n", ''))
Assert-Case -Name "check-plan 경량: Goal 머리 줄 검사는 경량에도 남는다" -R $r -ExpectExit 1 -ExpectContains 'goal-head approval'
$r = Invoke-CheckPlan ($cpLight.Replace('`a.ps1` · 케이스 `t.ps1` (RED)', '`a.ps1` · `b.ps1` · 케이스 `t.ps1` (RED)'))
Assert-Case -Name "check-plan 경량: Files 경로가 셋이면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'light-files 3'
$r = Invoke-CheckPlan ($cpLight.Replace('케이스 `t.ps1` (RED)', '케이스 `t.ps1` (RED) · [면제 ② `old.ps1`]'))
Assert-Case -Name "check-plan 경량: 면제 뒤 백틱은 파일로 세지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan ($cpLight.Replace('`a.ps1` · 케이스 `t.ps1` (RED)', '`a.md` · `b.md` · `c.png` [면제 ① 문서]'))
Assert-Case -Name "check-plan 경량: 경로가 모두 문서·이미지인 면제 ① 줄은 파일로 세지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
Assert-Case -Name "check-plan files: 문서뿐인 면제 ① 줄도 files 줄에는 센다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: files 3'
$r = Invoke-CheckPlan ($cpLight.Replace('`a.ps1` · 케이스 `t.ps1` (RED)', '`a.ps1` · `b.md` · `c.md` [면제 ① 문서]'))
Assert-Case -Name "check-plan 경량: 코드가 섞인 면제 ① 줄은 통째로 센다" -R $r -ExpectExit 1 -ExpectContains 'light-files 3'
$r = Invoke-CheckPlan ($cpLight.Replace('`a.ps1` · 케이스 `t.ps1` (RED)', '`a.md` · `b.md` · `c.md` [면제 ⑤ — 앞 회차의 [면제 ①] 표기를 놓침]'))
Assert-Case -Name "check-plan 경량: 첫 면제가 ① 이 아닌 줄은 사유에 면제 ① 이 있어도 센다" -R $r -ExpectExit 1 -ExpectContains 'light-files 3'
$r = Invoke-CheckPlan ($cpLight.Replace('- **Acceptance**:', "- **구조**: 새 파일`n- **Acceptance**:"))
Assert-Case -Name "check-plan 경량: 구조 줄이 있으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'light-structure T1'
$r = Invoke-CheckPlan ($cpLight.Replace('## Deferred / Follow-up', "## 승인 필요 항목`n`n- 항목`n`n## Deferred / Follow-up"))
Assert-Case -Name "check-plan 경량: 승인 필요 항목 절이 있으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'light-approval'
$r = Invoke-CheckPlan ($cpLight.Replace('> 요구: 데모 기능을 추가해줘', '> 요구: (코디네이터 인터뷰 경유 — spec 원문)'))
Assert-Case -Name "check-plan 경량: 중계 원문 plan 의 경량 표지를 잡는다" -R $r -ExpectExit 1 -ExpectContains 'light-relay'
$r = Invoke-CheckPlan ($cpBase.Replace('- **Acceptance**:', "- **구조**: 새 파일`n- **Acceptance**:"))
Assert-Case -Name "check-plan 경량: 표지 없는 plan 의 구조 줄은 잡지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan ($cpBase.Replace("목표 문단.`n", "목표 문단.`n`n``````text`n> 경량: 예시`n```````n").Replace("## Out of Scope`n`n- 없음`n`n", ''))
Assert-Case -Name "check-plan 경량: 펜스 안의 경량 표지는 경량으로 치지 않는다" -R $r -ExpectExit 1 -ExpectContains 'missing-section out-of-scope'

# ---- B3 · B4 ----
$r = Invoke-CheckPlan ($cpBase.Replace('- [ ] **T1-1** 한다', '- [ ] T1-1 한다'))
Assert-Case -Name "check-plan: B3 볼드 없는 하위 항목을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'task-item T1'
$r = Invoke-CheckPlan ($cpBase.Replace('**T1-1**', '**T2-1**'))
Assert-Case -Name "check-plan: B3 제목과 번호가 다른 하위 항목을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'task-item T1'
$r = Invoke-CheckPlan ($cpBase.Replace("- **검증**: ``run`` → OK`n", ''))
Assert-Case -Name "check-plan: B4 task 에 검증 줄이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'task-line T1 verify'
$r = Invoke-CheckPlan ($cpBase.Replace('- [ ] **T1-1** 한다', "- [x] **T1-1** 한다`n- [X] **T1-2** 한다`n- [/] **T1-3** 하는 중`n- [x] **T1-4** (불요 — 근거)`n- [x] (불요 — 근거) **T1-5** 끝"))
Assert-Case -Name "check-plan: 하위 항목 상태 x·X·/·불요 표기를 받아들인다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan ($cpBase.Replace('- [ ] **T1-1** 한다', "- [ ] **T1-1** 한다`n- [~] **T2-2** 보류`n- [-] **T2-3** 취소"))
Assert-Case -Name "check-plan: B3 보류·취소(~·-) 하위 항목도 번호를 대조한다" -R $r -ExpectExit 1 -ExpectContains 'task-item T1'
$r = Invoke-CheckPlan ($cpBase.Replace('- [ ] **T1-1** 한다', "- [ ] **T1-1** 한다`n- [~] **T1-2** 보류`n- [-] **T1-3** 취소"))
Assert-Case -Name "check-plan: 보류·취소(~·-) 하위 항목의 맞는 번호는 받아들인다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
}

if (Test-ScenarioUnit 1) {
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen)
Assert-Case -Name "check-plan: 화면 줄 세 요소를 받아들인다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen.Replace(' · 통과 조건 데모 창이 보인다', ''))
Assert-Case -Name "check-plan: 화면 줄에 통과 조건이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-line T1 predicate'
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen.Replace(' · 스크린샷 demo.png', ''))
Assert-Case -Name "check-plan: 화면 줄에 스크린샷이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-line T1 screenshot'
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen.Replace('시나리오 메뉴에서 데모 열기 · ', ''))
Assert-Case -Name "check-plan: 화면 줄에 시나리오가 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-line T1 scenario'
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen.Replace('통과 조건 데모 창이 보인다', '통과 조건 '))
Assert-Case -Name "check-plan: 화면 줄의 라벨만 있고 값이 빈 요소를 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-line T1 predicate'
$r = Invoke-CheckPlan (New-ScreenPlan "``````text`n- **화면**: 시나리오만 있다`n``````")
Assert-Case -Name "check-plan: 펜스 안의 화면 줄은 판정하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'

function New-UiPlanDir([string]$Agents, [string]$Sub = '', [switch]$Git) {
    $script:cpSeq++
    $root = Join-Path $cpRoot ('ui' + $script:cpSeq)
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    if ($Git) { & git -C $root init -q 2>$null }
    if ($Agents) { [System.IO.File]::WriteAllText((Join-Path $root 'AGENTS.md'), $Agents, (New-Object System.Text.UTF8Encoding($false))) }
    $dir = if ($Sub) { Join-Path $root $Sub } else { $root }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    return $dir
}
$cpUiAgents = "# AGENTS.md`n`n- **UI 경로**: ``ui/*```n"
$cpUiFiles = '- **Files**: `ui/main.xaml` · `a.ps1`'
$cpUiPlan = $cpBase.Replace('- **Files**: `a.ps1`', $cpUiFiles)
$r = Invoke-CheckPlan $cpUiPlan (New-UiPlanDir $cpUiAgents)
Assert-Case -Name "check-plan: UI 경로 파일을 고치는데 화면 줄이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-missing T1'
$r = Invoke-CheckPlan ($cpBase.Replace('(RED)', '(RED) · [면제 ①] `ui/help.xaml` 도움말')) (New-UiPlanDir $cpUiAgents)
Assert-Case -Name "check-plan: [면제 뒤에 적힌 UI 경로 파일도 화면 줄을 요구한다" -R $r -ExpectExit 1 -ExpectContains 'screen-missing T1'
$r = Invoke-CheckPlan ($cpUiPlan.Replace('(RED)', '(RED) [화면 없음]')) (New-UiPlanDir $cpUiAgents)
Assert-Case -Name "check-plan: 사유 없는 [화면 없음] 은 면제 표지가 아니다" -R $r -ExpectExit 1 -ExpectContains 'screen-missing T1'
$r = Invoke-CheckPlan $cpBase (New-UiPlanDir "# AGENTS.md`n`n- **Verify (앱 조작)**: ``.claude/skills/verify-demo/```n")
Assert-Case -Name "check-plan: 검증 스킬이 있는데 UI 경로가 없으면 ui-path-missing 위반이다" -R $r -ExpectExit 1 -ExpectContains 'ui-path-missing'
$r = Invoke-CheckPlan $cpBase (New-UiPlanDir "# AGENTS.md`n`n- **Verify (앱 조작)**: ``.claude/skills/verify-demo/```n- **UI 경로**: 없음`n")
Assert-Case -Name "check-plan: 패턴 없는 UI 경로 줄도 ui-path-missing 위반이다 (CP-uipath-empty)" -R $r -ExpectExit 1 -ExpectContains 'ui-path-missing'
$r = Invoke-CheckPlan $cpBase (New-UiPlanDir "# AGENTS.md`n`n- **Verify (앱 조작)**: ``.claude/skills/verify-demo/```n- **UI 경로**: [화면 없음 — CLI 만 검증]`n")
Assert-Case -Name "check-plan: 사유 단 [화면 없음] UI 경로는 ui-path-missing 면제 (CP-uipath-noscreen)" -R $r -ExpectExit 0 -ExpectNotContains 'ui-path-missing'
$r = Invoke-CheckPlan ($cpUiPlan.Replace('- **Acceptance**:', ($cpScreen + "`n- **Acceptance**:"))) (New-UiPlanDir $cpUiAgents)
Assert-Case -Name "check-plan: UI 경로 파일 task 에 화면 줄이 있으면 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan $cpBase (New-UiPlanDir $cpUiAgents)
Assert-Case -Name "check-plan: UI 경로 밖 파일만 고치면 화면 줄을 요구하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan ($cpUiPlan.Replace('(RED)', '(RED) [화면 없음 — 내부 정리]')) (New-UiPlanDir $cpUiAgents)
Assert-Case -Name "check-plan: 사유를 단 [화면 없음] 표지는 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan $cpBase (New-UiPlanDir "# AGENTS.md`n`n- **Verify (앱 조작)**: 없음`n")
Assert-Case -Name "check-plan: 검증 스킬이 없으면 UI 경로 미선언을 위반으로 내지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'ui-path-missing'
$r = Invoke-CheckPlan $cpUiPlan
Assert-Case -Name "check-plan: AGENTS.md 가 없으면 UI 경로 검사를 하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'screen-missing'
$r = Invoke-CheckPlan $cpUiPlan (New-UiPlanDir "# AGENTS.md`n`n- **UI 경로**: ``app/ui/*```n" 'app' -Git)
Assert-Case -Name "check-plan: plan 폴더 위의 AGENTS.md 패턴은 그 폴더 기준으로 대조한다" -R $r -ExpectExit 1 -ExpectContains 'screen-missing T1'
$cpBaseScreen = '- **화면**: 시나리오 메뉴에서 데모 열기 · 스크린샷 demo.png · 통과 조건 기준선 일치'
$cpVerifyAgents = "# AGENTS.md`n`n- **Verify (앱 조작)**: ``.claude/skills/verify-demo/```n- **UI 경로**: ``nomatch/*```n"
$r = Invoke-CheckPlan (New-ScreenPlan $cpBaseScreen) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 검증 스킬이 있는 레포의 기준선 일치 task 가 T1-1 에서 기준선을 찍지 않으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-baseline T1'
$r = Invoke-CheckPlan (New-ScreenPlan ($cpBaseScreen + ' (가림 0,0,10,10)')) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 가림을 단 기준선 일치도 T1-1 기준선 촬영을 요구한다" -R $r -ExpectExit 1 -ExpectContains 'screen-baseline T1'
$r = Invoke-CheckPlan ((New-ScreenPlan $cpBaseScreen).Replace('**T1-1** 한다', '**T1-1** 편집 전 기준선 촬영')) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: T1-1 이 기준선 촬영이면 기준선 일치 task 를 통과시킨다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan (New-ScreenPlan $cpBaseScreen) (New-UiPlanDir "# AGENTS.md`n`n- **Verify (앱 조작)**: 없음`n")
Assert-Case -Name "check-plan: 검증 스킬이 없으면 기준선 촬영 task 를 요구하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'screen-baseline'
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 통과 조건이 기준선 일치가 아니면 기준선 촬영 task 를 요구하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'screen-baseline'
$cpOriginAgents = "# AGENTS.md`n`n- **UI 재구현 기준 소스**: ``docs/port.md```n"
$cpOrigin = '- **원본**: `upstream/ui/menu.tsx` — 메뉴 목록 옮김 · 단축키 표시 미룸(키 체계가 다르다) · 열림 애니메이션 이탈(미지원)'
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 이식 레포의 화면 task 에 원본 줄이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-missing T1'
$cpMapRows = "| ``upstream/ui/menu.tsx`` | T1 |`n| ``upstream/ui/util.ts`` | 제외 — 테스트 전용 |"
function Add-CpMap([string]$Plan, [string]$Rows = $cpMapRows, [string]$Count = '2') {
    $logRow = '| 크기 | `wc -c a.ps1` | 10 |'
    if ($Count) { $Plan = $Plan.Replace($logRow, ($logRow + "`n| 원본 전량 $Count | ``git ls-files upstream/ui`` | $Count |")) }
    return $Plan.Replace('## 작업 단계', ("## 원본 대응`n`n| 원본 파일 | 대응 |`n|---|---|`n" + $Rows + "`n`n## 작업 단계"))
}
$cpOriginPlain = "`n- **원본**: ``upstream/ui/menu.tsx`` — 메뉴 목록 옮김 · 단축키 표시 미룸(키 체계가 다르다)"
$cpDeviationLog = '| 크기 | `wc -c a.ps1` | 10 |' + "`n" + '| 이탈 T1 — 열림 애니메이션 | `rg -n transition src/ui` | 0건 |'
$r = Invoke-CheckPlan (Add-CpMap ((New-ScreenPlan ($cpScreen + "`n" + $cpOrigin)).Replace('| 크기 | `wc -c a.ps1` | 10 |', $cpDeviationLog))) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 이식 레포의 화면 task 에 원본 줄이 있으면 통과한다(이탈 조각은 Log 의 이탈 T1 행이 받친다)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + "`n" + $cpOrigin))) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 줄에 이탈 조각이 있는데 Log 에 이탈 T1 실측 행이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-deviation T1'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + $cpOriginPlain))) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 옮김·미룸만 있는 원본 줄은 이탈 실측 행을 요구하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'origin-deviation'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + $cpOriginPlain))) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 전량을 task·제외로 대응시킨 표와 전량 행이 맞으면 대응표 위반이 없다" -R $r -ExpectExit 0 -ExpectNotContains 'origin-map'
$r = Invoke-CheckPlan (New-ScreenPlan ($cpScreen + $cpOriginPlain)) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 이식 레포에서 원본 줄이 있는데 원본 대응 절이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-map-missing'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + $cpOriginPlain)) "| ``upstream/ui/list.tsx`` | T1 |`n| ``upstream/ui/util.ts`` | 제외 — 테스트 전용 |") (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 줄의 경로가 대응표에 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-map-unlisted T1 upstream/ui/menu.tsx'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + $cpOriginPlain)) "| ``upstream/ui/menu.tsx`` | T1 |`n| ``upstream/ui/util.ts`` | T9 |") (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 대응 칸이 없는 task 를 가리키면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-map-row upstream/ui/util.ts'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + $cpOriginPlain)) "| ``upstream/ui/menu.tsx`` | T1 |`n| ``upstream/ui/util.ts`` | 제외 — |") (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 사유 없는 제외 대응은 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-map-row upstream/ui/util.ts'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + $cpOriginPlain)) $cpMapRows '') (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: Log 에 원본 전량 행이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-map-count 2/none'
$r = Invoke-CheckPlan (Add-CpMap (New-ScreenPlan ($cpScreen + $cpOriginPlain)) $cpMapRows '3') (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 대응표 행 수가 원본 전량 수와 다르면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-map-count 2/3'
$r = Invoke-CheckPlan (New-ScreenPlan ($cpScreen + "`n- **원본**: ``upstream/ui/menu.tsx`` — 메뉴 목록")) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 줄에 옮김·미룸·이탈이 하나도 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-line T1 verdict'
$r = Invoke-CheckPlan (New-ScreenPlan ($cpScreen + "`n- **원본**: 메뉴 목록 옮김")) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 원본 줄에 백틱 원본 경로가 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-line T1 path'
$r = Invoke-CheckPlan ((New-ScreenPlan $cpScreen).Replace('(RED)', '(RED) [원본 없음 — 이 앱 고유 화면]')) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 사유를 단 [원본 없음] 표지는 원본 줄을 대신한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan ((New-ScreenPlan $cpScreen).Replace('(RED)', '(RED) [원본 없음]')) (New-UiPlanDir $cpOriginAgents)
Assert-Case -Name "check-plan: 사유 없는 [원본 없음] 은 표지가 아니다" -R $r -ExpectExit 1 -ExpectContains 'origin-missing T1'
$r = Invoke-CheckPlan (New-ScreenPlan $cpScreen) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 원본 이식을 선언하지 않은 레포는 원본 줄을 요구하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'origin-'
$r = Invoke-CheckPlan (New-ScreenPlan ($cpScreen + "`n- **원본**: ``upstream/ui/menu.tsx`` — 메뉴 목록")) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 원본 이식을 선언하지 않은 레포도 적힌 원본 줄의 판정 낱말은 잰다" -R $r -ExpectExit 1 -ExpectContains 'origin-line T1 verdict'
$r = Invoke-CheckPlan (New-ScreenPlan ($cpScreen + $cpOriginPlain)) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 원본 이식을 선언하지 않은 레포는 원본 줄이 있어도 원본 대응표를 요구하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'origin-map'
function Add-CpBasis([string]$Plan, [string]$Value = ' `upstream/`') { return $Plan.Replace('> 완료: <done>', ("> 완료: <done>`n> 원본 기준:" + $Value)) }
$cpOriginLine = $cpOriginPlain.Substring(1)
$r = Invoke-CheckPlan (Add-CpBasis $cpBase) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 원본 기준 줄이 있는 plan 은 화면 줄 없는 task 에도 원본 줄을 요구한다" -R $r -ExpectExit 1 -ExpectContains 'origin-missing T1'
$r = Invoke-CheckPlan (Add-CpBasis ($cpBase.Replace('(RED)', '(RED) [원본 없음 — 이 앱 고유 기능]'))) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 원본 기준 plan 에서 사유를 단 [원본 없음] 표지는 원본 줄을 대신한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckPlan (Add-CpBasis (New-ScreenPlan $cpOriginLine)) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 원본 기준 plan 은 선언이 없어도 원본 대응 절을 요구한다" -R $r -ExpectExit 1 -ExpectContains 'origin-map-missing'
$r = Invoke-CheckPlan (Add-CpBasis (Add-CpMap (New-ScreenPlan $cpOriginLine)) '') (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 값이 빈 원본 기준 줄은 잡는다" -R $r -ExpectExit 1 -ExpectContains 'origin-basis'
$r = Invoke-CheckPlan (Add-CpBasis (Add-CpMap (New-ScreenPlan $cpOriginLine))) (New-UiPlanDir $cpVerifyAgents)
Assert-Case -Name "check-plan: 원본 기준 plan 이 원본 줄·대응표·전량 행을 갖추면 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'

# ---- 펜스 · 입력 오류 ----
$r = Invoke-CheckPlan ($cpBase.Replace('| 크기 | `wc -c a.ps1` | 10 |', ("| 크기 | ``wc -c a.ps1`` | 10 |`n`n``````text`n| 가짜 |  | 빈 |`n## 가짜 절`n- [ ] T9-9 가짜`n```````n")))
Assert-Case -Name "check-plan: 펜스 안의 표 행·절·체크박스는 판정하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
Assert-EvalParentAlive
$cpMissing = pwsh -NoProfile -ExecutionPolicy Bypass -File $cpPath (Join-Path $cpRoot 'no-such-plan.md') 2>&1
$r = @{ code = $LASTEXITCODE; out = (($cpMissing | Out-String)).Trim() }
Assert-Case -Name "check-plan: 파일이 없으면 ERROR 와 exit 2" -R $r -ExpectExit 2 -ExpectContains 'check-plan: ERROR'
}

if (Test-ScenarioUnit 2) {
$cpMulti = $cpBase.Replace('| 크기 | `wc -c a.ps1` | 10 |', '| 크기 |  | 10 |').Replace('- [ ] **T1-1** 한다', '- [ ] T1-1 한다').Replace('`grep -c x a.ps1` ≥1 (착수 0)', '`grep -c x a.ps1` ≥1')
$r = Invoke-CheckPlan $cpMulti
$cpAscii = if ($r.out -match '[^\x00-\x7F]') { 'NON-ASCII' } else { 'ASCII-ONLY' }
Assert-Case -Name "check-plan: 위반이 여럿이어도 출력은 ASCII 뿐이다" -R @{ code = $r.code; out = $cpAscii } -ExpectExit 1 -ExpectContains 'ASCII-ONLY'
if ($cpWinPs) {
    $r = Invoke-CheckPlan ($cpBase.Replace('| 크기 | `wc -c a.ps1` | 10 |', '| 크기 |  | 10 |')) '' $cpWinPs.Source
    Assert-Case -Name "check-plan: PS 5.1 에서도 위반을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'empty-command'
    $r = Invoke-CheckPlan $cpBase '' $cpWinPs.Source
    Assert-Case -Name "check-plan: PS 5.1 에서 정상 plan 은 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
    $r = Invoke-CheckPlan (New-ScreenPlan $cpScreen.Replace(' · 통과 조건 데모 창이 보인다', '')) '' $cpWinPs.Source
    Assert-Case -Name "check-plan: PS 5.1 에서도 화면 줄 요소 누락을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-line T1 predicate'
} else {
    # 이 레포는 Windows 검증이라 5.1 이 없으면 건너뛰지 않고 실패로 낸다 — 건너뛰면 5.1 결함을 볼 자리가 사라진다.
    Assert-Case -Name "check-plan: PS 5.1 에서도 위반을 잡는다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 1 -ExpectContains 'empty-command'
    Assert-Case -Name "check-plan: PS 5.1 에서 정상 plan 은 통과한다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
    Assert-Case -Name "check-plan: PS 5.1 에서도 화면 줄 요소 누락을 잡는다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 1 -ExpectContains 'screen-line T1 predicate'
}
}

if (Test-ScenarioUnit 3) {
$cpEvSeq = 0
function New-EvidenceRepo([string[]]$After = @(), [string[]]$Before = @()) {
    $script:cpEvSeq++
    $dir = Join-Path $cpRoot ('ev' + $script:cpEvSeq)
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    & git -C $dir init -q 2>$null
    $msgFile = Join-Path $cpRoot ('ev' + $script:cpEvSeq + '.msg')
    $commit = {
        param([string]$Msg)
        [System.IO.File]::WriteAllText($msgFile, $Msg, (New-Object System.Text.UTF8Encoding($false)))
        & git -C $dir -c user.name=eval -c user.email=eval@example.invalid -c commit.gpgsign=false commit -q --allow-empty -F $msgFile 2>$null
    }
    foreach ($m in $Before) { & $commit $m }
    & $commit 'base'
    $base = ((& git -C $dir rev-parse HEAD 2>$null) | Out-String).Trim()
    foreach ($m in $After) { & $commit $m }
    return @{ dir = $dir; base = $base }
}
function Invoke-CheckEvidence([string]$Text, [string]$Dir, [string]$Base, [string]$Exe = 'pwsh') {
    Assert-EvalParentAlive
    $file = Join-Path $Dir 'plan.md'
    [System.IO.File]::WriteAllText($file, $Text, (New-Object System.Text.UTF8Encoding($false)))
    $out = & $Exe -NoProfile -ExecutionPolicy Bypass -File $cpPath $file -Base $Base 2>&1
    return @{ code = $LASTEXITCODE; out = (($out | Out-String)).Trim() }
}

$cpDone = $cpBase.Replace('- [ ] **T1-1** 한다', '- [x] **T1-1** 한다')
$cpOk = "기능: T1 — 한다`n`n검증 결과: run → OK`n- RED(구현 전): t.ps1 → FAIL`nAcceptance: grep 1 — 참"
$ev = New-EvidenceRepo @()
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: [x] task 에 T<N> 커밋이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'no-task-commit T1'
$ev = New-EvidenceRepo @("기능: T1 — 한다`n`n무엇을 바꿨는지만 적었다")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: T<N> 커밋 본문에 검증 결과가 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'no-commit-evidence T1'
$ev = New-EvidenceRepo @("기능: T10 — 다른 task`n`n검증 결과: run → OK")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: T10 커밋은 T1 의 증거가 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-task-commit T1'
$ev = New-EvidenceRepo @() @($cpOk)
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: BASE 이전 커밋은 세지 않는다" -R $r -ExpectExit 1 -ExpectContains 'no-task-commit T1'
$ev = New-EvidenceRepo @($cpOk)
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 한글 제목·한글 검증 결과 본문이 있으면 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
Assert-Case -Name "check-plan files: 증거 대조 모드에는 files 줄이 없다" -R $r -ExpectExit 0 -ExpectNotContains 'check-plan: files'
$ev = New-EvidenceRepo @("문서: T1 — 한다`n`nHUMAN-VERIFY: 화면 배치는 사용자 확인`nRED: t.ps1 → FAIL")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 본문의 HUMAN-VERIFY 낱말만으로는 증거가 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-commit-evidence T1'
$ev = New-EvidenceRepo @("문서: T1 — 한다`n`n검증 결과: HUMAN-VERIFY — 화면 배치는 검증 스킬이 없어 사용자 확인`nRED: t.ps1 → FAIL`nAcceptance: grep 1 — HUMAN-VERIFY — 검증 스킬 없음")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 검증 결과 줄의 HUMAN-VERIFY 와 사유는 증거로 받는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$cpVer = "설정: v1.2.3 — 버전`n`n검증 결과: json → OK"
$cpTwoVer = $cpDone.Replace("`n## 검증 방법", "`n### T2. 버전`n`n- [x] **T2-1** 버전을 1.2.3 으로 올린다`n`n## 검증 방법")
$cpTwoPlain = $cpDone.Replace("`n## 검증 방법", "`n### T2. 마무리`n`n- [x] **T2-1** 마무리한다`n`n## 검증 방법")
$ev = New-EvidenceRepo @($cpOk, $cpVer)
$r = Invoke-CheckEvidence $cpTwoVer $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: Release 형식 버전 커밋은 그 버전을 적은 마지막 task 의 커밋이다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @($cpVer)
$r = Invoke-CheckEvidence $cpTwoVer $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 버전 커밋은 마지막이 아닌 task 의 커밋이 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-task-commit T1'
$ev = New-EvidenceRepo @($cpOk, $cpVer)
$r = Invoke-CheckEvidence $cpTwoPlain $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 버전을 적지 않은 마지막 task 에는 버전 커밋을 치지 않는다" -R $r -ExpectExit 1 -ExpectContains 'no-task-commit T2'
$cpSkip = $cpBase.Replace('- [ ] **T1-1** 한다', '- [x] **T1-1** (불요 — 근거)').Replace("## 검증 방법`n", "### T2. 둘`n`n- [ ] **T2-1** 아직`n- **Files**: ``b.ps1`` [면제 ①] 문서`n- **Acceptance**: 참`n- **검증**: ``run`` → OK`n`n## 검증 방법`n")
$ev = New-EvidenceRepo @()
$r = Invoke-CheckEvidence $cpSkip $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 전부 불요인 task 와 열린 task 는 대조하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$cpDash = $cpBase.Replace('- [ ] **T1-1** 한다', "- [x] **T1-1** 한다`n- [-] **T1-2** 남김")
$r = Invoke-CheckEvidence $cpDash $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: [x]+[-] task 는 닫힌 task 가 아니라 대조하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$cpUpper = $cpBase.Replace('- [ ] **T1-1** 한다', '- [X] **T1-1** 한다')
$r = Invoke-CheckEvidence $cpUpper $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: [X] 뿐인 task 는 닫힌 task 로 대조한다" -R $r -ExpectExit 1 -ExpectContains 'no-task-commit T1'
$r = Invoke-CheckEvidence $cpDone $ev.dir 'deadbeefdeadbeef'
Assert-Case -Name "check-plan 증거: 없는 BASE 는 ERROR 와 exit 2" -R $r -ExpectExit 2 -ExpectContains 'check-plan: ERROR bad-base'
$cpNoGit = Join-Path $cpRoot 'ev-nogit'
New-Item -ItemType Directory -Path $cpNoGit -Force | Out-Null
$r = Invoke-CheckEvidence $cpDone $cpNoGit 'HEAD'
Assert-Case -Name "check-plan 증거: git 밖이면 ERROR no-git 와 exit 2" -R $r -ExpectExit 2 -ExpectContains 'check-plan: ERROR no-git'
if ($cpWinPs) {
    $ev = New-EvidenceRepo @($cpOk)
    $r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base $cpWinPs.Source
    Assert-Case -Name "check-plan 증거: PS 5.1 에서 한글 제목·본문 증거를 읽어 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
    $ev = New-EvidenceRepo @("기능: T1 — 한다`n`n무엇을 바꿨는지만 적었다")
    $r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base $cpWinPs.Source
    Assert-Case -Name "check-plan 증거: PS 5.1 에서도 본문 증거 없음을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'no-commit-evidence T1'
} else {
    Assert-Case -Name "check-plan 증거: PS 5.1 에서 한글 제목·본문 증거를 읽어 통과한다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
    Assert-Case -Name "check-plan 증거: PS 5.1 에서도 본문 증거 없음을 잡는다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 1 -ExpectContains 'no-commit-evidence T1'
}

$cpAcc3 = $cpDone.Replace('`grep -c x a.ps1` ≥1 (착수 0)', '`grep -c x a.ps1` ≥1 (착수 0) · `run` exit 0 (착수 1) · 문서를 갱신했다')
$cpAccLine2 = "`nAcceptance: run exit 0 — 참"
$cpAccLine3 = "`nAcceptance: 문서 갱신 — 참"
$ev = New-EvidenceRepo @($cpOk + $cpAccLine2)
$r = Invoke-CheckEvidence $cpAcc3 $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: Acceptance 항목 3 에 판정 줄이 2 면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'acceptance-evidence T1 2/3'
$ev = New-EvidenceRepo @($cpOk + $cpAccLine2 + $cpAccLine3)
$r = Invoke-CheckEvidence $cpAcc3 $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: Acceptance 항목 3 에 판정 줄이 3 이면 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$cpAccInner = $cpDone.Replace('`grep -c x a.ps1` ≥1 (착수 0)', '`grep -c "a · b" a.ps1` ≥1 (착수 0 · 기준 0) · 문서를 갱신했다')
$ev = New-EvidenceRepo @($cpOk + $cpAccLine3)
$r = Invoke-CheckEvidence $cpAccInner $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 백틱·괄호 안의 가운뎃점은 Acceptance 항목으로 세지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$cpAccAdj = $cpDone.Replace('`grep -c x a.ps1` ≥1 (착수 0)', '`grep -c x` 가 `a.ps1`·보조 `b.ps1`·`c.ps1` 에서 각 ≥1 (착수 0) · 문서를 갱신했다')
$ev = New-EvidenceRepo @($cpOk + $cpAccLine3)
$r = Invoke-CheckEvidence $cpAccAdj $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 백틱 스팬 사이의 붙은 가운뎃점은 스팬을 지워도 Acceptance 항목 경계가 아니다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @("기능: T1 — 한다`n`n검증 결과: run → OK`n- RED(구현 전): t.ps1 → FAIL`n- Acceptance: grep 1 — 참`n- Acceptance: run exit 0 — 참`n- Acceptance: 문서 갱신 — 참")
$r = Invoke-CheckEvidence $cpAcc3 $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 불릿 머리의 Acceptance 판정 줄도 센다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @("기능: T1 — 한다`n`n무엇을 바꿨는지만 적었다")
$r = Invoke-CheckEvidence $cpAcc3 $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 본문 증거가 없는 task 에는 Acceptance 위반을 겹쳐 내지 않는다" -R $r -ExpectExit 1 -ExpectNotContains 'acceptance-evidence'

$cpGoal4 = $cpDone + "`n## Progress Log`n`n- 4번 검증: abc · clean`n"
$ev = New-EvidenceRepo @($cpOk)
$r = Invoke-CheckEvidence $cpGoal4 $ev.dir $ev.base
Assert-Case -Name "check-plan Goal: 4번 뒤 G1 실측 줄이 없으면 잡는다 (CG-missing)" -R $r -ExpectExit 1 -ExpectContains 'no-goal-measure G1'
$r = Invoke-CheckEvidence ($cpGoal4 + "- G1: run → OK — 참`n") $ev.dir $ev.base
Assert-Case -Name "check-plan Goal: Progress Log 의 「- G1:」 줄이면 통과한다 (CG-progress)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckEvidence ($cpGoal4 + "- G10: 다른 기준`n") $ev.dir $ev.base
Assert-Case -Name "check-plan Goal: G10 줄은 G1 실측이 아니다 (CG-prefix)" -R $r -ExpectExit 1 -ExpectContains 'no-goal-measure G1'
$evG = New-EvidenceRepo @($cpOk + "`nG1: run → OK — 참")
$r = Invoke-CheckEvidence $cpGoal4 $evG.dir $evG.base
Assert-Case -Name "check-plan Goal: 커밋 본문의 「G1:」 줄도 실측으로 센다 (CG-commit)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan Goal: 4번 검증 줄 전이면 위반이 아니라 note goal-pending 이다 (CG-pending)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note goal-pending G1'
$cpGoalHv = $cpGoal4.Replace('| G1 | 참 | `run` |', "| G1 | 참 | ``run`` |`n| G2 | 눈 | HUMAN-VERIFY — 화면 배치 |") + "- G1: run → OK — 참`n"
$r = Invoke-CheckEvidence $cpGoalHv $ev.dir $ev.base
Assert-Case -Name "check-plan Goal: 측정 방법이 HUMAN-VERIFY 인 행은 재지 않는다 (CG-human)" -R $r -ExpectExit 0 -ExpectNotContains 'G2'
$cpGoalOpen = $cpDash + "`n## Progress Log`n`n- 4번 검증: abc · clean`n"
$r = Invoke-CheckEvidence $cpGoalOpen $ev.dir $ev.base
Assert-Case -Name "check-plan Goal: 열린 task 가 있으면 재지 않고 skip 을 낸다 (CG-open)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: skip goal-measure open-task'

$cpOrigin = $cpDone.Replace('- **Acceptance**:', "- **원본**: ``upstream/a.cs`` — 옮김`n- **Acceptance**:") + "`n## Progress Log`n`n"
$cpNoBasis = '- 판정: T1 원본 목록 대신 표를 썼다 — 더 단순 — 근거: 없음 — 틀리면: 재작업 → 비용'
$ev = New-EvidenceRepo @($cpOk)
$r = Invoke-CheckEvidence ($cpOrigin + $cpNoBasis + "`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 원본 줄 task 의 근거 없는 「대신」 판정 줄을 잡는다 (CO-instead)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: T1-1 원본 정렬은 옮기지 않음 — 쓰지 않음 — 근거: ``a.ps1:3`` — 틀리면: 재작업`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 「옮기지 않음」 판정 줄의 파일 근거는 근거가 아니다 (CO-skip)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정(정정): T1 원본 목록 대신 표를 썼다 — 더 단순`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 근거 칸이 없는 판정(정정) 줄도 잡는다 (CO-nobasis)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$r = Invoke-CheckEvidence (($cpOrigin + $cpNoBasis + "`n").Replace('- [x] **T1-1** 한다', '- [ ] **T1-1** 한다')) $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 열린 task 의 판정 줄도 잰다 (CO-open)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$cpBasisOk = @(
    '- 판정: T1 원본 목록 대신 표를 썼다 — API 없음 — 근거: `dotnet build` → error CS0117 — 틀리면: 재작업',
    '- 판정: T1 원본 정렬은 옮기지 않음 — 사용자 결정 — 근거: 사용자 답 「빼라」 — 틀리면: 재작업',
    '- 판정: T1 원본 메뉴 대신 버튼 — 코디네이터 결정 — 근거: ask 답 q-12 — 틀리면: 재작업') -join "`n"
$r = Invoke-CheckEvidence ($cpOrigin + $cpBasisOk + "`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 출력·사용자 답·ask 답 근거는 통과한다 (CO-basis)" -R $r -ExpectExit 0 -ExpectNotContains 'origin-unjustified'
$r = Invoke-CheckEvidence ($cpDone + "`n## Progress Log`n`n" + $cpNoBasis + "`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 원본 줄이 없는 task 의 판정 줄은 재지 않는다 (CO-none)" -R $r -ExpectExit 0 -ExpectNotContains 'origin-unjustified'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정(정정): D1 원본 목록 대신 표 — 더 단순 — 근거: 없음`n- 판정: T1 읽기 순서를 정한다 — 근거: 없음 — 틀리면: 재작업`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: T 가 아닌 지목과 이탈 낱말 없는 판정 줄은 재지 않는다 (CO-scope)" -R $r -ExpectExit 0 -ExpectNotContains 'origin-unjustified'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: T1 원본의 수 꼬리는 빼고 잰다 — 근거: ``ActivityItem`` 필드 — 틀리면: 재작업`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 「빼고」 판정 줄의 필드 근거는 근거가 아니다 (CO-omit)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: T1 원본 툴팁은 생략 — 근거: 없음`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 「생략」 판정 줄도 잡는다 (CO-omit-skip)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: T1 원본 정렬 옵션 제외 — 근거: 없음`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 「제외」 판정 줄도 잡는다 (CO-omit-exclude)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: T1 원본 꼬리를 뺀 목록 — 근거: ``cargo test`` → 3 passed — 틀리면: 재작업`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 「뺀」 판정 줄도 출력 근거면 통과한다 (CO-omit-basis)" -R $r -ExpectExit 0 -ExpectNotContains 'origin-unjustified'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: 원본 출처 팝오버는 옮기지 않음 — 미리보기가 늘 빔 — 근거: src/detail.rs access_rows — 틀리면: 팝오버 추가`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 작업 번호 없이 시작하는 판정 줄도 원본 task 의 판정으로 잰다 (CO-untagged)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified untagged'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: T1 원본 메뉴 대신 버튼 — 근거: Orca a.tsx ``n === 0 → null`` — 틀리면: 재작업`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 근거 칸의 코드 인용 속 화살표는 출력 근거가 아니다 (CO-code-arrow)" -R $r -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
$r = Invoke-CheckEvidence ($cpOrigin + "- 판정: 원본 메뉴 대신 버튼 — 근거: ask 답 q-3 — 틀리면: 재작업`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 작업 번호 없는 판정 줄도 답 근거면 통과한다 (CO-untagged-basis)" -R $r -ExpectExit 0 -ExpectNotContains 'origin-unjustified'
$r = Invoke-CheckEvidence ($cpDone + "`n## Progress Log`n`n- 판정: 원본 정렬은 옮기지 않음 — 근거: 없음`n") $ev.dir $ev.base
Assert-Case -Name "check-plan 원본: 원본 task 가 없는 plan 의 작업 번호 없는 판정 줄은 재지 않는다 (CO-untagged-none)" -R $r -ExpectExit 0 -ExpectNotContains 'origin-unjustified'

$ev = New-EvidenceRepo @()
[System.IO.File]::WriteAllText((Join-Path $ev.dir 'AGENTS.md'), "# AGENTS.md`n`n- **Plan check**: ``exit 3```n", (New-Object System.Text.UTF8Encoding($false)))
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan Plan check: -Base 모드에서는 돌리지 않는다" -R $r -ExpectExit 1 -ExpectNotContains 'plan-check'

$evRi = New-EvidenceRepo @($cpOk)
function Invoke-RemainingIssue([string]$Deferred, [string]$Approval = '> 승인: <date>') {
    $text = $cpDone.Replace("## Deferred / Follow-up`n`n없음", "## Deferred / Follow-up`n`n" + $Deferred).Replace('> 승인: <date>', $Approval)
    return Invoke-CheckEvidence $text $evRi.dir $evRi.base
}
$riNext = '> 승인: 2026-01-01 · 화면 Y · 다음 회차 1'
$r = Invoke-RemainingIssue '- **검증 못 함** — 골든을 돌리지 않았다'
Assert-Case -Name "check-plan 남은 이슈: 마커 없는 Deferred 항목을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'remaining-issue no-marker'
$r = Invoke-RemainingIssue '- `[미판정]` **X** — 본문'
Assert-Case -Name "check-plan 남은 이슈: [미판정] 항목을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'remaining-issue unjudged'
$r = Invoke-RemainingIssue '- `[등재]` **X** — 하지 않은 작업'
Assert-Case -Name "check-plan 남은 이슈: 넘김 사유 없는 [등재] 를 잡는다" -R $r -ExpectExit 1 -ExpectContains 'remaining-issue no-reason'
$r = Invoke-RemainingIssue '- `[등재]` **X** — 경고 조건을 바꾼다 — 넘김 사유 ②(의도된 동작 변경)'
Assert-Case -Name "check-plan 남은 이슈: 넘김 사유 ② 가 있는 [등재] 는 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-RemainingIssue "- ``[등재]`` **X** — 테이블을 지운다`n  넘김 사유 ①(DB 삭제 승인)"
Assert-Case -Name "check-plan 남은 이슈: 이어지는 줄의 넘김 사유도 센다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-RemainingIssue '- `[등재]` **X** — 넘김 사유: 다른 종류의 세션'
Assert-Case -Name "check-plan 남은 이슈: 「넘김 사유: 다른 종류의 세션」 은 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-RemainingIssue '- `[미등재:대장 없음]` **X** — 본문'
Assert-Case -Name "check-plan 남은 이슈: 넘김 사유 없는 [미등재:대장 없음] 을 잡는다" -R $r -ExpectExit 1 -ExpectContains 'remaining-issue no-reason'
$r = Invoke-RemainingIssue "- ``[미등재:하니스 결함]`` **X** — 본문`n- ``[미등재:파일 수정 아님]`` **Y** — 교훈`n- ``[1회 실패]`` 원인 — 해결"
Assert-Case -Name "check-plan 남은 이슈: 하니스 결함·버림·1회 실패 마커는 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-RemainingIssue '- `[다음 회차]` **T6** — 남은 절 (근거: abc1234)' $riNext
Assert-Case -Name "check-plan 남은 이슈: 승인 표지 수 안의 [다음 회차] 는 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-RemainingIssue '- `[다음 회차]` **T6** — 남은 절' $riNext
Assert-Case -Name "check-plan 남은 이슈: 근거 없는 [다음 회차] 를 잡는다" -R $r -ExpectExit 1 -ExpectContains 'remaining-issue no-basis'
$r = Invoke-RemainingIssue "- ``[다음 회차]`` **T6** — 남은 절 (근거: abc1234)`n- ``[다음 회차]`` **T7** — 검증 못 한 것 (근거: abc1234)" $riNext
Assert-Case -Name "check-plan 남은 이슈: 승인 표지 수를 넘은 [다음 회차] 를 잡는다" -R $r -ExpectExit 1 -ExpectContains 'remaining-issue over-approved'
$r = Invoke-RemainingIssue '- `[다음 회차]` **T6** — 남은 절 (근거: abc1234)' '> 승인: 2026-01-01 · 화면 Y'
Assert-Case -Name "check-plan 남은 이슈: 승인 표지에 수가 없으면 [다음 회차] 를 0 건 허용으로 본다" -R $r -ExpectExit 1 -ExpectContains 'remaining-issue over-approved'
$r = Invoke-RemainingIssue "``````text`n- ``[등재]`` **예시** — 본문`n``````"
Assert-Case -Name "check-plan 남은 이슈: 펜스 안 예시는 세지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$r = Invoke-RemainingIssue '없음'
Assert-Case -Name "check-plan 남은 이슈: 없음 이면 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'

$cpNoRed = "기능: T1 — 한다`n`n검증 결과: run → OK`nAcceptance: grep 1 — 참"
$ev = New-EvidenceRepo @($cpNoRed)
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: (RED) 케이스 task 의 커밋 본문에 RED 표지가 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'no-red-evidence T1'
$ev = New-EvidenceRepo @($cpNoRed + "`nRED(미확인): 못 봤다")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 정한 셋 밖의 RED(조건) 은 표지가 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-red-evidence T1'
$ev = New-EvidenceRepo @($cpNoRed + "`nRED: 미확인 — 뒤 task 가 구현 파일을 고쳐 복원 불가")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: RED 미확인 종결 표지는 위반이 아니라 note 로 낸다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note red-unverified T1'
$ev = New-EvidenceRepo @($cpNoRed + "`nRED: t.ps1 → FAIL")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 줄 머리 RED: 표지는 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @($cpNoRed + "`n- RED(사후 — abc1234^ 구현 복원): t.ps1 → FAIL")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: RED(사후 …) 표지는 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @($cpNoRed + "`nRED(구현 전): 미확인 — 케이스와 구현을 한 번에 씀")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: RED(구현 전): 미확인 은 위반이 아니라 note 로 낸다 (CP-redparen)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note red-unverified T1'
$ev = New-EvidenceRepo @($cpNoRed + "`n- RED(구현 전): 미확인. 케이스를 구현과 같은 차례에 썼다.")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 불릿 RED(구현 전): 미확인. 도 note 로 낸다 (CP-redparen-dot)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note red-unverified T1'
$ev = New-EvidenceRepo @($cpNoRed + "`nRED(사후 — abc1234^ 복원 불가): 미확인 — 뒤 task 가 덮음")
$r = Invoke-CheckEvidence $cpDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: RED(사후 …): 미확인 도 note 로 낸다 (CP-redparen-post)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note red-unverified T1'
$cpGreenOnly = $cpDone.Replace('케이스 `t.ps1` (RED)', '케이스 `t.ps1` (GREEN — 회귀)')
$ev = New-EvidenceRepo @($cpNoRed)
$r = Invoke-CheckEvidence $cpGreenOnly $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: (RED) 케이스가 없는 task 는 RED 표지를 요구하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'

$cpScrDone = (New-ScreenPlan $cpScreen).Replace('- [ ] **T1-1** 한다', '- [x] **T1-1** 한다')
$cpScrTail = ' · 스크린샷 demo.png · 시나리오 메뉴→데모 열기 · 통과 조건 데모 창이 보인다'
$cpVerifyOn = "# AGENTS.md`n`n- **Verify (앱 조작)**: ``.claude/skills/verify-demo/```n"
function Set-EvidenceAgents([string]$Dir, [string]$Text) {
    [System.IO.File]::WriteAllText((Join-Path $Dir 'AGENTS.md'), $Text, (New-Object System.Text.UTF8Encoding($false)))
}
$ev = New-EvidenceRepo @($cpOk)
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 화면 task 의 커밋 본문에 화면 판정 줄이 없으면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'no-screen-verdict T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: HEAD 참" + $cpScrTail)
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 화면: HEAD 참 줄이 있으면 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @($cpOk + "`n화면: HEAD 거짓" + $cpScrTail)
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 화면 판정이 거짓뿐이면 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-false T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY)" + $cpScrTail)
Set-EvidenceAgents $ev.dir $cpVerifyOn
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 검증 스킬이 있는 레포의 사유 없는 미촬영은 잡는다" -R $r -ExpectExit 1 -ExpectContains 'screen-unshot T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 Launch 가 세 번 실패 · 시도 karina-computer-use" + $cpScrTail)
Set-EvidenceAgents $ev.dir $cpVerifyOn
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 검증 스킬이 있어도 사유·시도를 단 미촬영은 note 로 낸다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note screen-unshot-reason T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 Launch 가 세 번 실패" + $cpScrTail)
Set-EvidenceAgents $ev.dir $cpVerifyOn
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 검증 스킬이 있는 레포의 시도 칸 없는 미촬영은 잡는다 (CP-attempt)" -R $r -ExpectExit 1 -ExpectContains 'screen-unshot-attempt T1'
foreach ($cpEmpty in @('없음', '—', '-', '없음 — 도구 막힘', '없음(이 커밋 뒤 바로 재실행)')) {
    $ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 회차 끝 재실행에 묶어 · 시도 " + $cpEmpty)
    Set-EvidenceAgents $ev.dir $cpVerifyOn
    $r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
    Assert-Case -Name "check-plan 증거: 시도 칸 값이 「$cpEmpty」 면 시도 없음으로 잡는다 (CP-attempt-empty)" -R $r -ExpectExit 1 -ExpectContains 'screen-unshot-attempt T1'
}
foreach ($cpMeans in @('-NoProfile 재기동', 'image-diff 재촬영')) {
    $ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 Launch 가 세 번 실패 · 시도 " + $cpMeans)
    Set-EvidenceAgents $ev.dir $cpVerifyOn
    $r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
    Assert-Case -Name "check-plan 증거: 시도 칸 값 「$cpMeans」 은 시도로 받아 note 로 낸다 (CP-attempt-means)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note screen-unshot-reason T1'
}
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 Launch ERROR 창 없음" + $cpScrTail)
Set-EvidenceAgents $ev.dir $cpVerifyOn
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 사유에 ERROR 가 있어도 image-diff 가 아니면 시도 칸이 필요하다 (CP-attempt-err)" -R $r -ExpectExit 1 -ExpectContains 'screen-unshot-attempt T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 기준선 흔들림 12 px bbox 1,2,3,4" + $cpScrTail)
Set-EvidenceAgents $ev.dir $cpVerifyOn
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 기준선 흔들림 사유는 시도 칸 없이 note 로 낸다 (CP-attempt-base)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note screen-unshot-reason T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 image-diff: ERROR size 10x10 vs 12x12" + $cpScrTail)
Set-EvidenceAgents $ev.dir $cpVerifyOn
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: image-diff ERROR 사유는 시도 칸 없이 note 로 낸다 (CP-attempt-diff)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: note screen-unshot-reason T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY) · 사유 Launch 가 세 번 실패" + $cpScrTail)
Set-EvidenceAgents $ev.dir "# AGENTS.md`n`n- **Verify (앱 조작)**: 없음`n"
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: Verify 가 없음인 레포는 시도 칸 없는 미촬영도 통과한다 (CP-attempt-off)" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY)" + $cpScrTail)
Set-EvidenceAgents $ev.dir "# AGENTS.md`n`n- **Verify (앱 조작)**: 없음`n"
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: Verify 가 없음인 레포의 미촬영은 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$ev = New-EvidenceRepo @($cpOk + "`n화면: 미촬영(HUMAN-VERIFY)" + $cpScrTail)
Set-EvidenceAgents $ev.dir "# AGENTS.md`n`n- **Build**: ``run```n"
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: Verify 줄이 없는 레포의 미촬영은 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: 0 problems'
$cpBatch = "문서: 화면 일괄 판정 — T1`n`n"
$ev = New-EvidenceRepo @($cpOk, ($cpBatch + "화면: T1 HEAD 참" + $cpScrTail))
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 일괄 커밋의 화면: T1 HEAD 참 지목 줄은 T1 판정이 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-screen-verdict T1'
$ev = New-EvidenceRepo @($cpOk, ($cpBatch + "화면: T1 미촬영(HUMAN-VERIFY) · 사유 Launch 가 세 번 실패 · 시도 karina-browser-use" + $cpScrTail))
Set-EvidenceAgents $ev.dir $cpVerifyOn
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 일괄 커밋의 지목 미촬영 줄도 T1 판정이 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-screen-verdict T1'
$ev = New-EvidenceRepo @($cpOk + "`n화면: T2 HEAD 참" + $cpScrTail)
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: T1 커밋 안의 화면: T2 지목 줄은 T1 판정이 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-screen-verdict T1'
$ev = New-EvidenceRepo @($cpOk, ($cpBatch + "화면: T10 HEAD 참" + $cpScrTail))
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 화면: T10 지목 줄은 T1 판정이 아니다" -R $r -ExpectExit 1 -ExpectContains 'no-screen-verdict T1'
$ev = New-EvidenceRepo @(($cpBatch + "화면: T1 HEAD 참" + $cpScrTail))
$r = Invoke-CheckEvidence $cpScrDone $ev.dir $ev.base
Assert-Case -Name "check-plan 증거: 지목 줄은 T1 완료 커밋을 대신하지 않는다" -R $r -ExpectExit 1 -ExpectContains 'no-task-commit T1'

$cpOutRepo = Join-Path $cpRoot 'outside-repo'
New-Item -ItemType Directory -Path $cpOutRepo -Force | Out-Null
& git -C $cpOutRepo init -q 2>$null
$cpFilesLine = '- **Files**: `a.ps1` · 케이스 `t.ps1` (RED)'
$cpOutsideOnly = $cpBase.Replace($cpFilesLine, '- **Files**: `C:\zz-outside\x.ps1` [면제 ① — 다른 레포]')
$r = Invoke-CheckPlan $cpOutsideOnly $cpOutRepo
Assert-Case -Name "check-plan: 레포 밖 Files 만인 task 에 증거 커밋 항목이 없으면 outside-evidence" -R $r -ExpectExit 1 -ExpectContains 'outside-evidence T1'
$r = Invoke-CheckPlan ($cpOutsideOnly.Replace('- [ ] **T1-1** 한다', ('- [ ] **T1-1** 한다' + "`n" + '- [ ] **T1-2** 증거 커밋 `git commit --allow-empty`'))) $cpOutRepo
Assert-Case -Name "check-plan: 레포 밖 Files task 에 --allow-empty 증거 항목이 있으면 통과" -R $r -ExpectExit 0 -ExpectNotContains 'outside-evidence'
$r = Invoke-CheckPlan ($cpBase.Replace($cpFilesLine, '- **Files**: `a.ps1` · `C:\zz-outside\x.ps1` · 케이스 `t.ps1` (RED)')) $cpOutRepo
Assert-Case -Name "check-plan: 레포 안 경로가 섞인 Files 는 outside-evidence 를 내지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'outside-evidence'
$r = Invoke-CheckPlan ($cpBase.Replace($cpFilesLine, ('- **Files**: `' + (Join-Path $cpOutRepo 'x.ps1') + '` [면제 ① — 문서]'))) $cpOutRepo
Assert-Case -Name "check-plan: 레포 안 절대 경로만인 Files 는 outside-evidence 를 내지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'outside-evidence'
$r = Invoke-CheckPlan ($cpBase.Replace($cpFilesLine, '- **Files**: `~/.claude/CLAUDE.md` [면제 ① — 글로벌 지침]')) $cpOutRepo
Assert-Case -Name "check-plan: ~ 로 시작하는 홈 경로만인 Files 도 레포 밖이라 outside-evidence" -R $r -ExpectExit 1 -ExpectContains 'outside-evidence T1'
$r = Invoke-CheckPlan $cpOutsideOnly
Assert-Case -Name "check-plan: git 밖 plan 은 outside-evidence 를 재지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'outside-evidence'
$cpAngle = $cpBase.Replace($cpFilesLine, '- **Files**: `<봇 홈>\.karina\bot-tools.json` [면제 ① — 문서]')
$cpElse = $cpBase.Replace($cpFilesLine, '- **Files**: `C:\elsewhere\a.rs` [면제 ① — 다른 레포]')
if ($cpWinPs) {
    $r = Invoke-CheckPlan $cpAngle $cpOutRepo $cpWinPs.Source
    Assert-Case -Name "check-plan: PS 5.1 에서 <…> 가 든 Files 칸은 예외 없이 레포 안으로 읽는다 (CP-ps51-angle)" -R $r -ExpectExit 0 -ExpectNotContains 'Exception'
    Assert-Case -Name "check-plan: PS 5.1 의 <…> Files 칸은 outside-evidence 가 아니다 (CP-ps51-angle-inside)" -R $r -ExpectExit 0 -ExpectNotContains 'outside-evidence'
    $r = Invoke-CheckPlan $cpElse $cpOutRepo $cpWinPs.Source
    Assert-Case -Name "check-plan: PS 5.1 에서도 레포 밖 절대 경로는 outside-evidence (CP-ps51-outside)" -R $r -ExpectExit 1 -ExpectContains 'outside-evidence T1'
} else {
    Assert-Case -Name "check-plan: PS 5.1 에서 <…> 가 든 Files 칸은 예외 없이 레포 안으로 읽는다 (CP-ps51-angle)" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectNotContains 'Exception'
    Assert-Case -Name "check-plan: PS 5.1 의 <…> Files 칸은 outside-evidence 가 아니다 (CP-ps51-angle-inside)" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectNotContains 'outside-evidence'
    Assert-Case -Name "check-plan: PS 5.1 에서도 레포 밖 절대 경로는 outside-evidence (CP-ps51-outside)" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 1 -ExpectContains 'outside-evidence T1'
}
}

if (Test-ScenarioUnit 2) {
function New-GroupPlan([string]$Group, [string[]]$Files, [hashtable]$Extra = @{}) {
    $tasks = ''
    for ($i = 1; $i -le $Files.Count; $i++) {
        $more = if ($Extra.ContainsKey($i)) { $Extra[$i] + "`n" } else { '' }
        $tasks += "### T$i. 일`n`n- [ ] **T$i-1** 한다`n- **Files**: " + $Files[$i - 1] + "`n" + $more + "- **Acceptance**: 없음`n- **검증**: ``run`` → OK`n`n"
    }
    $head = if ($Group) { "> 병렬 그룹: $Group — 근거: 데모`n`n" } else { '' }
    $start = $cpBase.IndexOf('### T1.')
    $end = $cpBase.IndexOf('## 검증 방법')
    return $cpBase.Substring(0, $start) + $head + $tasks + $cpBase.Substring($end)
}
$cpGf = @('`a.ps1` · 케이스 `ta.ps1` (RED)', '`b.ps1` · 케이스 `tb.ps1` (RED)', '`c.ps1` · 케이스 `tc.ps1` (RED)', '`d.ps1` · 케이스 `td.ps1` (RED)')
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2·T3·T4' $cpGf)
Assert-Case -Name "check-plan 병렬: 그룹이 넷이면 parallel-size" -R $r -ExpectExit 1 -ExpectContains 'parallel-size'
$r = Invoke-CheckPlan (New-GroupPlan 'T1 | T2·T3' $cpGf)
Assert-Case -Name "check-plan 병렬: task 하나뿐인 그룹은 parallel-size" -R $r -ExpectExit 1 -ExpectContains 'parallel-size'
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T3' $cpGf)
Assert-Case -Name "check-plan 병렬: 이웃하지 않은 번호는 parallel-order" -R $r -ExpectExit 1 -ExpectContains 'parallel-order'
$r = Invoke-CheckPlan (New-GroupPlan 'T3·T4' $cpGf[0..2])
Assert-Case -Name "check-plan 병렬: 없는 task 는 parallel-task missing" -R $r -ExpectExit 1 -ExpectContains 'parallel-task T4 missing'
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2' @($cpGf[0], '`a.ps1` · 케이스 `tb.ps1` (RED)'))
Assert-Case -Name "check-plan 병렬: Files 가 겹치면 parallel-overlap" -R $r -ExpectExit 1 -ExpectContains 'parallel-overlap T1 T2'
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2' $cpGf[0..1] @{ 2 = $cpScreen })
Assert-Case -Name "check-plan 병렬: 화면 줄 task 는 parallel-task screen" -R $r -ExpectExit 1 -ExpectContains 'parallel-task T2 screen'
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2' $cpGf[0..1] @{ 2 = '- **성능**: 지표 시간 · 측정 방법 교대 · 착수 기준값 1초 · 실패 수치 2초' })
Assert-Case -Name "check-plan 병렬: 성능 줄 task 는 parallel-task perf" -R $r -ExpectExit 1 -ExpectContains 'parallel-task T2 perf'
$cpGrRepo = Join-Path $cpRoot 'group-repo'
New-Item -ItemType Directory -Path $cpGrRepo -Force | Out-Null
& git -C $cpGrRepo init -q 2>$null
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2' @($cpGf[0], '`C:\zz-outside\x.ps1` [면제 ① — 다른 레포]') @{ 2 = '- [ ] **T2-2** 증거 커밋 `git commit --allow-empty`' }) $cpGrRepo
Assert-Case -Name "check-plan 병렬: 레포 밖 Files task 는 parallel-task outside" -R $r -ExpectExit 1 -ExpectContains 'parallel-task T2 outside'
$cpGrAngle = New-GroupPlan 'T1·T2' @($cpGf[0], '`<봇 홈>\.karina\bot-tools.json` · 케이스 `tb.ps1` (RED)')
if ($cpWinPs) {
    $r = Invoke-CheckPlan $cpGrAngle $cpGrRepo $cpWinPs.Source
    Assert-Case -Name "check-plan 병렬: PS 5.1 에서 <…> Files 칸은 예외도 parallel-task outside 도 내지 않는다 (CP-ps51-group)" -R $r -ExpectExit 0 -ExpectNotContains 'Exception'
} else {
    Assert-Case -Name "check-plan 병렬: PS 5.1 에서 <…> Files 칸은 예외도 parallel-task outside 도 내지 않는다 (CP-ps51-group)" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectNotContains 'Exception'
}
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2 | T3·T4' $cpGf)
Assert-Case -Name "check-plan 병렬: 조건이 맞는 그룹 둘은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'parallel-'
$r = Invoke-CheckPlan (New-GroupPlan '' $cpGf)
Assert-Case -Name "check-plan 병렬: 그룹 줄이 없으면 재지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'parallel-'
function New-CpCacheRepo([string]$Name, [string]$Ignore, [string]$Dir) {
    $root = Join-Path $cpRoot $Name
    New-Item -ItemType Directory -Path (Join-Path $root $Dir) -Force | Out-Null
    & git -C $root init -q 2>$null
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText((Join-Path $root '.gitignore'), $Ignore, $utf8)
    [System.IO.File]::WriteAllText((Join-Path (Join-Path $root $Dir) 'x.bin'), 'x', $utf8)
    [System.IO.File]::WriteAllText((Join-Path (Split-Path -Parent (Join-Path $root $Dir)) 'keep.txt'), 'k', $utf8)
    return $root
}
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2' $cpGf[0..1]) (New-CpCacheRepo 'cold-target' "target/`n" 'target')
Assert-Case -Name "check-plan 병렬: ignored 빌드 캐시 target/ 이 있는 레포의 그룹은 parallel-cold" -R $r -ExpectExit 1 -ExpectContains 'parallel-cold target/'
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2' $cpGf[0..1]) (New-CpCacheRepo 'cold-node' "node_modules/`n" 'app/node_modules')
Assert-Case -Name "check-plan 병렬: 하위 폴더의 ignored node_modules 도 parallel-cold" -R $r -ExpectExit 1 -ExpectContains 'parallel-cold app/node_modules/'
$r = Invoke-CheckPlan (New-GroupPlan 'T1·T2' $cpGf[0..1]) (New-CpCacheRepo 'cold-py' "__pycache__/`n" '__pycache__')
Assert-Case -Name "check-plan 병렬: ignored __pycache__ 만 있는 레포의 그룹은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'parallel-cold'
}

if (Test-ScenarioUnit 4) {
$cpPcSeq = 0
function New-PlanCheckDir([string]$AgentsLine, [switch]$Git, [string]$Sub = '') {
    $script:cpPcSeq++
    $root = Join-Path $cpRoot ('pc' + $script:cpPcSeq)
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    $agents = "# AGENTS.md`n`n## Build & Test`n`n" + $(if ($AgentsLine) { "- **Plan check**: ``$AgentsLine`` — 데모`n" } else { "- **Build**: ``run```n" })
    [System.IO.File]::WriteAllText((Join-Path $root 'AGENTS.md'), $agents, (New-Object System.Text.UTF8Encoding($false)))
    if ($Git) { & git -C $root init -q 2>$null }
    $dir = if ($Sub) { Join-Path $root $Sub } else { $root }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    return $dir
}
function Get-PlanCheckLog([string]$Out) {
    if ($Out -notmatch 'log (check-plan-[0-9-]+\.log)') { return '' }
    $tmp = @($env:TMPDIR, $env:TEMP, $env:TMP) | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) } | Select-Object -First 1
    $p = Join-Path (Join-Path (Join-Path $tmp 'karina-plugin') 'scratch') $Matches[1]
    if (Test-Path -LiteralPath $p) { return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) }
    return ''
}

$r = Invoke-CheckPlan $cpBase (New-PlanCheckDir 'exit 3')
Assert-Case -Name "check-plan Plan check: 명령이 실패하면 plan-check 위반을 낸다" -R $r -ExpectExit 1 -ExpectContains 'plan-check exit 3 log check-plan-'
$cpPcAscii = if ($r.out -match '[^\x00-\x7F]') { 'NON-ASCII' } else { 'ASCII-ONLY' }
Assert-Case -Name "check-plan Plan check: 위반 줄도 출력은 ASCII 뿐이다" -R @{ code = $r.code; out = $cpPcAscii } -ExpectExit 1 -ExpectContains 'ASCII-ONLY'
$cpPcTemp = @($env:TEMP, $env:TMP, $env:TMPDIR)
$cpPcIso = Join-Path $cpRoot 'pc-temp'
New-Item -ItemType Directory -Path $cpPcIso -Force | Out-Null
$env:TEMP = $cpPcIso; $env:TMP = $cpPcIso; $env:TMPDIR = $cpPcIso
try {
    $r = Invoke-CheckPlan $cpBase (New-PlanCheckDir 'Write-Output ok')
    $cpPcPassLogs = @(Get-ChildItem -LiteralPath (Join-Path (Join-Path $cpPcIso 'karina-plugin') 'scratch') -Filter 'check-plan-*.log' -ErrorAction SilentlyContinue).Count
    $rFail = Invoke-CheckPlan $cpBase (New-PlanCheckDir 'exit 3')
    $cpPcFailLogs = @(Get-ChildItem -LiteralPath (Join-Path (Join-Path $cpPcIso 'karina-plugin') 'scratch') -Filter 'check-plan-*.log' -ErrorAction SilentlyContinue).Count
} finally {
    $env:TEMP, $env:TMP, $env:TMPDIR = $cpPcTemp
}
Assert-Case -Name "check-plan Plan check: 명령이 성공하면 로그 이름 없는 실행 표지를 내고 통과한다" -R $r -ExpectExit 0 -ExpectContains 'check-plan: ran plan-check exit 0' -ExpectNotContains 'log check-plan-'
Assert-Case -Name "check-plan Plan check: 통과하면 로그 파일을 남기지 않는다" -R @{ code = 0; out = ('pass-logs=' + $cpPcPassLogs) } -ExpectExit 0 -ExpectContains 'pass-logs=0'
Assert-Case -Name "check-plan Plan check: 실패하면 로그 파일을 남긴다" -R @{ code = $rFail.code; out = ('fail-logs=' + ($cpPcFailLogs - $cpPcPassLogs)) } -ExpectExit 1 -ExpectContains 'fail-logs=1'
$cpPcAlt = Join-Path $cpRoot 'pc-tmpdir'
New-Item -ItemType Directory -Path $cpPcAlt -Force | Out-Null
$env:TEMP = $cpPcIso; $env:TMP = $cpPcIso; $env:TMPDIR = $cpPcAlt
try {
    $rAlt = Invoke-CheckPlan $cpBase (New-PlanCheckDir 'exit 3')
    $cpPcAltLogs = @(Get-ChildItem -LiteralPath (Join-Path (Join-Path $cpPcAlt 'karina-plugin') 'scratch') -Filter 'check-plan-*.log' -ErrorAction SilentlyContinue).Count
    $cpPcIsoLogs = @(Get-ChildItem -LiteralPath (Join-Path (Join-Path $cpPcIso 'karina-plugin') 'scratch') -Filter 'check-plan-*.log' -ErrorAction SilentlyContinue).Count
} finally {
    $env:TEMP, $env:TMP, $env:TMPDIR = $cpPcTemp
}
Assert-Case -Name "check-plan Plan check: TMPDIR 가 TEMP 와 다르면 실패 로그를 TMPDIR 아래에 남긴다" -R @{ code = $rAlt.code; out = ('tmpdir-logs=' + $cpPcAltLogs + ' temp-new=' + ($cpPcIsoLogs - $cpPcFailLogs)) } -ExpectExit 1 -ExpectContains 'tmpdir-logs=1 temp-new=0'
$r = Invoke-CheckPlan $cpBase (New-PlanCheckDir 'exit 4' -Git -Sub 'sub/deep')
Assert-Case -Name "check-plan Plan check: plan 이 하위 폴더면 git 최상위까지 올라가 AGENTS.md 를 찾는다" -R $r -ExpectExit 1 -ExpectContains 'plan-check exit 4'
$r = Invoke-CheckPlan $cpBase (New-PlanCheckDir 'if (-not (Test-Path -LiteralPath $env:KARINA_PLAN_PATH)) { exit 5 }; if ((Split-Path -Leaf $env:KARINA_PLAN_PATH) -ne ''plan.md'') { exit 6 }')
Assert-Case -Name "check-plan Plan check: 명령이 KARINA_PLAN_PATH 로 plan 경로를 받는다" -R $r -ExpectExit 0 -ExpectContains 'ran plan-check exit 0'
$r = Invoke-CheckPlan $cpBase (New-PlanCheckDir '')
Assert-Case -Name "check-plan Plan check: 줄이 없으면 아무것도 내지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'plan-check'

$cpHangSeq = 0
function New-PlanCheckHang([int]$Seconds) {
    $script:cpHangSeq++
    $mark = Join-Path $cpRoot ('pc-start-' + $script:cpHangSeq + '.txt')
    return @{ Mark = $mark; Seconds = $Seconds; Command = ('powershell -NoProfile -Command "[IO.File]::WriteAllText(''' + $mark + ''', [DateTime]::UtcNow.Ticks); Start-Sleep ' + $Seconds + '"') }
}
function Test-PlanCheckWaited($Hang) {
    if (-not (Test-Path -LiteralPath $Hang.Mark)) { return $false }
    $born = [long]([System.IO.File]::ReadAllText($Hang.Mark).Trim())
    return ((([DateTime]::UtcNow.Ticks - $born) / 1e7) -ge $Hang.Seconds)
}
$cpHang = New-PlanCheckHang 121
$env:KARINA_PLAN_CHECK_TIMEOUT_SEC = '2'
$cpSw = [System.Diagnostics.Stopwatch]::StartNew()
$r = Invoke-CheckPlan $cpBase (New-PlanCheckDir $cpHang.Command)
$cpSw.Stop()
$cpWaited = Test-PlanCheckWaited $cpHang
Remove-Item Env:KARINA_PLAN_CHECK_TIMEOUT_SEC -ErrorAction SilentlyContinue
Assert-Case -Name "check-plan Plan check: 상한을 넘으면 timeout 위반을 낸다" -R $r -ExpectExit 1 -ExpectContains 'plan-check timeout 2 log check-plan-'
$cpLeft = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*Start-Sleep 121*' }).Count
Assert-Case -Name "check-plan Plan check: 시간 초과 뒤 손자 프로세스가 남지 않고 곧 끝난다" -R @{ code = 0; out = ('left=' + $cpLeft + ' waited=' + $cpWaited + ' sec=' + [int]$cpSw.Elapsed.TotalSeconds) } -ExpectExit 0 -ExpectContains 'left=0 waited=False'

if ($cpWinPs) {
    $r = Invoke-CheckPlan $cpBase (New-PlanCheckDir 'Write-Output ''한글출력''; exit 3') $cpWinPs.Source
    Assert-Case -Name "check-plan Plan check: PS 5.1 에서도 실패를 잡는다" -R $r -ExpectExit 1 -ExpectContains 'plan-check exit 3'
    $cpLog = Get-PlanCheckLog $r.out
    Assert-Case -Name "check-plan Plan check: PS 5.1 로그에 한글 출력이 깨지지 않는다" -R @{ code = 0; out = $cpLog } -ExpectExit 0 -ExpectContains '한글출력'
    $env:KARINA_PLAN_CHECK_TIMEOUT_SEC = '2'
    $cpSw = [System.Diagnostics.Stopwatch]::StartNew()
    $cpHang = New-PlanCheckHang 122
    $r = Invoke-CheckPlan $cpBase (New-PlanCheckDir $cpHang.Command) $cpWinPs.Source
    $cpSw.Stop()
    $cpWaited = Test-PlanCheckWaited $cpHang
    Remove-Item Env:KARINA_PLAN_CHECK_TIMEOUT_SEC -ErrorAction SilentlyContinue
    Assert-Case -Name "check-plan Plan check: PS 5.1 에서도 상한을 넘으면 timeout 위반을 낸다" -R $r -ExpectExit 1 -ExpectContains 'plan-check timeout 2'
    $cpLeft = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*Start-Sleep 122*' }).Count
    Assert-Case -Name "check-plan Plan check: PS 5.1 시간 초과 뒤에도 손자 프로세스가 남지 않고 곧 끝난다" -R @{ code = 0; out = ('left=' + $cpLeft + ' waited=' + $cpWaited + ' sec=' + [int]$cpSw.Elapsed.TotalSeconds) } -ExpectExit 0 -ExpectContains 'left=0 waited=False'
} else {
    Assert-Case -Name "check-plan Plan check: PS 5.1 에서도 실패를 잡는다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 1 -ExpectContains 'plan-check exit 3'
    Assert-Case -Name "check-plan Plan check: PS 5.1 로그에 한글 출력이 깨지지 않는다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectContains '한글출력'
    Assert-Case -Name "check-plan Plan check: PS 5.1 에서도 상한을 넘으면 timeout 위반을 낸다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 1 -ExpectContains 'plan-check timeout 2'
    Assert-Case -Name "check-plan Plan check: PS 5.1 시간 초과 뒤에도 손자 프로세스가 남지 않고 곧 끝난다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectContains 'left=0 waited=False'
}
}

}

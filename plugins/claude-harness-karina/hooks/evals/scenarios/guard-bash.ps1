# scenarios/guard-bash.ps1 — guard-bash 로드 가드 시나리오 (dot-source 대상 부재 시 fail-open 가시화) (dot-source 전용, 단독 실행 금지)
if ((Test-HookSelected @('guard-bash')) -and (Test-ScenarioUnit 1)) {
$noLib = Join-Path $work 'dispatch-nolib'; New-Item -ItemType Directory $noLib -Force | Out-Null
Copy-Item (Join-Path $scriptsDir 'guard-bash.ps1') $noLib -Force
Copy-Item (Join-Path $scriptsDir 'git-commit-match.ps1') $noLib -Force
Copy-Item (Join-Path $scriptsDir 'plan-round.ps1') $noLib -Force
$noLibExe = Join-Path $noLib 'guard-bash.ps1'
# cwd 는 plan.md 없는 사본 폴더 — cwd 를 빼면 require-task-checkbox 가 러너 레포의 실제 plan.md 를 읽어 결과가 갈린다.
$outNoLib = (New-CommitJson $noLib 'T1: x') | pwsh -NoProfile -ExecutionPolicy Bypass -File $noLibExe 2>&1
$rNoLib = @{ code = $LASTEXITCODE; out = (($outNoLib | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 라이브러리 부재 시 커밋 명령에 로드 가드 경고 + exit 0 (fail-open 가시화)" -R $rNoLib -ExpectExit 0 -ExpectContains '로드 실패'

# LZ3 (델타 음성): 부재 + 비커밋 읽기 명령 — 경고는 매 호출 나고 판정은 통과다.
$lz = @{ tool_name = 'Bash'; cwd = $noLib; tool_input = @{ command = 'grep -n x plan.md' } } | ConvertTo-Json -Compress
$o = $lz | pwsh -NoProfile -ExecutionPolicy Bypass -File $noLibExe 2>&1
$r = @{ code = $LASTEXITCODE; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 라이브러리 부재 + 비커밋 읽기 명령도 로드 가드 경고 + exit 0 (LZ3)" -R $r -ExpectExit 0 -ExpectContains '로드 실패'

# LZ4 (양성): 부재여도 block-plan-write 차단은 산다 — 종전 코드는 exit 0 으로 통과시켰다.
$lz = @{ tool_name = 'Bash'; cwd = $noLib; tool_input = @{ command = 'echo x > plan.md' } } | ConvertTo-Json -Compress
$o = $lz | pwsh -NoProfile -ExecutionPolicy Bypass -File $noLibExe 2>&1
$r = @{ code = $LASTEXITCODE; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 라이브러리 부재여도 block-plan-write 차단 유지 (LZ4)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

# LZ5·LZ6 (양성·음성 쌍): 부재여도 require-task-checkbox 가 돈다.
$lzUn = Join-Path $work 'dispatch-nolib-unchecked'; New-Item -ItemType Directory $lzUn -Force | Out-Null
"# plan`n- [ ] T3. 검색 기능" | Set-Content (Join-Path $lzUn 'plan.md')
$lzOk = Join-Path $work 'dispatch-nolib-checked'; New-Item -ItemType Directory $lzOk -Force | Out-Null
"# plan`n- [x] T3. 검색 기능" | Set-Content (Join-Path $lzOk 'plan.md')
$o = (New-CommitJson $lzUn 'T3: 검색 요약') | pwsh -NoProfile -ExecutionPolicy Bypass -File $noLibExe 2>&1
$r = @{ code = $LASTEXITCODE; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 라이브러리 부재여도 미완료 T 커밋 차단 (LZ5)" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$o = (New-CommitJson $lzOk 'T3: 검색 요약') | pwsh -NoProfile -ExecutionPolicy Bypass -File $noLibExe 2>&1
$r = @{ code = $LASTEXITCODE; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 라이브러리 부재 + 완료 [x] T 커밋은 통과 (LZ6)" -R $r -ExpectExit 0 -ExpectContains '로드 실패'

$stubLib = Join-Path $work 'dispatch-stublib'; New-Item -ItemType Directory $stubLib -Force | Out-Null
Copy-Item (Join-Path $scriptsDir 'guard-bash.ps1') $stubLib -Force
Copy-Item (Join-Path $scriptsDir 'git-commit-match.ps1') $stubLib -Force
Copy-Item (Join-Path $scriptsDir 'timed-git.ps1') $stubLib -Force
Copy-Item (Join-Path $scriptsDir 'plan-round.ps1') $stubLib -Force
New-Item -ItemType Directory (Join-Path $stubLib 'rules') -Force | Out-Null
Copy-Item (Join-Path $scriptsDir 'rules/*.json') (Join-Path $stubLib 'rules') -Force
'Set-Content -LiteralPath (Join-Path $PSScriptRoot ''loaded-cs.txt'') x; function Invoke-WarnCommitSecrets { param($data) New-HookResult }' | Set-Content (Join-Path $stubLib 'guard-commit-secrets.ps1')
'Set-Content -LiteralPath (Join-Path $PSScriptRoot ''loaded-sd.txt'') x; function Invoke-WarnStaleDocs { param($data) New-HookResult }' | Set-Content (Join-Path $stubLib 'guard-stale-docs.ps1')
'Set-Content -LiteralPath (Join-Path $PSScriptRoot ''loaded-ta.txt'') x; function Invoke-WarnTaskAudit { param($data) New-HookResult }' | Set-Content (Join-Path $stubLib 'guard-task-audit.ps1')
$stubMarks = @((Join-Path $stubLib 'loaded-cs.txt'), (Join-Path $stubLib 'loaded-sd.txt'), (Join-Path $stubLib 'loaded-ta.txt'))
$lz = @{ tool_name = 'Bash'; cwd = $stubLib; tool_input = @{ command = 'ls -la' } } | ConvertTo-Json -Compress
$o = $lz | pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $stubLib 'guard-bash.ps1') 2>&1
$r = @{ code = $(if (@($stubMarks | Where-Object { Test-Path -LiteralPath $_ }).Count) { 1 } else { $LASTEXITCODE }); out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 비커밋 명령은 커밋 판정 라이브러리를 dot-source 하지 않는다 (LZ1 — 표식 파일 0개)" -R $r -ExpectExit 0 -ExpectNotContains '로드 실패'
$o = (New-CommitJson $stubLib 'x') | pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $stubLib 'guard-bash.ps1') 2>&1
$r = @{ code = @($stubMarks | Where-Object { Test-Path -LiteralPath $_ }).Count; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 커밋 명령은 커밋 판정 라이브러리 셋을 dot-source 한다 (LZ2 — 표식 파일 3개)" -R $r -ExpectExit 3 -ExpectNotContains '로드 실패'

$thrLib = Join-Path $work 'dispatch-throwlib'; New-Item -ItemType Directory $thrLib -Force | Out-Null
Copy-Item (Join-Path $stubLib '*') $thrLib -Recurse -Force
'function Invoke-WarnCommitSecrets { param($data) throw ''boom-cs'' }' | Set-Content (Join-Path $thrLib 'guard-commit-secrets.ps1')
$o = (New-CommitJson $thrLib 'x') | pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $thrLib 'guard-bash.ps1') 2>&1
$r = @{ code = $LASTEXITCODE; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 검사 함수가 던지면 차단 없이 그 검사 이름과 예외를 경고로 낸다" -R $r -ExpectExit 0 -ExpectContains 'warn-commit-secrets 검사가 예외로 건너뜀: boom-cs'

function Get-CommitLibRedefinitions([string]$Dir) {
    $isFn = { $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }
    $owned = @(foreach ($f in @('guard-bash.ps1', 'git-commit-match.ps1')) {
        [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $Dir $f), [ref]$null, [ref]$null).FindAll($isFn, $true) | ForEach-Object Name
    })
    $dups = @(foreach ($lib in @('guard-commit-secrets.ps1', 'guard-stale-docs.ps1', 'guard-task-audit.ps1', 'comment-lines.ps1', 'timed-git.ps1')) {
        [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $Dir $lib), [ref]$null, [ref]$null).FindAll($isFn, $true) |
            Where-Object { $owned -contains $_.Name } | ForEach-Object { $lib + ':' + $_.Name }
    })
    if ($dups.Count) { return 'dup=' + ($dups -join ',') }
    return 'dup=none'
}
$r = @{ code = 0; out = (Get-CommitLibRedefinitions $scriptsDir) }
Assert-Case -Name "guard-bash: 커밋 시점 라이브러리는 디스패처·커밋 판정 함수를 다시 정의하지 않는다" -R $r -ExpectExit 0 -ExpectContains 'dup=none'
$redefLib = Join-Path $work 'dispatch-redef'; New-Item -ItemType Directory $redefLib -Force | Out-Null
foreach ($f in @('guard-bash.ps1', 'git-commit-match.ps1', 'guard-commit-secrets.ps1', 'guard-stale-docs.ps1', 'comment-lines.ps1', 'timed-git.ps1')) { Copy-Item (Join-Path $scriptsDir $f) $redefLib -Force }
('function New-HookResult { param() }' + [Environment]::NewLine + (Get-Content -LiteralPath (Join-Path $scriptsDir 'guard-task-audit.ps1') -Raw)) | Set-Content (Join-Path $redefLib 'guard-task-audit.ps1')
$r = @{ code = 0; out = (Get-CommitLibRedefinitions $redefLib) }
Assert-Case -Name "guard-bash: 라이브러리가 디스패처 함수를 다시 정의하면 그 이름을 짚는다" -R $r -ExpectExit 0 -ExpectContains 'guard-task-audit.ps1:New-HookResult'

$bsJson = @{ tool_name = 'Bash'; cwd = $work; tool_input = @{ command = "python - <<'PY'`nx = 'C:\\'`nprint(len(x))`nPY" } } | ConvertTo-Json -Compress
$bsOs = $env:OS
try {
    $env:OS = 'Linux'
    $r = Invoke-Hook 'guard-bash.ps1' $bsJson
} finally { $env:OS = $bsOs }
Assert-Case -Name "guard-bash: Windows 가 아니면 역슬래시 축소 검사(차단·경고)를 하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains '역슬래시'

$noMatch = Join-Path $work 'dispatch-nomatch'; New-Item -ItemType Directory $noMatch -Force | Out-Null
Copy-Item (Join-Path $scriptsDir 'guard-bash.ps1') $noMatch -Force
$noMatchExe = Join-Path $noMatch 'guard-bash.ps1'
$o = (New-CommitJson $noMatch 'x') | pwsh -NoProfile -ExecutionPolicy Bypass -File $noMatchExe 2>&1
$r = @{ code = $LASTEXITCODE; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 커밋 판정 정의 부재 시 커밋 명령 차단 (LZ7 — fail-closed)" -R $r -ExpectExit 2 -ExpectContains 'git-commit-match.ps1'
$lz = @{ tool_name = 'Bash'; cwd = $noMatch; tool_input = @{ command = 'ls -la' } } | ConvertTo-Json -Compress
$o = $lz | pwsh -NoProfile -ExecutionPolicy Bypass -File $noMatchExe 2>&1
$r = @{ code = $LASTEXITCODE; out = (($o | Out-String)).Trim() }
Assert-Case -Name "guard-bash: 커밋 판정 정의 부재여도 비커밋 명령은 통과 (LZ8 — 음성 짝)" -R $r -ExpectExit 0
}   # ---- 로드 가드 게이트 끝 (guard-bash) ----

# ---- require-task-checkbox 시나리오 흡수 (v1.225.0 — 그 hook이 guard-bash로 합쳐졌다) ----
# scenarios/guard-bash.ps1 — require-task-checkbox 시나리오 (§8 — 디스패처 동등성 포함) (dot-source 전용, 단독 실행 금지)
# 호출자(run-hook-evals.ps1)의 공용 헬퍼(Assert-Case·Invoke-Hook·New-WriteJson·New-CommitJson)와 공유 변수($work·$iso·$gitOk·$pw·$vdCache)를 그대로 쓴다.
# 파일명은 검증 대상 hook 기준이고, Invoke-Hook에 넘기는 문자열은 scripts/ 아래 hook 파일명이다.
# ==== 아래는 본체에서 원문 그대로 옮긴 구간 (순수 이동 — 재조립 등가 검사의 경계) ====
# =====================================================================
# 8) require-task-checkbox 시나리오 (plan 체크박스 게이트 — git 불요, plan 파일만)
# =====================================================================
# hook은 command 문자열 파싱 + plan 파일 Read만 하므로 git repo가 필요 없다.
# 무상태 음성(비커밋·checkpoint·merge 등)은 hook-cases.json, 여기는 plan 상태 필요분.
if (Test-HookSelected @('guard-bash')) {
function New-BashJson([string]$cmd) {
    return (@{ tool_name = 'Bash'; tool_input = @{ command = $cmd } } | ConvertTo-Json -Compress)
}

if (Test-ScenarioUnit 2) {
$rtcUn = Join-Path $work 'rtc-unchecked'; New-Item -ItemType Directory $rtcUn -Force | Out-Null
"# plan`n- [ ] T3. 검색 기능`n- [x] T1. 완료분" | Set-Content (Join-Path $rtcUn 'plan.md')
$rtcIn = Join-Path $work 'rtc-inprog'; New-Item -ItemType Directory $rtcIn -Force | Out-Null
"# plan`n- [/] T3. 진행 중" | Set-Content (Join-Path $rtcIn 'plan.md')
$rtcOk = Join-Path $work 'rtc-checked'; New-Item -ItemType Directory $rtcOk -Force | Out-Null
"# plan`n- [x] T3. 검색 기능" | Set-Content (Join-Path $rtcOk 'plan.md')
$rtcMulti = Join-Path $work 'rtc-multi/docs/plans'; New-Item -ItemType Directory $rtcMulti -Force | Out-Null
"# 과거 회차 plan`n- [ ] T3. x" | Set-Content (Join-Path $rtcMulti '2026-07-01-a.md')

$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn 'T3: 검색 요약')
Assert-Case -Name "rtc: 미완료 [ ] T3 커밋 차단 (차단 사유 문구 고정)" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcIn 'T3: 검색 요약')
Assert-Case -Name "rtc: 진행중 [/] T3 커밋 차단" -R $r -ExpectExit 2 -ExpectContains 'T3'
$prToday = (Get-Date).ToString('yyyy-MM-dd'); $prYesterday = (Get-Date).AddDays(-1).ToString('yyyy-MM-dd')
function New-PrPlan([string]$Name, [string]$Head) {
    $d = Join-Path $work $Name; New-Item -ItemType Directory $d -Force | Out-Null
    ("# plan`n`n## Goal`n`n" + $Head + "`n`n- [x] **T1-1** a") | Set-Content (Join-Path $d 'plan.md')
    return $d
}
function New-PrCmd([string]$Cwd, [string]$Cmd) { return (@{ tool_name = 'Bash'; cwd = $Cwd; tool_input = @{ command = $Cmd } } | ConvertTo-Json -Compress) }
$prActive = New-PrPlan 'pr-active' "> 승인: $prToday · Y`n> 완료: <implement 가 채움>"
$prDraft = New-PrPlan 'pr-draft' "> 승인: <승인 직후 채움>"
$r = Invoke-Hook 'guard-bash.ps1' (New-PrCmd $prDraft 'git push origin main')
Assert-Case -Name "local-ops: 승인 전 초안 plan 의 git push 도 경고하지 않는다(외부 작업 경고 삭제)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-PrCmd $prDraft 'git tag v9.9.9')
Assert-Case -Name "local-ops: git tag 도 경고하지 않는다(외부 작업 경고 삭제)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-PrCmd $prDraft ("python - <<'EOF'`nprint('git reset --hard HEAD')`nEOF"))
Assert-Case -Name "local-ops: python 표준입력 heredoc 본문의 reset --hard 문자열은 경고 없음" -R $r -ExpectExit 0 -ExpectNotContains 'LOCAL OP'
$r = Invoke-Hook 'guard-bash.ps1' (New-PrCmd $prDraft ("bash <<'EOF'`ngit reset --hard HEAD`nEOF"))
Assert-Case -Name "local-ops: bash heredoc 본문의 reset --hard 는 경고 (음성 짝)" -R $r -ExpectExit 0 -ExpectContains 'LOCAL OP'
$r = Invoke-Hook 'guard-bash.ps1' (New-PrCmd $prActive 'git reset --hard HEAD~1')
Assert-Case -Name "plan-round: 회차 진행 중에도 워킹트리 폐기는 경고한다" -R $r -ExpectExit 0 -ExpectContains 'LOCAL OP'
$prNoLib = Join-Path $work 'pr-nolib'; New-Item -ItemType Directory $prNoLib -Force | Out-Null
Copy-Item (Join-Path $scriptsDir '*') $prNoLib -Recurse -Force -Exclude 'plan-round.ps1'
$r = Invoke-Hook (Join-Path $prNoLib 'guard-bash.ps1') (New-CommitJson $prActive 'x') -Process
Assert-Case -Name "plan-round: 회차 헬퍼(plan-round.ps1)가 없으면 커밋 명령을 막는다" -R $r -ExpectExit 2 -ExpectContains 'plan-round.ps1'
$r = Invoke-Hook (Join-Path $prNoLib 'guard-bash.ps1') (New-PrCmd $prActive 'git status') -Process
Assert-Case -Name "plan-round: 회차 헬퍼가 없어도 커밋이 아닌 명령은 통과한다" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$rtcSub = Join-Path $work 'rtc-sub'; New-Item -ItemType Directory $rtcSub -Force | Out-Null
"# plan`n### T4. 묶음`n- [x] **T4-1** 앞 항목`n- [ ] **T4-2** 뒤 항목`n- [ ] **T4-10** 열째 항목" | Set-Content (Join-Path $rtcSub 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcSub '기능: T4-1 — 앞 항목')
Assert-Case -Name "rtc: 하위 ID 완료 커밋(T4-1 [x])은 형제 T4-2 미완으로 막지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$rtcSubUn = Join-Path $work 'rtc-sub-un'; New-Item -ItemType Directory $rtcSubUn -Force | Out-Null
"# plan`n- [ ] **T4-1** 앞 항목`n- [x] **T4-10** 열째 항목" | Set-Content (Join-Path $rtcSubUn 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcSubUn '기능: T4-1 — 앞 항목')
Assert-Case -Name "rtc: 하위 ID 자신이 미완이면 막는다" -R $r -ExpectExit 2 -ExpectContains 'T4-1'
$rtcSub10 = Join-Path $work 'rtc-sub-10'; New-Item -ItemType Directory $rtcSub10 -Force | Out-Null
"# plan`n- [x] **T4-1** 앞 항목`n- [ ] **T4-10** 열째 항목" | Set-Content (Join-Path $rtcSub10 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcSub10 '기능: T4-1 — 앞 항목')
Assert-Case -Name "rtc: 하위 ID T4-1 검사는 T4-10 미완에 걸리지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcSub '기능: T4 — 묶음')
Assert-Case -Name "rtc: 상위 ID 완료 커밋(T4)은 하위 미완(T4-2)으로 막는다" -R $r -ExpectExit 2 -ExpectContains 'T4-2'
Assert-Case -Name "rtc: 차단 안내는 Edit 로 [x] 뒤 별도 호출 commit 이고 재시작이 필요한 우회 변수를 권하지 않는다" -R $r -ExpectExit 2 -ExpectNotContains 'CLAUDE_HARNESS_QUICK'
$rtcSp = Join-Path $work 'rtc space dir'; New-Item -ItemType Directory $rtcSp -Force | Out-Null
"# plan`n- [ ] T2. 워커 작업" | Set-Content (Join-Path $rtcSp 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $rtcSp; tool_input = @{ command = ('git -C "' + $rtcSp + '" commit -m "기능: T2 — 워커 작업"') } } | ConvertTo-Json -Compress)
Assert-Case -Name "rtc: 공백 경로 -C 커밋도 미완료 T2 차단" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$rtcB = Join-Path $work 'rtc-b-unchecked'; New-Item -ItemType Directory $rtcB -Force | Out-Null
"# plan`n- [ ] T2. 워커 작업" | Set-Content (Join-Path $rtcB 'plan.md')
$rtcBok = Join-Path $work 'rtc-b-checked'; New-Item -ItemType Directory $rtcBok -Force | Out-Null
"# plan`n- [x] T2. 워커 작업" | Set-Content (Join-Path $rtcBok 'plan.md')
$rtcAun = Join-Path $work 'rtc-a-unchecked'; New-Item -ItemType Directory $rtcAun -Force | Out-Null
"# plan`n- [ ] T2. 다른 작업" | Set-Content (Join-Path $rtcAun 'plan.md')
$rtcAnone = Join-Path $work 'rtc-a-noplan'; New-Item -ItemType Directory $rtcAnone -Force | Out-Null
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $rtcAnone; tool_input = @{ command = 'cd ../rtc-b-unchecked && git commit -m "기능: T2 — 워커 작업"' } } | ConvertTo-Json -Compress)
Assert-Case -Name "rtc: 앞선 cd 대상 레포의 미완료 T2 차단" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $rtcAnone; tool_input = @{ command = 'git -C ../rtc-b-unchecked commit -m "기능: T2 — 워커 작업"' } } | ConvertTo-Json -Compress)
Assert-Case -Name "rtc: -C 대상 레포의 미완료 T2 차단" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $rtcAun; tool_input = @{ command = 'git -C ../rtc-b-checked commit -m "기능: T2 — 워커 작업"' } } | ConvertTo-Json -Compress)
Assert-Case -Name "rtc: cwd 가 미완료여도 -C 대상 레포가 완료면 통과" -R $r -ExpectExit 0
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcAun '기능: T2 — 다른 작업')
Assert-Case -Name "rtc: -C 없는 cwd 미완료 T2 차단 유지 (음성 짝)" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$rtcWtRepo = Join-Path $work 'rtc-wt-repo'; New-Item -ItemType Directory (Join-Path $rtcWtRepo '.git') -Force | Out-Null
"# plan`n- [ ] T2. 부모 작업" | Set-Content (Join-Path $rtcWtRepo 'plan.md')
$rtcWt = Join-Path $rtcWtRepo 'wtroot/wt1'; New-Item -ItemType Directory $rtcWt -Force | Out-Null
"gitdir: $rtcWtRepo/.git/worktrees/wt1" | Set-Content (Join-Path $rtcWt '.git')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcWt '기능: T2 — 워커 작업')
Assert-Case -Name "rtc: worktree 커밋은 부모 레포 plan 으로 막지 않는다" -R $r -ExpectExit 0
$rtcWt2 = Join-Path $rtcWtRepo 'wtroot/wt2'; New-Item -ItemType Directory $rtcWt2 -Force | Out-Null
"gitdir: $rtcWtRepo/.git/worktrees/wt2" | Set-Content (Join-Path $rtcWt2 '.git')
"# plan`n- [ ] T2. 워커 작업" | Set-Content (Join-Path $rtcWt2 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcWt2 '기능: T2 — 워커 작업')
Assert-Case -Name "rtc: worktree 자기 plan 미완료는 차단 (음성 짝)" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$rtcSm = Join-Path $rtcWtRepo 'sub'; New-Item -ItemType Directory $rtcSm -Force | Out-Null
'gitdir: ../.git/modules/sub' | Set-Content (Join-Path $rtcSm '.git')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcSm '기능: T2 — 부모 작업')
Assert-Case -Name "rtc: 서브모듈 커밋은 상위 plan 미완료로 차단 유지 (음성 짝)" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcOk 'T3: 검색 요약')
Assert-Case -Name "rtc: 완료 [x] T3 커밋 통과(무출력)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn 'T99: 없는 task')
Assert-Case -Name "rtc: plan에 없는 T번호 통과(fail-open)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson (Join-Path $work 'rtc-multi') 'T3: x')
Assert-Case -Name "rtc: docs/plans 과거 plan만 존재하면 통과(루트 plan.md 없음)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn 'T1: 이미 완료된 task')
Assert-Case -Name "rtc: [x] T1은 통과·[ ] T3 무관(첫 매치만 판정)" -R $r -ExpectExit 0 -ExpectSilent $true
$rtcStar = Join-Path $work 'rtc-star'; New-Item -ItemType Directory $rtcStar -Force | Out-Null
"# plan`n* [ ] T3. 별표 불릿" | Set-Content (Join-Path $rtcStar 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcStar 'T3: 요약')
Assert-Case -Name "rtc: 별표 불릿 * [ ] T3 커밋 차단 (M6)" -R $r -ExpectExit 2 -ExpectContains 'BLOCKED'

# plan 파일이 아예 없는 프로젝트 → 통과 (fail-open. 상위 탐색은 .git/.claude 경계에서 멈춤)
$rtcNo = Join-Path $work 'rtc-noplan'; New-Item -ItemType Directory $rtcNo -Force | Out-Null
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcNo 'T3: 검색 요약')
Assert-Case -Name "rtc: plan 파일 없음 통과(fail-open)" -R $r -ExpectExit 0 -ExpectSilent $true

# ---- [P1T5] 제목이 아닌 본문·괄호의 T<N> 언급은 판정 제외 (제목 첫 줄만) ----
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn '문서: 릴리즈 노트 (T3: 스키마 변경 반영)')
Assert-Case -Name "rtc: 제목이 '문서:'이고 괄호에 T3 언급 → 통과 (P1T5 제목 한정)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn 'T3: 실제 완료 커밋')
Assert-Case -Name "rtc: 제목이 T3:로 시작 → 미완료 차단 유지 (P1T5)" -R $r -ExpectExit 2 -ExpectContains 'BLOCKED'

# ---- [회차 44 T4] 현행 제목 형식 `{유형}: T<N> — …` + 템플릿 볼드 하위 항목 `- [ ] **T3-1**` ----
#   종전 정규식은 구형 `T3:` 제목과 비볼드 체크박스만 받아 현행 회차에서 한 번도 발화하지 않았다(게이트 사문화).
#   양성 2(신형 제목 · heredoc 제목) + 완료 통과 1 + 델타 음성 1(유형 뒤가 T 가 아닌 제목).
$rtcBold = Join-Path $work 'rtc-bold'; New-Item -ItemType Directory $rtcBold -Force | Out-Null
"# plan`n### T3. 검색`n- [ ] **T3-1** 검색 요약`n- [x] **T3-2** 인덱스" | Set-Content (Join-Path $rtcBold 'plan.md')
$rtcBoldOk = Join-Path $work 'rtc-bold-ok'; New-Item -ItemType Directory $rtcBoldOk -Force | Out-Null
"# plan`n### T3. 검색`n- [x] **T3-1** 검색 요약`n- [x] **T3-2** 인덱스" | Set-Content (Join-Path $rtcBoldOk 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcBold '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: 신형 제목 기능: T3 — + 볼드 하위 항목 미완료 → 차단 (회차 44 T4)" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
Assert-Case -Name "rtc: 차단 안내가 중간 커밋 제목에서 T<N> — 를 빼라고 알린다" -R $r -ExpectExit 2 -ExpectContains '(T3 진행)'
$heredocMsg = [string]::Join("`n", @('$(cat <<''EOF''', '기능: T3 — 검색 요약', '', '본문', 'EOF', ')'))
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcBold $heredocMsg)
Assert-Case -Name "rtc: heredoc 제목(-m 뒤 cat heredoc 본문) 도 둘째 줄을 제목으로 읽어 차단 (회차 44 T4)" -R $r -ExpectExit 2 -ExpectContains 'BLOCKED'
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcBoldOk '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: 볼드 하위 항목 전부 [x] → 신형 제목 통과(무출력) (회차 44 T4)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcBold '설정: v1.258.0 — 회차 44: T3 정리')
Assert-Case -Name "rtc: 유형 뒤가 T<N> 이 아닌 제목은 판정 제외 (회차 44 T4 델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true

$rtcBt = '```'
$rtcDash = Join-Path $work 'rtc-dash'; New-Item -ItemType Directory $rtcDash -Force | Out-Null
"# plan`n### T3. 검색`n- [x] **T3-1** 검색 요약`n- [-] **T3-2** 인덱스" | Set-Content (Join-Path $rtcDash 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcDash '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: [-] 하위 항목이 남은 T3 커밋 차단" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$rtcNum = Join-Path $work 'rtc-num'; New-Item -ItemType Directory $rtcNum -Force | Out-Null
"# plan`n### T3. 검색`n1. [x] **T3-1** 검색 요약`n2. [ ] **T3-2** 인덱스" | Set-Content (Join-Path $rtcNum 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcNum '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: 번호 불릿 1. [ ] 하위 항목이 남은 T3 커밋 차단" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$rtcPlus = Join-Path $work 'rtc-plus'; New-Item -ItemType Directory $rtcPlus -Force | Out-Null
"# plan`n### T3. 검색`n+ [ ] T3 검색 요약" | Set-Content (Join-Path $rtcPlus 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcPlus '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: + 불릿 미완 T3 커밋 차단" -R $r -ExpectExit 2 -ExpectContains '완료 커밋인데 plan의 T'
$rtcNumOk = Join-Path $work 'rtc-num-ok'; New-Item -ItemType Directory $rtcNumOk -Force | Out-Null
"# plan`n### T3. 검색`n1. [x] T3 검색 요약`n2. T3 메모 — 체크박스 없는 번호 줄" | Set-Content (Join-Path $rtcNumOk 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcNumOk '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: 번호 불릿 [x] 와 체크박스 없는 번호 줄뿐인 T3 커밋 통과(무출력) (델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
$rtcFence = Join-Path $work 'rtc-fence'; New-Item -ItemType Directory $rtcFence -Force | Out-Null
"# plan`n### T3. 검색`n- [x] **T3-1** 검색 요약`n$($rtcBt)markdown`n- [ ] **T3-9** 서식 예시`n$rtcBt" | Set-Content (Join-Path $rtcFence 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcFence '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: 펜스 안 예시만 미완인 T3 커밋 통과(무출력)" -R $r -ExpectExit 0 -ExpectSilent $true
$rtcUpper = Join-Path $work 'rtc-upper'; New-Item -ItemType Directory $rtcUpper -Force | Out-Null
"# plan`n### T3. 검색`n- [X] **T3-1** 검색 요약`n- [X] **T3-2** 인덱스" | Set-Content (Join-Path $rtcUpper 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUpper '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: [X] 뿐인 T3 커밋 통과(무출력) (델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
$rtcUnneeded = Join-Path $work 'rtc-unneeded'; New-Item -ItemType Directory $rtcUnneeded -Force | Out-Null
"# plan`n### T3. 검색`n- [x] (불요 — 이미 있음) **T3-1** 검색 요약" | Set-Content (Join-Path $rtcUnneeded 'plan.md')
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUnneeded '기능: T3 — 검색 요약')
Assert-Case -Name "rtc: [x] (불요 뿐인 T3 커밋 통과(무출력) (델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true

$rfJ = { param($cwd, $cmd, $tool = 'Bash') (@{ tool_name = $tool; cwd = $cwd; tool_input = @{ command = $cmd } } | ConvertTo-Json -Compress) }
$rfUn = Join-Path $work 'rf-unchecked'; New-Item -ItemType Directory $rfUn -Force | Out-Null
"# plan`n- [ ] T3. 검색 기능" | Set-Content (Join-Path $rfUn 'plan.md')
"T3: 검색 요약`n`n본문" | Set-Content (Join-Path $rfUn 'msg.txt')
"정리: 문서`n`nT3: 본문에만" | Set-Content (Join-Path $rfUn 'msg2.txt')
$rfOk = Join-Path $work 'rf-checked'; New-Item -ItemType Directory $rfOk -Force | Out-Null
"# plan`n- [x] T3. 검색 기능" | Set-Content (Join-Path $rfOk 'plan.md')
"T3: 검색 요약" | Set-Content (Join-Path $rfOk 'msg.txt')
$rfNoPlan = Join-Path $work 'rf-noplan'; New-Item -ItemType Directory $rfNoPlan -Force | Out-Null
$rfTmpName = 'karina-rf-msg-' + [guid]::NewGuid().ToString('N') + '.txt'
"T3: 검색 요약" | Set-Content (Join-Path $env:TEMP $rfTmpName)
$rfBlock = '완료 커밋인데 plan의 T'
$rfWarn = '제목을 읽지 못해'

$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'git commit -F msg.txt')
Assert-Case -Name "rf: -F 파일 첫 줄 T3 + 미완료 → 차단 (RF1)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "git commit -F - <<'MSG'`nT3: 검색 요약`n`n본문`nMSG")
Assert-Case -Name "rf: -F - heredoc 본문 첫 줄 T3 + 미완료 → 차단 (RF2)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "@'`nT3: 검색 요약`n본문`n'@ | git commit -F -" 'PowerShell')
Assert-Case -Name "rf: PowerShell here-string | -F - 첫 줄 T3 + 미완료 → 차단 (RF3)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "git commit -m '기능: T3 — 검색 요약`n`n본문'" 'PowerShell')
Assert-Case -Name "rf: PowerShell 여러 줄 작은따옴표 -m 첫 줄 T3 + 미완료 → 차단 (RF4 무회귀)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "git commit -m @'`nT3: 검색 요약`n본문`n'@" 'PowerShell')
Assert-Case -Name "rf: PowerShell -m @' here-string 다음 줄 T3 + 미완료 → 차단 (RF5)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfOk 'git commit -F msg.txt')
Assert-Case -Name "rf: -F 파일 T3 + 완료 [x] → 통과(무출력) (RF6)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "git commit -F - <<'MSG'`n정리: 문서`nT3: 둘째 줄`nMSG")
Assert-Case -Name "rf: -F - 본문 첫 줄이 T 아님(둘째 줄 T3) → 통과(무출력) (RF7 델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'git commit -F msg2.txt')
Assert-Case -Name "rf: -F 파일 첫 줄이 T 아님 → 통과(무출력) (RF8 델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'git commit -m $msg')
Assert-Case -Name "rf: 변수 -m + plan 있음 → 경고·통과 (RF9)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'git commit -F missing.txt')
Assert-Case -Name "rf: 없는 -F 파일 + plan 있음 → 경고·통과 (RF10)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('git commit -F /tmp/' + $rfTmpName))
Assert-Case -Name "rf: -F /tmp/… 를 TEMP 로 변환해 첫 줄 T3 + 미완료 → 차단 (RF11)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "git commit -F - <<'MSG'`nT3: 검색 요약`n`n변수 -m 이면 경고`nMSG")
Assert-Case -Name "rf: -F - 본문 속 ' -m ' 을 -m 으로 오인하지 않는다 → 차단 (RF12)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'grep -F x msg.txt; git commit -a')
Assert-Case -Name "rf: 다른 명령의 -F 는 커밋 파일이 아니다 → 통과(무출력) (RF13 델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
$rfUnFwd = $rfUn -replace '\\', '/'
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('S="' + $rfUnFwd + '"; git add a && git commit -q -F "$S/msg.txt"'))
Assert-Case -Name "rf: 같은 명령의 S=`"…`" 대입으로 -F `"`$S/msg.txt`" 를 펼쳐 첫 줄 T3 + 미완료 → 차단 (RF18)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ("M='msg.txt'; git commit -F " + '"${M}"'))
Assert-Case -Name "rf: `${M} 꼴과 작은따옴표 대입도 펼친다 → 차단 (RF19)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ("cat > fresh-msg.txt <<'X'`nT3: 검색 요약`nX`ngit commit -F fresh-msg.txt"))
Assert-Case -Name "rf: 같은 명령의 cat > 파일 heredoc 본문을 -F 메시지로 받는다(파일 미존재) → 차단 (RF20)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'git commit -F "$UNSET_DIR/msg.txt"')
Assert-Case -Name "rf: 대입 없는 변수 -F 경로는 기존대로 경고·통과 (RF21)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('git commit -F "$TEMP/' + $rfTmpName + '"'))
Assert-Case -Name "rf: -F `"`$TEMP/…`" 를 환경변수로 펼쳐 첫 줄 T3 + 미완료 → 차단 (RF22)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('S="$TEMP"; git commit -F "$S/' + $rfTmpName + '"'))
Assert-Case -Name "rf: 값에 `$TEMP 를 품은 대입 S=`"`$TEMP`" 도 펼친다 → 차단 (RF23)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('git commit -F "${TMP}/' + $rfTmpName + '"'))
Assert-Case -Name "rf: `${TMP} 꼴 환경변수도 펼친다 → 차단 (RF24)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$rfHomeSaved = $env:HOME
$env:HOME = $EvalIso
"T3: 검색 요약" | Set-Content (Join-Path $EvalIso 'rf-home-msg.txt')
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'git commit -F ~/rf-home-msg.txt')
$env:HOME = $rfHomeSaved
Assert-Case -Name "rf: -F ~/… 를 HOME 으로 펼친다 → 차단 (RF25)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'git commit -F "$PATH/msg.txt"')
Assert-Case -Name "rf: 목록 밖 환경변수(`$PATH)는 펼치지 않고 기존대로 경고·통과 (RF26)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
$env:KARINA_RF_OUTSIDE = $env:TEMP
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('git commit -F "$KARINA_RF_OUTSIDE/' + $rfTmpName + '"'))
Assert-Case -Name "rf: 값이 임시 폴더인 목록 밖 환경변수도 펼치지 않는다 → 경고·통과 (RF29)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
Remove-Item Env:KARINA_RF_OUTSIDE
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfOk ('git commit -F "$TEMP/' + $rfTmpName + '"'))
Assert-Case -Name "rf: -F `"`$TEMP/…`" 첫 줄 T3 + 완료 [x] → 통과(무출력) (RF27 델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
$rfTmpPlain = 'karina-rf-plain-' + [guid]::NewGuid().ToString('N') + '.txt'
"정리: 문서" | Set-Content (Join-Path $env:TEMP $rfTmpPlain)
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('git commit -F "$TEMP/' + $rfTmpPlain + '"'))
Assert-Case -Name "rf: -F `"`$TEMP/…`" 첫 줄이 T 아님 → 통과(무출력) (RF28 델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
Remove-Item -LiteralPath (Join-Path $env:TEMP $rfTmpPlain) -ErrorAction SilentlyContinue
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('S=x; false && S="$TEMP"; git commit -F "$S/' + $rfTmpName + '"'))
Assert-Case -Name "rf: 실행되지 않을 수 있는 대입이 가리킨 -F 파일은 읽지 않는다 → 경고·통과 (RF30)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('cd "' + $rfUnFwd + '" && S=' + $rfUnFwd + " && cat > `$S/rf31.txt <<'MSG'`nT3: 검색 요약`nMSG`ngit commit -F `$S/rf31.txt"))
Assert-Case -Name "rf: && 뒤 대입 변수의 cat > heredoc 본문을 같은 원문 -F 메시지로 받는다 → 차단 (RF31)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('git add a && S=' + $rfUnFwd + "; cat > `"`$S/rf32.txt`" <<'MSG'`nT3: 검색 요약`nMSG`ngit commit -F `"`$S/rf32.txt`""))
Assert-Case -Name "rf: 따옴표 감싼 같은 원문 경로도 heredoc 본문으로 받는다 → 차단 (RF32)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('cd "' + $rfUnFwd + '" && S=' + $rfUnFwd + " && cat > `$S/rf33.txt <<'MSG'`n정리: 문서`nMSG`ngit commit -F `$S/rf33.txt"))
Assert-Case -Name "rf: 같은 원문 heredoc 첫 줄이 T 아님 → 통과(무출력) (RF33 델타 음성)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn ('cd x && S=' + $rfUnFwd + " && cat > `$S/rf34.txt <<'MSG'`nT3: 검색 요약`nMSG`nS=/nonexistent-rf34; git commit -F `$S/rf34.txt"))
Assert-Case -Name "rf: heredoc 과 commit 사이에 경로 변수를 다시 대입하면 원문 대조를 쓰지 않는다 → 경고·통과 (RF34 델타 음성)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn 'printf x | git commit -F -')
Assert-Case -Name "rf: -F - 인데 같은 명령에 본문 없음 + plan 있음 → 경고·통과 (RF14)" -R $r -ExpectExit 0 -ExpectContains $rfWarn
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfNoPlan 'git commit -m $msg')
Assert-Case -Name "rf: 변수 -m + plan 없음 → 통과(무출력) (RF15)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "git commit -m '`$5 수정'")
Assert-Case -Name "rf: 작은따옴표 리터럴 '`$5…' 는 변수가 아니다 → 통과(무출력) (RF16)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (& $rfJ $rfUn "@'`nT3: 검색 요약`n`n변수 -m 이면 경고`n'@ | git commit -F -" 'PowerShell')
Assert-Case -Name "rf: here-string 본문 속 ' -m ' 을 -m 으로 오인하지 않는다 → 차단 (RF17)" -R $r -ExpectExit 2 -ExpectContains $rfBlock
Remove-Item -LiteralPath (Join-Path $env:TEMP $rfTmpName) -ErrorAction SilentlyContinue

# QUICK 우회 — 별도 stderr 안내 출력이 있는 독립 분기 (silent 아님, exit 0)
$env:CLAUDE_HARNESS_QUICK = '1'
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn 'T3: 검색 요약')
Assert-Case -Name "rtc: QUICK=1 우회 (비차단 + 안내)" -R $r -ExpectExit 0 -ExpectContains 'QUICK'
$env:CLAUDE_HARNESS_QUICK = $null

# ---- [v1.99.0 T6] rtc 스테이트풀 케이스 디스패처 동등성 (plan cwd 필요분) ----
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn 'T3: 검색 요약')
Assert-Case -Name "dispatch=rtc: 미완료 [ ] T3 커밋 차단" -R $r -ExpectExit 2 -ExpectContains 'BLOCKED'
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcOk 'T3: 검색 요약')
Assert-Case -Name "dispatch=rtc: 완료 [x] T3 커밋 통과(무출력)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-CommitJson $rtcUn '문서: 릴리즈 노트 (T3: 반영)')
Assert-Case -Name "dispatch=rtc: 제목 아닌 T3 언급 통과 (제목 한정)" -R $r -ExpectExit 0 -ExpectSilent $true
}

if (Test-ScenarioUnit 3) {

$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'PY'`np='plan.md'`ns=open(p).read()`nopen(p,'w').write(s)`nPY")
Assert-Case -Name "bpw: python open(p,'w') 로 plan.md 쓰기 차단 (BPW1)" -R $r -ExpectExit 2 -ExpectContains 'plan.md 를 스크립트로 쓰려 합니다'

# BPW2 (델타 음성 — 읽기): 조회는 막지 않는다. 막으면 실측·조사 자체가 불가능해진다.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "grep -n 'Deferred' plan.md")
Assert-Case -Name "bpw: plan.md 읽기는 통과 (BPW2)" -R $r -ExpectExit 0 -ExpectSilent $true

# BPW3 (델타 음성 — 읽어서 다른 파일로): 리다이렉션 **대상**이 plan.md 가 아니다.
#   이 케이스가 없으면 「명령에 plan.md 와 `>` 가 있으면 막는다」로 구현해도 전건 green 이다.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'head -12 plan.md > /tmp/plan_head.txt')
Assert-Case -Name "bpw: plan.md 를 읽어 다른 파일로 내보내는 형태는 통과 (BPW3)" -R $r -ExpectExit 0 -ExpectSilent $true

# BPW4 (델타 음성 — 다른 파일 쓰기): plan.md 를 언급조차 하지 않는 스크립트 쓰기.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'PY'`nopen('notes.md','w').write('x')`nPY")
Assert-Case -Name "bpw: 다른 파일을 쓰는 인라인 스크립트는 통과 (BPW4)" -R $r -ExpectExit 0 -ExpectSilent $true

# BPW5 (델타 음성 — 대상은 다른 파일인데 명령 텍스트에 plan.md 가 있다): 계획 리뷰 BLOCKER 를 고정한다.
#   sed -i 의 대상은 **마지막 위치 인자**이고 패턴 문자열 안의 plan.md 는 대상이 아니다.
#   초안 설계(「언급 ∧ 쓰기 신호」)면 회차 51 자신의 T4-1 이 이 형태라 스스로 차단됐다.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i '/plan.md 를 스크립트로 후편집/d' docs/plans/deferred.md")
Assert-Case -Name "bpw: sed -i 패턴 안의 plan.md 는 대상이 아니다 (BPW5)" -R $r -ExpectExit 0 -ExpectSilent $true

# BPW6 (델타 음성 — 쓰기 동사를 본문에 담은 조회): 완료 리뷰 BLOCKER 를 고정한다.
#   쓰기 동사를 세그먼트 어디서나 찾으면 이 조회가 막힌다. 하필 이 회차의 plan.md·rationale 이
#   그 단어들을 담고 있어, 다음 세션이 자기 plan 을 grep 하는 순간 차단됐다(실측 5형태).
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "grep -n 'Copy-Item' plan.md")
Assert-Case -Name "bpw: 쓰기 동사를 본문에 담은 plan.md 조회는 통과 (BPW6)" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "grep -n Set-Content plan.md")
Assert-Case -Name "bpw: 쓰기 cmdlet 이름을 찾는 조회도 통과 (BPW6b)" -R $r -ExpectExit 0 -ExpectSilent $true

# BPW7~9 (양성 — 나머지 신호): 신호마다 양성이 없으면 그 분기를 지워도 전건 green 이다
#   (완료 리뷰 MAJOR — 7신호 중 6개가 음성으로만 등장했다).
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "echo x > plan.md")
Assert-Case -Name "bpw: 리다이렉션 대상이 plan.md 면 차단 (BPW7)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i 's/a/b/' plan.md")
Assert-Case -Name "bpw: sed -i 의 대상이 plan.md 면 차단 (BPW8)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
# ⚠ named parameter 형이 PowerShell 표준이다 — 위치 인자만 막으면 실사용 형태가 샌다.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "Set-Content -Path plan.md -Value 'x'")
Assert-Case -Name "bpw: Set-Content -Path plan.md 차단 (BPW9)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python -c ""p='plan.md'; open(p,'w').write('x')""")
Assert-Case -Name "bpw: 한 줄 -c 형태의 변수 대입도 역참조 (BPW10)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo x > ../plan.md')
Assert-Case -Name "bpw: 상위 경로 plan.md 리다이렉션 차단 (BPW11 미탐 보완)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i 's/a/b/' /d/repo/plan.md")
Assert-Case -Name "bpw: 절대 경로 plan.md 의 sed -i 차단 (BPW12 미탐 보완)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "Set-Content -Path 'C:\r\plan.md' -Value x")
Assert-Case -Name "bpw: 백슬래시 경로 plan.md 의 Set-Content 차단 (BPW13 미탐 보완)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

$tpMark = '스크립트로 쓰려 합니다'
$tpRoot = Join-Path $work 'tracked plan'
New-Item -ItemType Directory $tpRoot -Force | Out-Null
$tpOn = Join-Path $tpRoot 'on repo'; $tpOff = Join-Path $tpRoot 'off'; $tpAdded = Join-Path $tpRoot 'added'
foreach ($d in $tpOn, $tpOff, $tpAdded) {
    New-Item -ItemType Directory $d -Force | Out-Null
    git -C $d init -q 2>&1 | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $d 'plan.md'), "- [ ] T1 a`n")
}
git -C $tpOn add plan.md 2>&1 | Out-Null
git -C $tpOn -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m init 2>&1 | Out-Null
git -C $tpAdded add plan.md 2>&1 | Out-Null
$tpOnFwd = $tpOn -replace '\\', '/'
$tpOnMsys = $tpOnFwd -replace '^([A-Za-z]):', '/$1'
$tpSed = "sed -i 's/^- \[ \]/- [\/]/' plan.md"
function Invoke-TpCase([string]$Command, [string]$Cwd, [string]$Tool = 'Bash') {
    $o = @{ tool_name = $Tool; tool_input = @{ command = $Command } }
    if ($Cwd) { $o.cwd = $Cwd }
    return Invoke-Hook 'guard-bash.ps1' ($o | ConvertTo-Json -Compress)
}
$tpPass = @(
    @{ Name = '추적되는 plan.md 의 상대 경로 sed -i'; Cmd = $tpSed; Cwd = $tpOn },
    @{ Name = '-E 와 뒤에 붙은 조회'; Cmd = "sed -i -E 's/a/b/' ./plan.md 2>/dev/null; grep -n T1 plan.md | head -3"; Cwd = $tpOn },
    @{ Name = '맨 앞 cd 로 간 따옴표 공백 경로'; Cmd = "cd `"$tpOnFwd`"; $tpSed"; Cwd = $tpOff },
    @{ Name = '맨 앞 cd 의 /d/ 꼴 경로'; Cmd = "cd '$tpOnMsys' && $tpSed"; Cwd = $tpOff }
)
$tpTmpSaved = @{ TMP = $env:TMP; TEMP = $env:TEMP; TMPDIR = $env:TMPDIR }
$tpTmp = Join-Path $tpRoot 'tmp'; New-Item -ItemType Directory $tpTmp -Force | Out-Null
$tpTmpBad = Join-Path $tpRoot 'tmp-bad'; New-Item -ItemType Directory $tpTmpBad -Force | Out-Null
[System.IO.File]::WriteAllText((Join-Path $tpTmpBad 'karina-plugin'), 'x')
try {
    $env:TMP = $tpTmp; $env:TEMP = $tpTmp; $env:TMPDIR = $tpTmp
    foreach ($c in $tpPass) {
        $r = Invoke-TpCase $c.Cmd $c.Cwd
        Assert-Case -Name "plan-sed: $($c.Name) 은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
    }
    $tpCopies = @(Get-ChildItem -Path (Join-Path $tpTmp 'karina-plugin/scratch') -Filter 'plan-before-sed-*.md' -ErrorAction SilentlyContinue)
    $tpBody = (@($tpCopies | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) } | Select-Object -Unique) -join '|')
    Assert-Case -Name 'plan-sed: 통과할 때마다 고치기 전 내용의 사본을 남긴다' -R @{ code = [int]($tpBody -cne "- [ ] T1 a`n"); out = "copies=$($tpCopies.Count)" } -ExpectExit 0 -ExpectContains "copies=$($tpPass.Count)"
    $env:TMP = $tpTmpBad; $env:TEMP = $tpTmpBad; $env:TMPDIR = $tpTmpBad
    $r = Invoke-TpCase $tpSed $tpOn
    Assert-Case -Name 'plan-sed: 사본을 남기지 못하면 차단' -R $r -ExpectExit 2 -ExpectContains $tpMark
} finally { foreach ($k in $tpTmpSaved.Keys) { [Environment]::SetEnvironmentVariable($k, $tpTmpSaved[$k]) } }
$tpPath = $env:PATH
try {
    $env:PATH = ''
    $r = Invoke-TpCase $tpSed $tpOn
} finally { $env:PATH = $tpPath }
Assert-Case -Name 'plan-sed: git 을 실행하지 못하면 차단' -R $r -ExpectExit 2 -ExpectContains $tpMark
$tpDeny = @(
    @{ Name = '추적되지 않는 plan.md'; Cmd = $tpSed; Cwd = $tpOff },
    @{ Name = 'git add 만 하고 커밋하지 않은 plan.md'; Cmd = $tpSed; Cwd = $tpAdded },
    @{ Name = 'cwd 없는 입력'; Cmd = $tpSed; Cwd = '' },
    @{ Name = '파일 인자가 둘인 sed'; Cmd = "sed -i 's/a/b/' ../off/plan.md plan.md"; Cwd = $tpOn },
    @{ Name = 'cd 를 & 로 뒤로 보낸 꼴'; Cmd = "cd `"$tpOnFwd`" & $tpSed"; Cwd = $tpOff },
    @{ Name = 'cd 를 파이프로 이은 꼴'; Cmd = "cd `"$tpOnFwd`" | $tpSed"; Cwd = $tpOff },
    @{ Name = 'cd 가 || 로 이어진 꼴'; Cmd = "cd `"$tpOnFwd`" || $tpSed"; Cwd = $tpOff },
    @{ Name = 'cd 가 둘인 꼴'; Cmd = "cd `"$tpOnFwd`"; cd ../off; $tpSed"; Cwd = $tpOn },
    @{ Name = 'cd 뒤 줄바꿈으로 경로를 떼어 놓은 꼴'; Cmd = "cd`n`"$tpOnFwd`"; $tpSed"; Cwd = $tpOff },
    @{ Name = '앞에 pushd 가 온 꼴'; Cmd = "pushd ../off; $tpSed"; Cwd = $tpOn },
    @{ Name = '앞에 eval 이 온 꼴'; Cmd = "eval 'cd ../off'; $tpSed"; Cwd = $tpOn },
    @{ Name = '앞에 source 가 온 꼴'; Cmd = "source go.sh; $tpSed"; Cwd = $tpOn },
    @{ Name = '서브셸 안의 cd 뒤 sed'; Cmd = "(cd ../off; $tpSed)"; Cwd = $tpOn },
    @{ Name = '없는 폴더로 cd'; Cmd = "cd `"$tpOnFwd/none`"; $tpSed"; Cwd = $tpOff },
    @{ Name = '따옴표 없는 공백 경로로 cd'; Cmd = "cd $tpOnFwd; $tpSed"; Cwd = $tpOff },
    @{ Name = '따옴표 없는 중괄호 경로로 cd'; Cmd = "cd D:/{a,b}; $tpSed"; Cwd = $tpOff },
    @{ Name = '따옴표 없는 글롭 경로로 cd'; Cmd = "cd D:/a*; $tpSed"; Cwd = $tpOff },
    @{ Name = '끝에 공백이 붙은 경로로 cd'; Cmd = "cd `"$tpOnFwd `"; $tpSed"; Cwd = $tpOff },
    @{ Name = '끝에 점이 붙은 경로로 cd'; Cmd = "cd `"$tpOnFwd.`"; $tpSed"; Cwd = $tpOff },
    @{ Name = '드라이브 루트 위로 올라가는 경로로 cd'; Cmd = "cd `"$($tpOnFwd -replace '^([A-Za-z]:)', '$1/..')`"; $tpSed"; Cwd = $tpOff },
    @{ Name = '/tmp 로 cd'; Cmd = "cd /tmp/x; $tpSed"; Cwd = $tpOn },
    @{ Name = '식의 w 로 다른 plan.md 를 쓰는 sed'; Cmd = "sed -i 's/a/b/w ../off/plan.md' plan.md"; Cwd = $tpOn },
    @{ Name = '큰따옴표 식의 명령 치환'; Cmd = "sed -i `"s/a/`$(date)/`" plan.md"; Cwd = $tpOn },
    @{ Name = '변수로 넘긴 대상'; Cmd = "P='plan.md'; sed -i 's/a/b/' `$P"; Cwd = $tpOn },
    @{ Name = '상위 경로 대상'; Cmd = "sed -i 's/a/b/' ../off/plan.md"; Cwd = $tpOn },
    @{ Name = 'heredoc 이 함께 든 명령'; Cmd = "$tpSed; bash <<'E'`necho x`nE"; Cwd = $tpOn },
    @{ Name = '뒤에서 다시 쓰는 sed 둘'; Cmd = "$tpSed; cd ../off; $tpSed"; Cwd = $tpOn },
    @{ Name = '뒤에 리다이렉트 쓰기가 붙은 꼴'; Cmd = "$tpSed; echo x > plan.md"; Cwd = $tpOn },
    @{ Name = '추적 레포의 python 쓰기'; Cmd = "python -c `"open('plan.md','w').write('x')`""; Cwd = $tpOn },
    @{ Name = '추적 레포의 리다이렉트 쓰기'; Cmd = 'echo x > plan.md'; Cwd = $tpOn }
)
foreach ($c in $tpDeny) {
    $r = Invoke-TpCase $c.Cmd $c.Cwd
    Assert-Case -Name "plan-sed: $($c.Name) 은 차단" -R $r -ExpectExit 2 -ExpectContains $tpMark
}
$r = Invoke-TpCase $tpSed $tpOn 'PowerShell'
Assert-Case -Name 'plan-sed: PowerShell 도구는 차단' -R $r -ExpectExit 2 -ExpectContains $tpMark
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo x > "D:\Personal Project\r\plan.md"')
Assert-Case -Name "bpw: 따옴표로 감싼 공백 경로 plan.md 리다이렉션 차단 (BPW14 미탐 보완)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'python -c "from pathlib import Path; Path(''plan.md'').write_text(''x'')"')
Assert-Case -Name "bpw: pathlib write_text 로 plan.md 쓰기 차단 (BPW15 미탐 보완)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'python -c "import pathlib; pathlib.Path(''../plan.md'').open(''w'').write(''x'')"')
Assert-Case -Name "bpw: pathlib open(w) 로 상위 경로 plan.md 쓰기 차단 (BPW16 미탐 보완)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'cat ../plan.md')
Assert-Case -Name "bpw: 상위 경로 plan.md 조회는 통과 (BPW17 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo x > myplan.md')
Assert-Case -Name "bpw: plan.md 로 끝나는 다른 이름 myplan.md 쓰기는 통과 (BPW18 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'cp plan.md plan.md.bak')
Assert-Case -Name "bpw: plan.md 를 plan.md.bak 으로 복사하는 것은 통과 (BPW19 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'python -c "from pathlib import Path; print(Path(''plan.md'').read_text())"')
Assert-Case -Name "bpw: pathlib read_text 조회는 통과 (BPW20 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'python -c "from pathlib import Path; Path(''plan.md'').open().read()"')
Assert-Case -Name "bpw: 모드 없는 pathlib open 조회는 통과 (BPW21 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'python -c "from pathlib import Path; Path(''notes.md'').write_text(''x'')"')
Assert-Case -Name "bpw: pathlib 로 다른 파일 쓰기는 통과 (BPW22 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo x > "D:\Personal Project\r\notes.md"')
Assert-Case -Name "bpw: 따옴표 공백 경로의 다른 파일 리다이렉션은 통과 (BPW23 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'

# ST1 (양성 — ②의 본체): 회차 51 이 실측한 유일한 MISS 형태.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'sed -i "s|a|b|" plan.md')
Assert-Case -Name "split: 따옴표 안의 | 가 든 sed -i 도 plan.md 쓰기로 차단 (ST1)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

# ST2 (경고 축 — warn-global-find): 따옴표 안의 `;` 가 분할을 깨면 뒤 세그먼트의 find 를 놓친다.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo "a;b" && find / -name x')
Assert-Case -Name "split: 따옴표 안 ; 뒤의 루트 전역 탐색을 여전히 잡는다 (ST2)" -R $r -ExpectExit 0 -ExpectContains '[GLOBAL FIND WARNING]'

# ST3 (경고 축 — warn-dangerous-assignment): 대입값 자체가 따옴표 안 구분자를 담은 형태.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo "x|y"; X=/; rm -rf $X')
Assert-Case -Name "split: 따옴표 안 | 가 있어도 위험 대입 경고가 산다 (ST3)" -R $r -ExpectExit 0 -ExpectContains '[DANGEROUS ASSIGNMENT WARNING]'

$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo "a|b" && git reset --hard HEAD')
Assert-Case -Name "split: 따옴표 안 | 뒤의 git reset --hard 를 여전히 잡는다 (ST4)" -R $r -ExpectExit 0 -ExpectContains '[LOCAL OP WARNING]'

# ST5 (도구별 이스케이프): PowerShell 도구에서 `\` 는 리터럴이라 `"C:\"` 가 닫힌 문자열이고
#   뒤의 `;` 가 구분자로 선다. bash 규칙으로 읽으면 인용이 열린 채 남아 분리가 안 된다(회차 44).
$psJson = (@{ tool_name = 'PowerShell'; tool_input = @{ command = 'echo "C:\"; X=/; Remove-Item -Recurse -Force $X' } } | ConvertTo-Json -Compress)
$r = Invoke-Hook 'guard-bash.ps1' $psJson
Assert-Case -Name 'split: PowerShell 도구의 "C:\" 뒤 세그먼트를 잃지 않는다 (ST5)' -R $r -ExpectExit 0 -ExpectContains '[DANGEROUS ASSIGNMENT WARNING]'

$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'git commit -m "will git reset --hard later"')
Assert-Case -Name "split: 커밋 메시지 안의 git reset --hard 는 경고하지 않는다 (ST6)" -R $r -ExpectExit 0 -ExpectSilent $true

# ST7~9 (③ 양성 — 신호 3종): cp/mv · Copy-Item 계열 · [System.IO.File]::WriteAll* 는
#   착수 시점에 양성이 하나도 없어 **그 분기를 지워도 전건 green** 이었다.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'cp notes.md plan.md')
Assert-Case -Name "bpw: cp 의 마지막 인자가 plan.md 면 차단 (ST7)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'Copy-Item notes.md plan.md')
Assert-Case -Name "bpw: Copy-Item 의 대상이 plan.md 면 차단 (ST8)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "pwsh -c ""[System.IO.File]::WriteAllText('plan.md','x')""")
Assert-Case -Name "bpw: [System.IO.File]::WriteAllText 의 첫 인자가 plan.md 면 차단 (ST9)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

$pyDir = Join-Path $work 'py-newcode'; New-Item -ItemType Directory $pyDir -Force | Out-Null
"from pathlib import Path`np = Path('src/view.rs')`np.write_text(p.read_text() + '''`n/// 새 설명`nfn added() {}`n''')`n" | Set-Content -LiteralPath (Join-Path $pyDir 'gen.py') -Encoding utf8
"from pathlib import Path`np = Path('src/view.rs')`np.write_text(p.read_text().replace('old_name', 'new_name'))`n" | Set-Content -LiteralPath (Join-Path $pyDir 'ren.py') -Encoding utf8
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $pyDir; tool_input = @{ command = 'python -I gen.py' } } | ConvertTo-Json -Compress)
Assert-Case -Name "python 새 주석: Write 로 만든 .py 를 python 으로 돌려 새 /// 를 쓰면 차단 (PN-file)" -R $r -ExpectExit 2 -ExpectContains 'python 스크립트로 소스 파일에 새 주석을 씁니다'
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'PowerShell'; cwd = $work; tool_input = @{ command = "python `"$(Join-Path $pyDir 'gen.py')`"" } } | ConvertTo-Json -Compress)
Assert-Case -Name "python 새 주석: PowerShell 도구의 python <파일.py> 도 같은 판정 (PN-ps)" -R $r -ExpectExit 2 -ExpectContains 'python 스크립트로 소스 파일에 새 주석을 씁니다'
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $pyDir; tool_input = @{ command = 'python ren.py' } } | ConvertTo-Json -Compress)
Assert-Case -Name "python 새 주석 (음성): .py 파일의 한 줄 치환은 통과 (PN-file-neg)" -R $r -ExpectExit 0 -ExpectNotContains 'python 스크립트로 소스 파일에 새 주석을 씁니다'

$pyRepo = Join-Path $work 'py-tracked'; New-Item -ItemType Directory $pyRepo -Force | Out-Null
git -C $pyRepo init -q 2>&1 | Out-Null
Copy-Item (Join-Path $pyDir 'gen.py') (Join-Path $pyRepo 'gen.py') -Force
git -C $pyRepo add gen.py 2>&1 | Out-Null
git -C $pyRepo -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m init 2>&1 | Out-Null
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $pyRepo; tool_input = @{ command = 'python gen.py' } } | ConvertTo-Json -Compress)
Assert-Case -Name "python 새 주석 (음성): 커밋돼 바뀌지 않은 .py 실행은 통과 (PN-tracked 오탐 수정)" -R $r -ExpectExit 0 -ExpectNotContains 'python 스크립트로 소스 파일에 새 주석을 씁니다'
Copy-Item (Join-Path $pyDir 'gen.py') (Join-Path $pyRepo 'new.py') -Force
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $pyRepo; tool_input = @{ command = 'python new.py' } } | ConvertTo-Json -Compress)
Assert-Case -Name "python 새 주석: 레포 안 미추적 .py 실행은 차단 유지 (PN-untracked)" -R $r -ExpectExit 2 -ExpectContains 'python 스크립트로 소스 파일에 새 주석을 씁니다'
Add-Content -LiteralPath (Join-Path $pyRepo 'gen.py') -Value 'x = 1' -Encoding utf8
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $pyRepo; tool_input = @{ command = 'python gen.py' } } | ConvertTo-Json -Compress)
Assert-Case -Name "python 새 주석 (음성): 커밋 뒤 코드 문자열 없이 수정한 .py 실행은 통과 — HEAD 에 있던 문자열은 판정하지 않는다 (PN-modified 오탐 수정)" -R $r -ExpectExit 0 -ExpectNotContains 'python 스크립트로 소스 파일에 새 주석을 씁니다'
Add-Content -LiteralPath (Join-Path $pyRepo 'gen.py') -Value "p.write_text(p.read_text() + '''`n/// 수정으로 더한 설명`nfn later() {}`n''')" -Encoding utf8
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $pyRepo; tool_input = @{ command = 'python gen.py' } } | ConvertTo-Json -Compress)
Assert-Case -Name "python 새 주석: 커밋 뒤 수정으로 새 /// 문자열을 더한 .py 실행은 차단 (PN-modified-newcode)" -R $r -ExpectExit 2 -ExpectContains 'python 스크립트로 소스 파일에 새 주석을 씁니다'

$pnMsg = 'python 스크립트로 소스 파일에 새 주석을 씁니다'
$snMsg = '셸 명령으로 소스 파일에 새 주석을 씁니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'EOF'`np='src/fixture.rs'`nt=open(p).read()`nt=t.replace('    projects: P,\n}', '    projects: P,\n    dir: PathBuf,\n}')`nopen(p,'w').write(t)`nEOF")
Assert-Case -Name "python 새 주석 (범위 축소): 주석 없는 새 필드 줄은 통과 (PN-code-only)" -R $r -ExpectExit 0 -ExpectNotContains $pnMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'EOF'`np='src/fixture.rs'`nt=open(p).read()`nt=t.replace('    projects: P,\n}', '    projects: P,\n    /// 새 설명\n    dir: PathBuf,\n}')`nopen(p,'w').write(t)`nEOF")
Assert-Case -Name "python 새 주석: 새 필드 위의 새 /// 줄 → 차단하고 그 줄을 짚는다 (PN-field-doc)" -R $r -ExpectExit 2 -ExpectContains '/// 새 설명'
Assert-Case -Name "python 새 주석: 차단 메시지가 주석 줄만 빼면 통과한다고 알린다 (PN-drop-hint)" -R $r -ExpectExit 2 -ExpectContains '새 주석 줄만 빼고'
Assert-Case -Name "python 새 주석: 차단 메시지가 절대 임시 경로 리터럴로 통과하는 길을 알린다 (SN-py-temp-hint)" -R $r -ExpectExit 2 -ExpectContains '절대 임시 경로'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'EOF'`np='/tmp/probe/fixture.rs'`nt=open(p).read()`nt=t.replace('    projects: P,\n}', '    projects: P,\n    /// 새 설명\n    dir: PathBuf,\n}')`nopen(p,'w').write(t)`nEOF")
Assert-Case -Name "python 새 주석 (음성): 대상 리터럴을 절대 임시 경로로 고친 명령은 통과 (SN-py-abs-temp)" -R $r -ExpectExit 0 -ExpectNotContains $pnMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cd `"`$TEMP/probe`" && printf '// d\npub fn added() {}\n' >> src/main.rs")
Assert-Case -Name "셸 새 주석: 앞 cd 가 임시 폴더여도 상대 대상 쓰기는 차단을 유지하고 통과 길을 알린다 (SN-cd-temp)" -R $r -ExpectExit 2 -ExpectContains '절대 임시 경로'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "printf '// d\npub fn added() {}\n' >> `"`$TEMP/probe/src/main.rs`"")
Assert-Case -Name "셸 새 주석 (음성): 대상을 절대 임시 경로로 고친 명령은 통과 (SN-abs-temp)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$snCodeOnly = @(
    @{ Id = 'sed-s'; Cmd = "sed -i '12s|    projects: P,|    projects: P,\n    dir: PathBuf,|' src/fixture.rs" },
    @{ Id = 'sed-a'; Cmd = "sed -i '3a\    pub x: u8,' src/a.rs" },
    @{ Id = 'printf'; Cmd = "printf '\npub fn probe(line: &str) {\n}\n' >> src/a.rs" },
    @{ Id = 'cat'; Cmd = "cat >> src/a.rs <<'X'`nfn added() {}`nX" }
)
foreach ($c in $snCodeOnly) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "셸 새 주석 (범위 축소): 주석 없는 새 코드 쓰기는 통과 (SN-code-only-$($c.Id))" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
}
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i '12s|    projects: P,|    projects: P,\n    // 새 설명\n    dir: PathBuf,|' src/fixture.rs")
Assert-Case -Name "셸 새 주석: sed 다줄 치환으로 새 주석 → 차단 (SN-sed-multi)" -R $r -ExpectExit 2 -ExpectContains $snMsg
Assert-Case -Name "셸 새 주석: 차단 메시지가 주석 줄만 빼면 통과한다고 알린다 (SN-drop-hint)" -R $r -ExpectExit 2 -ExpectContains '새 주석 줄만 빼고'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i '112s|/// 옛 설명이다|/// 새로 쓴 설명이다|' src/refresh.rs")
Assert-Case -Name "셸 새 주석: sed 한 줄 치환으로 doc 주석 줄 교체 → 차단 (SN-sed-comment)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i '3a\    // 새 설명' src/a.rs")
Assert-Case -Name "셸 새 주석: sed a 명령으로 새 주석 줄 추가 → 차단 (SN-sed-append)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "printf '\n/// d\npub fn probe(line: &str) {\n}\n' >> src/a.rs")
Assert-Case -Name "셸 새 주석: printf >> 로 새 /// → 차단 (SN-printf)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "echo -e '\n// d\nfn added() {}' >> src/a.rs")
Assert-Case -Name "셸 새 주석: echo -e >> 로 새 주석 → 차단 (SN-echo)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat >> src/a.rs <<'X'`n// d`nfn added() {}`nX")
Assert-Case -Name "셸 새 주석: cat >> heredoc 으로 새 주석 → 차단 (SN-cat)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "tee -a tools/a.py <<'X'`n# d`nx = 1`nX")
Assert-Case -Name "셸 새 주석: tee -a heredoc 으로 .py 에 새 # 주석 → 차단 (SN-tee)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > `".artifacts/docs2.py`" <<'X'`np='README.md'; s=open(p).read()`ns=s[:9]+'''## 필요한 프로그램`n`n## 처음 받은 뒤`n'''+s[9:]`nopen(p,'w').write(s)`nX")
Assert-Case -Name "셸 새 주석 (음성): .py 삼중 따옴표 문자열 안의 마크다운 제목은 통과 (SN-py-string 오탐 수정)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "tee tools/gen.ps1 <<'X'`n`$t = @'`n# 제목`n'@`nX")
Assert-Case -Name "셸 새 주석 (음성): .ps1 here-string 안의 # 줄은 통과 (SN-ps-string)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > tools/a.py <<'X'`ns='''## 제목`n## 본문`n'''`n# 진짜 주석`nX")
Assert-Case -Name "셸 새 주석: 문자열이 닫힌 뒤의 # 주석은 차단하고 그 줄을 짚는다 (SN-py-string-after)" -R $r -ExpectExit 2 -ExpectContains ' : # 진짜 주석'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat >> tools/a.py <<'X'`n'''`n# 새 주석`nX")
Assert-Case -Name "셸 새 주석: 덧붙이는 조각은 따옴표 짝을 알 수 없어 차단을 유지 (SN-py-string-append)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > `"C:/my repo/gen.py`" <<'X'`nopen('src/a.py','a').write('''`n# 새 주석`nx = 1`n''')`nX`npython `"C:/my repo/gen.py`"")
Assert-Case -Name "python 새 주석: 공백 든 경로에 만들어 돌리는 .py 의 본문도 판정해 차단 (PN-quoted-script)" -R $r -ExpectExit 2 -ExpectContains $pnMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "tee tools/gen.py <<'X'`nopen('src/a.py','a').write('''`n# 새 주석`nx = 1`n''')`nX`npython tools/gen.py")
Assert-Case -Name "python 새 주석: tee 로 만들어 돌리는 .py 의 본문도 판정해 차단 (PN-tee-script)" -R $r -ExpectExit 2 -ExpectContains $pnMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i '419s| origin_url: None,| origin_url: Some(x),|' src/refresh.rs")
Assert-Case -Name "셸 새 주석 (음성): sed 한 줄 값 치환은 통과 (SN-sed-value)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'sed -i -E ''s|^(\s*)wide: (false,)$|\1wide: \2\n\1// menu 설명|'' src/a.rs')
Assert-Case -Name "셸 새 주석: sed 역참조 \1 뒤 \n 으로 새 주석 줄 → 차단하고 그 줄을 짚는다 (SN-sed-backref)" -R $r -ExpectExit 2 -ExpectContains ' : // menu 설명'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'sed -i -E ''s/^(\s*)wide: false,$/\1wide: true,/'' src/a.rs')
Assert-Case -Name "셸 새 주석 (음성): 줄바꿈 없는 역참조 값 치환은 통과 (SN-sed-backref-value)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'sed -i -E ''s|^(\s*)// foo$|\1// foo\n\1bar();|'' src/a.rs')
Assert-Case -Name "셸 새 주석 (음성): 앵커·공백 캡처가 붙은 패턴에 있던 주석 줄은 기존 주석이라 통과 (SN-sed-anchor 오탐 수정)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'sed -i ''s|^mod a;$|// b 설명\n&|'' src/a.rs')
Assert-Case -Name "셸 새 주석: & 로 매치를 되쓰며 앞에 새 주석 줄 → 차단 (SN-sed-amp)" -R $r -ExpectExit 2 -ExpectContains ' : // b 설명'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "printf -- '- a\n- b\n' >> docs/x.md")
Assert-Case -Name "셸 새 주석 (음성): 대상 확장자 밖(.md) printf 는 통과 (SN-printf-md)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$snCls = "`n// d`npublic class Probe { static void Main() { } }`nX"
$snTempPass = @(
    @{ Id = 'SN-temp-assign'; Cmd = "S=`"`$TEMP/karina-plugin/scratch`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-temp-env'; Cmd = "cat > `"`$TEMP/probe/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-tmp-tee'; Cmd = "tee `"`${TMP}/probe/a.rs`" <<'X'`n// d`npub fn added() {}`nX" },
    @{ Id = 'SN-tmp-literal'; Cmd = "cat > /tmp/probe/a.cs <<'X'$snCls" },
    @{ Id = 'SN-dotdot-nontarget'; Cmd = "cat > /tmp/../x.txt <<'X'$snCls" }
)
foreach ($c in $snTempPass) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "셸 새 주석 (음성): 임시 폴더 쓰기는 변수를 펼쳐 통과 ($($c.Id))" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
}
$snBlock = @(
    @{ Id = 'SN-dotdot-literal'; Cmd = "cat > /tmp/../../repo/src/Probe.cs <<'X'$snCls" },
    @{ Id = 'SN-dotdot-var'; Cmd = "S=`"`$TEMP`"; cat > `"`$S/../../repo/src/a.cs`" <<'X'$snCls" },
    @{ Id = 'SN-unset-var'; Cmd = "cat > `"`$UNSET_DIR/src/a.cs`" <<'X'$snCls" },
    @{ Id = 'SN-assign-after'; Cmd = "cat > `"`$S/a.cs`" <<'X'$snCls`nS=`"`$TEMP`"" }
)
foreach ($c in $snBlock) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "셸 새 주석: 임시 폴더 밖으로 풀리는 쓰기는 차단 ($($c.Id))" -R $r -ExpectExit 2 -ExpectContains $snMsg
}
$env:KARINA_SN_OUTSIDE = $env:TEMP
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > `"`$KARINA_SN_OUTSIDE/Probe.cs`" <<'X'$snCls")
Remove-Item Env:KARINA_SN_OUTSIDE
Assert-Case -Name "셸 새 주석: 값이 임시 폴더인 목록 밖 환경변수는 펼치지 않아 차단 (SN-outside-env)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$snCondBlock = @(
    @{ Id = 'SN-cond-subshell'; Cmd = "S=src; (S=`"`$TEMP`"); cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-and'; Cmd = "S=src; false && S=`"`$TEMP`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-or'; Cmd = "S=src; true || S=`"`$TEMP`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-if'; Cmd = "S=src; if false; then S=`"`$TEMP`"; fi; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-if-inner'; Cmd = "S=src; if false; then echo; S=`"`$TEMP`"; fi; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-subshell-inner'; Cmd = "S=src; (echo; S=`"`$TEMP`"); cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-case'; Cmd = "S=src; case x in a) S=`"`$TEMP`";; esac; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-if-echo-fi'; Cmd = "S=src; if false; then echo fi; S=`"`$TEMP`"; fi; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-brace-echo'; Cmd = "S=src; false && { echo }; S=`"`$TEMP`"; }; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-func'; Cmd = "S=src; f() { S=`"`$TEMP`"; }; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-func-kw'; Cmd = "S=src; function f { S=`"`$TEMP`"; }; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-select'; Cmd = "S=src; select y in a; do S=`"`$TEMP`"; break; done; cat > `"`$S/Probe.cs`" <<'X'$snCls" }
)
foreach ($c in $snCondBlock) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "셸 새 주석: 실행되지 않을 수 있는 대입은 풀지 않아 차단 ($($c.Id))" -R $r -ExpectExit 2 -ExpectContains $snMsg
}
$snCondPass = @(
    @{ Id = 'SN-cond-and-after'; Cmd = "S=`"`$TEMP/p`"; mkdir -p `"`$S`" && cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-quoted'; Cmd = "echo `"a && b`"; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-pipe-before'; Cmd = "ls | head; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-after-case'; Cmd = "case x in a) echo;; esac; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-brace-exp'; Cmd = "mkdir -p {a,b}; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-brace-exp-suffix'; Cmd = "cp x{,.bak}; echo {1..3}; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-group-closed'; Cmd = "{ echo a; }; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-brace-var'; Cmd ="T=`${TEMP}; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-redirect-amp'; Cmd ="ls 2>&1; S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-closed-subshell'; Cmd ="(cd x); S=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'SN-cond-heredoc-tokens'; Cmd = "cat > `"`$TEMP/a.txt`" <<'Y'`nif (x) {`nY`nS=`"`$TEMP/p`"; cat > `"`$S/Probe.cs`" <<'X'$snCls" }
)
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > D:/proj/AppData/Local/Temp/src/Probe.cs <<'X'$snCls")
Assert-Case -Name "셸 새 주석: 사용자 폴더 밖 AppData/Local/Temp 는 임시 폴더가 아니다 → 차단 (SN-appdata-mid)" -R $r -ExpectExit 2 -ExpectContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'EOF'`nopen('D:/proj/AppData/Local/Temp/src/a.rs','w').write('''/// d`nfn x() {}`n''')`nEOF")
Assert-Case -Name "python 새 주석: 사용자 폴더 밖 AppData/Local/Temp 는 임시 폴더가 아니다 → 차단 (PN-appdata-mid)" -R $r -ExpectExit 2 -ExpectContains $pnMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > C:/Users/u/AppData/Local/Temp/probe/Probe.cs <<'X'$snCls")
Assert-Case -Name "셸 새 주석 (음성): 사용자 폴더 아래 AppData/Local/Temp 는 통과 (SN-appdata-user)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > /c/Users/u/AppData/Local/Temp/probe/Probe.cs <<'X'$snCls")
Assert-Case -Name "셸 새 주석 (음성): Git Bash 꼴 사용자 Temp 도 통과 (SN-appdata-gitbash)" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
foreach ($c in $snCondPass) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "셸 새 주석 (음성): 무조건 실행되는 대입은 그대로 펼쳐 통과 ($($c.Id))" -R $r -ExpectExit 0 -ExpectNotContains $snMsg
}
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'EOF'`nopen('/tmp/../repo/src/a.rs','w').write('// d\npub fn x() {}\n')`nEOF")
Assert-Case -Name "python 새 주석: /tmp/../ 로 빠지는 경로는 임시 폴더가 아니다 → 차단 (PN-dotdot)" -R $r -ExpectExit 2 -ExpectContains $pnMsg
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'EOF'`nopen('/tmp/../a.rs','w').write('x = 1')`nEOF")
Assert-Case -Name "python 새 주석 (음성): /tmp/../ 경로라도 한 줄 리터럴은 통과 (PN-dotdot-oneline)" -R $r -ExpectExit 0 -ExpectNotContains $pnMsg
$ksFwd = ($env:LOCALAPPDATA -replace '\\', '/') + '/karina-plugin'
$ksMsys = $ksFwd -replace '^([A-Za-z]):', '/$1'
$ksPass = @(
    @{ Id = 'KS-py'; Cmd = "python - <<'EOF'`nopen('$ksFwd/scratch/a.rs','w').write('// d\npub fn x() {}\n')`nEOF" },
    @{ Id = 'KS-sh'; Cmd = "cat > `"$ksFwd/scratch/p/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'KS-env'; Cmd = "cat > `"`$LOCALAPPDATA/karina-plugin/scratch/Probe.cs`" <<'X'$snCls" },
    @{ Id = 'KS-msys'; Cmd = "cat > `"$ksMsys/scratch/Probe.cs`" <<'X'$snCls" }
)
foreach ($c in $ksPass) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "새 주석: 보관 루트 scratch 쓰기는 통과 ($($c.Id))" -R $r -ExpectExit 0 -ExpectNotContains '새 주석을 씁니다'
}
$ksBlock = @(
    @{ Id = 'KS-dotdot'; Cmd = "cat > `"$ksFwd/scratch/../../repo/a.cs`" <<'X'$snCls" },
    @{ Id = 'KS-sibling'; Cmd = "cat > `"$ksFwd/scratchx/a.cs`" <<'X'$snCls" },
    @{ Id = 'KS-backup'; Cmd = "cat > `"$ksFwd/backup/a.cs`" <<'X'$snCls" },
    @{ Id = 'KS-verify'; Cmd = "python - <<'EOF'`nopen('$ksFwd/verify/a.rs','w').write('// d\npub fn x() {}\n')`nEOF" }
)
foreach ($c in $ksBlock) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "새 주석: 보관 루트 scratch 밖 쓰기는 차단 ($($c.Id))" -R $r -ExpectExit 2 -ExpectContains '새 주석을 씁니다'
}
}

if (Test-ScenarioUnit 3) {
$bwMark = '[SCREEN BASELINE WARNING]'
function New-BwRepo([string]$Name, [string]$VerifyLine) {
    $d = Join-Path $work $Name
    New-Item -ItemType Directory (Join-Path $d '.git') -Force | Out-Null
    $body = '# AGENTS.md' + [Environment]::NewLine + [Environment]::NewLine + '- **Build**: `cargo build`' + [Environment]::NewLine
    if ($VerifyLine) { $body += $VerifyLine + [Environment]::NewLine }
    $body | Set-Content (Join-Path $d 'AGENTS.md')
    return $d
}
function Invoke-BwCase([string]$Cwd, [string]$Command) {
    return Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'Bash'; cwd = $Cwd; tool_input = @{ command = $Command } } | ConvertTo-Json -Compress)
}
$bwRepo = New-BwRepo 'bw-verify' '- **Verify (앱 조작)**: `.claude/skills/verify-app/`'
$bwNone = New-BwRepo 'bw-verify-none' '- **Verify (앱 조작)**: 없음'
$bwBare = New-BwRepo 'bw-verify-absent' ''
$r = Invoke-BwCase $bwRepo ('cd "' + $bwRepo + '"; B="' + $work + '/base-a84d4b8"; git worktree add --detach "$B" a84d4b8 2>&1 | tail -1')
Assert-Case -Name "base-worktree: Verify (앱 조작) 레포의 BASE worktree add 는 화면 기준선 경고 + exit 0" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $work ('git -C "' + $bwRepo + '" worktree add ../b HEAD')
Assert-Case -Name "base-worktree: 다른 cwd 에서 -C 로 그 레포에 worktree add 해도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo ('git -C "' + $bwRepo + '" worktree add --detach "' + $work + '/scratch/chain-parent-3" abc1234')
Assert-Case -Name "base-worktree: 체인 감사 worktree(chain-parent-*)는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $bwMark
$r = Invoke-BwCase $bwNone 'git worktree add ../b HEAD'
Assert-Case -Name "base-worktree: Verify (앱 조작) 이 없음이면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $bwMark
$r = Invoke-BwCase $bwBare 'git worktree add ../b HEAD'
Assert-Case -Name "base-worktree: Verify 줄 없는 AGENTS.md 레포는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $bwMark
$r = Invoke-BwCase $bwRepo 'git worktree list'
Assert-Case -Name "base-worktree: worktree list 는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $bwMark
$r = Invoke-BwCase $bwRepo "grep -n 'git worktree add' notes.md"
Assert-Case -Name "base-worktree: 검색 명령의 따옴표 문자열 속 worktree add 는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $bwMark
$r = Invoke-BwCase $work ('cd "' + $bwRepo + '"; git worktree add ../b HEAD')
Assert-Case -Name "base-worktree: 다른 cwd 에서 cd <레포>; 뒤의 worktree add 도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $work ('cd "' + $bwRepo + '" && git worktree add ../b HEAD')
Assert-Case -Name "base-worktree: 다른 cwd 에서 cd <레포> && 뒤의 worktree add 도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo 'git.exe worktree add ../b HEAD'
Assert-Case -Name "base-worktree: git.exe worktree add 도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo 'git --no-pager worktree add ../b HEAD'
Assert-Case -Name "base-worktree: 전역 옵션(--no-pager) 뒤의 worktree add 도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo 'GIT_TRACE=0 git worktree add ../b HEAD'
Assert-Case -Name "base-worktree: 환경변수 대입 접두 뒤의 worktree add 도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo '(git worktree add ../b HEAD)'
Assert-Case -Name "base-worktree: 괄호로 감싼 worktree add 도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo 'git worktree add ../base -b chain-parent-x'
Assert-Case -Name "base-worktree: 브랜치 이름이 chain-parent- 여도 경로가 아니면 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$bwMsys = '/' + $bwRepo.Substring(0, 1).ToLower() + ($bwRepo.Substring(2) -replace '\\', '/')
$r = Invoke-BwCase $work ('cd "' + $bwMsys + '" && git worktree add ../b HEAD')
Assert-Case -Name "base-worktree: cd 대상이 Git Bash 꼴(/c/…)이어도 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo 'cd /no/such/dir-xyz; git worktree add ../b HEAD'
Assert-Case -Name "base-worktree: cd 대상이 폴더가 아니면 직전 기준 폴더로 판정해 경고" -R $r -ExpectExit 0 -ExpectContains $bwMark
$r = Invoke-BwCase $bwRepo ('cd "' + $bwNone + '"; git worktree add ../b HEAD')
Assert-Case -Name "base-worktree: cd 로 Verify 없는 레포에 옮겨 가면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $bwMark
$r = Invoke-BwCase $bwRepo ('git worktree add --detach "' + $work + '/sp ace/chain-parent-3" abc1234')
Assert-Case -Name "base-worktree: 공백 든 따옴표 경로의 chain-parent-* 도 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $bwMark
$svMark = '[SCREEN VERIFIER WARNING]'
$svState = Join-Path $env:USERPROFILE '.claude/.state/loop-continue'
New-Item -ItemType Directory $svState -Force | Out-Null
[System.IO.File]::WriteAllText((Join-Path $svState 'sv-on.active'), '')
function Invoke-SvCase([string]$Cwd, [string]$Command, [string]$Sid = 'sv-on', [string]$AgentId = '') {
    $o = @{ session_id = $Sid; tool_name = 'Bash'; cwd = $Cwd; tool_input = @{ command = $Command } }
    if ($AgentId) { $o.agent_id = $AgentId }
    return Invoke-Hook 'guard-bash.ps1' ($o | ConvertTo-Json -Compress)
}
$r = Invoke-SvCase $bwRepo 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/launch.ps1 -Fresh'
Assert-Case -Name "screen-verifier: implement 루프 중 메인이 Verify 스킬 스크립트를 -File 로 실행하면 경고 + exit 0" -R $r -ExpectExit 0 -ExpectContains $svMark
$r = Invoke-SvCase $bwRepo ('& "' + $bwRepo + '\.claude\skills\verify-app\helpers\shot.ps1"')
Assert-Case -Name "screen-verifier: 역슬래시 절대 경로의 & 호출도 경고" -R $r -ExpectExit 0 -ExpectContains $svMark
$r = Invoke-SvCase $bwRepo 'cd x; bash .claude/skills/verify-app/run.sh'
Assert-Case -Name "screen-verifier: 앞 세그먼트 뒤의 bash 실행도 경고" -R $r -ExpectExit 0 -ExpectContains $svMark
$r = Invoke-SvCase $bwRepo 'S=.claude/skills/verify-app/helpers; pwsh -NoProfile -File $S/shot.ps1 -Name a'
Assert-Case -Name "screen-verifier: 같은 명령의 변수 대입으로 넘긴 스킬 경로 실행도 경고" -R $r -ExpectExit 0 -ExpectContains $svMark
$r = Invoke-SvCase $bwRepo 'S=".claude/skills/verify-app/helpers" && bash "${S}/run.sh"'
Assert-Case -Name "screen-verifier: 따옴표 대입과 중괄호 변수 꼴도 경고" -R $r -ExpectExit 0 -ExpectContains $svMark
$r = Invoke-SvCase $bwRepo 'S=.claude/skills/verify-app/helpers; grep -n Fresh $S/launch.ps1'
Assert-Case -Name "screen-verifier (음성): 변수 경로를 grep 으로 읽기만 하면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'S=.claude/other; pwsh -NoProfile -File $S/launch.ps1'
Assert-Case -Name "screen-verifier (음성): 변수가 스킬 폴더 밖을 가리키면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/launch.ps1' -AgentId 'a1'
Assert-Case -Name "screen-verifier (음성): 서브에이전트 실행은 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/launch.ps1' -Sid 'sv-off'
Assert-Case -Name "screen-verifier (음성): implement 발동 마커가 없으면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwNone 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/launch.ps1'
Assert-Case -Name "screen-verifier (음성): Verify (앱 조작) 이 없음이면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$svLaunch = 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/launch.ps1 -Fresh'
$svBody = '앱 출력·스크린샷이 이 세션 컨텍스트에 쌓이고'
$svSidA = 'sv-dedup-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
$svSidB = 'sv-dedup-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
foreach ($s in @($svSidA, $svSidB)) { [System.IO.File]::WriteAllText((Join-Path $svState ($s + '.active')), '') }
$r = Invoke-SvCase $bwRepo $svLaunch $svSidA
Assert-Case -Name "screen-verifier: 세션 첫 경고는 전문을 낸다 (SV-first)" -R $r -ExpectExit 0 -ExpectContains 'task 루프의 화면 조작은 karina:screen-verifier 에 맡깁니다('
$r = Invoke-SvCase $bwRepo 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/shot.ps1 -Name a' $svSidA
Assert-Case -Name "screen-verifier: 같은 세션 두 번째 경고는 한 줄이다 (SV-repeat)" -R $r -ExpectExit 0 -ExpectContains '이 세션 반복'
Assert-Case -Name "screen-verifier: 같은 세션 두 번째 경고에는 전문 둘째 줄이 없다 (SV-repeat-short)" -R $r -ExpectExit 0 -ExpectNotContains $svBody
$r = Invoke-SvCase $bwRepo $svLaunch $svSidB
Assert-Case -Name "screen-verifier: 다른 세션의 첫 경고는 다시 전문이다 (SV-other)" -R $r -ExpectExit 0 -ExpectContains $svBody
Assert-Case -Name "screen-verifier: 첫 경고 전문은 CLI 실기용 기동·정리를 정당한 쓰임으로 적는다 (SV-first-cli)" -R $r -ExpectExit 0 -ExpectContains 'CLI 실기'
$r = Invoke-SvCase $bwRepo $svLaunch $svSidB
Assert-Case -Name "screen-verifier: 같은 세션 반복이 기동 스크립트뿐이면 경고하지 않는다 (SV-repeat-lifecycle)" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/Cleanup.ps1 -RunId x' $svSidB
Assert-Case -Name "screen-verifier: 같은 세션 반복이 정리 스크립트뿐이면 경고하지 않는다 (SV-repeat-cleanup)" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo ($svLaunch + '; pwsh -NoProfile -File .claude/skills/verify-app/helpers/shot.ps1 -Name a') $svSidB
Assert-Case -Name "screen-verifier: 반복이라도 같은 명령에 조작 스크립트가 있으면 한 줄 경고 (SV-repeat-mixed)" -R $r -ExpectExit 0 -ExpectContains '이 세션 반복'
$r = Invoke-SvCase $bwRepo ($svLaunch + '; orca computer click --app x') $svSidB
Assert-Case -Name "screen-verifier: 반복이라도 같은 명령에 computer 조작이 있으면 한 줄 경고 (SV-repeat-computer)" -R $r -ExpectExit 0 -ExpectContains '이 세션 반복'
$r = Invoke-SvCase $bwRepo 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/launch-app.ps1' $svSidB
Assert-Case -Name "screen-verifier: 이름이 기동·점검·정리와 정확히 같지 않으면 반복 경고 (SV-repeat-name)" -R $r -ExpectExit 0 -ExpectContains '이 세션 반복'
$r = Invoke-SvCase $bwRepo 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/stop.ps1 -RunDir x' $svSidB
Assert-Case -Name "screen-verifier: 같은 세션 반복이 종료 스크립트뿐이면 경고하지 않는다 (SV-repeat-stop)" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'H=.claude/skills/verify-app/helpers/verify.ps1; pwsh -NoProfile -File $H cleanup -RunId x' $svSidB
Assert-Case -Name "screen-verifier: 같은 세션 반복이 한 스크립트의 정리 하위 명령뿐이면 경고하지 않는다 (SV-repeat-subcmd)" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'H=.claude/skills/verify-app/helpers/verify.ps1; pwsh -NoProfile -File $H nodes' $svSidB
Assert-Case -Name "screen-verifier: 한 스크립트의 조작 하위 명령은 반복 경고 (SV-repeat-subcmd-op)" -R $r -ExpectExit 0 -ExpectContains '이 세션 반복'
$svSelf = New-BwRepo 'sv-self' '- **Verify (앱 조작)**: `.claude/skills/verify-app/`'
('# plan' + [Environment]::NewLine + '- **Files**: `.claude/skills/verify-app/helpers/shot.ps1` · `README.md`') | Set-Content (Join-Path $svSelf 'plan.md')
$r = Invoke-SvCase $svSelf 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/shot.ps1 -Name a'
Assert-Case -Name "screen-verifier (음성): plan Files 가 검증 스킬 자체를 고치면 경고하지 않는다 (SV-self-edit)" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$svOther = New-BwRepo 'sv-other-plan' '- **Verify (앱 조작)**: `.claude/skills/verify-app/`'
('# plan' + [Environment]::NewLine + '- **Files**: `src/app.rs`' + [Environment]::NewLine + '본문에 .claude/skills/verify-app/ 언급') | Set-Content (Join-Path $svOther 'plan.md')
$r = Invoke-SvCase $svOther 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/shot.ps1 -Name a'
Assert-Case -Name "screen-verifier: plan Files 밖에서만 검증 스킬을 언급하면 경고 (SV-self-edit-neg)" -R $r -ExpectExit 0 -ExpectContains $svMark
$rcMark = '[REFERENCE CAT WARNING]'
$rcRef = 'C:/Users/u/.claude/plugins/cache/karina-plugins/karina/3.56.0/skills/implement/references/loop-pacing.md'
function Invoke-RcCase([string]$Command, [string]$Tool = 'Bash') {
    return Invoke-Hook 'guard-bash.ps1' (@{ session_id = 'rc'; tool_name = $Tool; cwd = $work; tool_input = @{ command = $Command } } | ConvertTo-Json -Compress)
}
$r = Invoke-RcCase ('cat "' + $rcRef + '"')
Assert-Case -Name "reference-cat: 스킬 참조 문서를 통째 cat 하면 Read 안내 경고 + exit 0" -R $r -ExpectExit 0 -ExpectContains $rcMark
$r = Invoke-RcCase 'cat skills/implement/SKILL.md skills/implement/references/loop-stop-patterns.md'
Assert-Case -Name "reference-cat: SKILL.md 를 통째 cat 해도 경고" -R $r -ExpectExit 0 -ExpectContains $rcMark
$r = Invoke-RcCase 'Get-Content C:\x\skills\plan\references\interview.md' 'PowerShell'
Assert-Case -Name "reference-cat: PowerShell 의 범위 없는 Get-Content 도 경고" -R $r -ExpectExit 0 -ExpectContains $rcMark
$r = Invoke-RcCase ('cat "' + $rcRef + '" | grep -n Wait')
Assert-Case -Name "reference-cat (음성): 파이프로 넘기는 cat 은 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $rcMark
$r = Invoke-RcCase ("grep -n '^## ' " + $rcRef + "; sed -n 1,40p " + $rcRef)
Assert-Case -Name "reference-cat (음성): grep 목차·sed 범위 읽기는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $rcMark
$r = Invoke-RcCase 'Get-Content skills/plan/references/interview.md -TotalCount 40' 'PowerShell'
Assert-Case -Name "reference-cat (음성): 범위 인자가 있는 Get-Content 는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $rcMark
$r = Invoke-RcCase 'cat README.md docs/conventions.md'
Assert-Case -Name "reference-cat (음성): 스킬 참조·SKILL.md 패턴 밖 md 는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $rcMark
$r = Invoke-SvCase $bwBare 'pwsh -NoProfile -File .claude/skills/verify-app/helpers/launch.ps1'
Assert-Case -Name "screen-verifier (음성): Verify 줄 없는 레포는 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'grep -n Fresh .claude/skills/verify-app/helpers/launch.ps1'
Assert-Case -Name "screen-verifier (음성): 스킬 스크립트를 grep 으로 읽기만 하면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
$r = Invoke-SvCase $bwRepo 'cat .claude/skills/verify-app/helpers/launch.ps1'
Assert-Case -Name "screen-verifier (음성): 스킬 스크립트를 cat 으로 읽기만 하면 경고하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $svMark
}

if (Test-ScenarioUnit 1) {
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > a.txt <<'EOF'`necho x > plan.md`nEOF")
Assert-Case -Name "hd: cat > a.txt 데이터 싱크 본문의 > plan.md 는 통과 (HD1 오탐 수정)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "mkdir -p d && cat > d/a.txt <<'EOF'`necho x > plan.md`nEOF")
Assert-Case -Name "hd: 앞에 명령이 붙은 데이터 싱크(mkdir && cat >) 본문도 통과 (HD2 오탐 수정)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "tee a.txt <<'EOF'`necho x > plan.md`nEOF")
Assert-Case -Name "hd: tee 데이터 싱크 본문의 > plan.md 는 통과 (HD3 오탐 수정)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > plan.md <<'EOF'`nx`nEOF")
Assert-Case -Name "hd: cat > plan.md 는 여는 줄이 남아 차단 (HD4 차단 유지)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "python - <<'EOF'`nopen('plan.md','w').write('x')`nEOF")
Assert-Case -Name "hd: 실행 heredoc 본문의 open(plan.md,w) 는 차단 (HD5 차단 유지)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > w.py <<'EOF'`nopen('plan.md','w').write('x')`nEOF`npython w.py")
Assert-Case -Name "hd: 파일로 쓰고 실행 — 싱크 본문의 open(plan.md,w) 는 원문 검사가 막는다 (HD6 차단 유지)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

$ptBlock = '스크립트로 쓰려 합니다'
$ptTemp = [System.IO.Path]::GetTempPath().TrimEnd('\', '/') -replace '\\', '/'
$ptTempDeny = @(
    @{ Name = '절대 Temp 경로의 plan.md 리다이렉트도 차단하고 Write 도구를 안내'; Cmd = ('echo x > "' + $ptTemp + '/fx/plan.md"') },
    @{ Name = '따옴표 없이 쓴 절대 Temp 경로도 차단하고 Write 도구를 안내'; Cmd = ('echo x > ' + $ptTemp + '/fx/plan.md') },
    @{ Name = 'tee <절대 Temp 경로>/plan.md 도 차단하고 Write 도구를 안내'; Cmd = ('echo x | tee "' + $ptTemp + '/karina-plugin/scratch/snap/plan.md"') },
    @{ Name = 'Set-Content -Path <절대 Temp 경로>/plan.md 도 차단하고 Write 도구를 안내'; Cmd = ('Set-Content -Path "' + $ptTemp + '/fx/plan.md" -Value x') },
    @{ Name = 'mkdir 뒤 printf 로 절대 Temp 경로에 쓰기도 차단하고 Write 도구를 안내'; Cmd = ('mkdir -p "' + $ptTemp + '/fx" && printf ''# plan\n- [ ] T1 $x (a)\n'' > "' + $ptTemp + '/fx/plan.md"') }
)
foreach ($c in $ptTempDeny) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "plan-write Temp — $($c.Name)" -R $r -ExpectExit 2 -ExpectContains 'Write 도구로 그 경로에 쓰거나'
}
$ptDeny = @(
    @{ Name = '레포 plan.md 리다이렉트는 차단'; Cmd = 'echo x > plan.md' },
    @{ Name = 'Temp 스크립트로 레포 plan.md 를 쓰는 python 은 차단'; Cmd = "cat > `"`$TEMP/pl.py`" <<'EOF'`np='plan.md'`nopen(p,'w').write('x')`nEOF`npython `"`$TEMP/pl.py`"" },
    @{ Name = '풀리지 않는 변수 접두는 차단'; Cmd = 'echo x > "$UNKNOWN_DIR/plan.md"' },
    @{ Name = 'Temp 를 벗어나는 상위 폴더 경로는 차단'; Cmd = 'echo x > "$TEMP/../../../../repo/plan.md"' },
    @{ Name = 'Temp 로 cd 한 뒤 레포로 다시 cd 한 상대 plan.md 는 차단'; Cmd = 'cd "$TEMP" && cd "D:/repo" && echo x > plan.md' },
    @{ Name = '서브셸 ( cd <Temp> ) 뒤 상대 plan.md 는 차단'; Cmd = '(cd "$TEMP") && echo x > plan.md' },
    @{ Name = 'Temp 로 대입한 변수를 . 로 다시 대입하면 차단'; Cmd = 'D="$TEMP/x"; D=.; echo x > "$D/plan.md"' },
    @{ Name = '%TEMP%/plan.md 는 차단'; Cmd = 'echo x > "%TEMP%/plan.md"' },
    @{ Name = 'Temp 로 cd 한 뒤 상대 plan.md 는 차단(cwd 를 추론하지 않는다)'; Cmd = ('S="' + $ptTemp + '/sp"; mkdir -p "$S" && cd "$S" && git init -q r && cd r && echo x > plan.md') },
    @{ Name = '없는 Temp 폴더로 cd 가 실패한 뒤 ; 로 이은 상대 plan.md 는 차단'; Cmd = 'cd "$TEMP/nonexist" ; echo x > plan.md' },
    @{ Name = 'cd <Temp> || 뒤 상대 plan.md 는 차단'; Cmd = 'cd "$TEMP/x" || echo x > plan.md' },
    @{ Name = 'Temp 로 cd 한 뒤 bash -c 안에서 레포로 cd 한 상대 plan.md 는 차단'; Cmd = 'cd "$TEMP/x" && bash -c ''cd D:/repo && echo x > plan.md''' },
    @{ Name = 'Temp 로 cd 한 뒤 cd - 로 돌아온 상대 plan.md 는 차단'; Cmd = 'cd "$TEMP/x" && cd - && echo x > plan.md' },
    @{ Name = 'pushd <Temp> 뒤 popd 한 상대 plan.md 는 차단'; Cmd = 'pushd "$TEMP/x" && popd && echo x > plan.md' },
    @{ Name = 'Temp 로 cd 한 뒤 cd ~/… 한 상대 plan.md 는 차단'; Cmd = 'cd "$TEMP/x" && cd ~/repo && echo x > plan.md' },
    @{ Name = 'Temp 로 cd 한 뒤 인자 없는 cd 뒤 상대 plan.md 는 차단'; Cmd = 'cd "$TEMP/x" && cd && echo x > plan.md' },
    @{ Name = '$TEMP 접두 경로는 차단(환경변수 값을 짐작하지 않는다)'; Cmd = 'echo x > "$TEMP/fx/plan.md"' },
    @{ Name = '$env:TEMP 접두 경로는 차단'; Cmd = 'echo y > "$env:TEMP/fx/plan.md"' },
    @{ Name = '값이 Temp 경로인 변수 접두도 차단'; Cmd = ('D="' + $ptTemp + '/pc"; mkdir -p "$D" && printf x > "$D/plan.md"') },
    @{ Name = '값이 절대 Temp 경로인 변수 통째 대상도 차단'; Cmd = ('P=plan.md; false && P="' + $ptTemp + '/fx/plan.md"; echo x > "$P"') },
    @{ Name = '실행되지 않는 PWD 대입 뒤 $PWD 접두는 차단'; Cmd = 'false && PWD="$TEMP/x"; echo x > "$PWD/plan.md"' },
    @{ Name = '한 명령 앞 접두 대입 PWD 뒤 $PWD 접두는 차단'; Cmd = 'PWD="$TEMP/x" echo x > "$PWD/plan.md"' },
    @{ Name = '서브셸 안 PWD 대입 뒤 $PWD 접두는 차단'; Cmd = '(PWD="$TEMP/x"); echo x > "$PWD/plan.md"' },
    @{ Name = 'for 로 재대입한 변수 접두는 차단'; Cmd = 'D="$TEMP/x"; for D in .; do echo x > "$D/plan.md"; done' },
    @{ Name = 'read 로 재대입한 변수 접두는 차단'; Cmd = 'D="$TEMP/x"; read D <<< . ; echo x > "$D/plan.md"' },
    @{ Name = '+= 로 Temp 를 벗어난 변수 접두는 차단'; Cmd = 'D="$TEMP/x"; D+=/../../../../../d/repo; echo x > "$D/plan.md"' },
    @{ Name = 'TEMP=. 재대입 뒤 $TEMP 접두는 차단'; Cmd = 'TEMP=.; echo x > "$TEMP/plan.md"' },
    @{ Name = 'export TMP=<레포> 뒤 $TMP 접두는 차단'; Cmd = 'export TMP=D:/repo; echo x > "$TMP/plan.md"' },
    @{ Name = 'printf -v 로 재대입한 변수 접두는 차단'; Cmd = 'D="$TEMP/x"; printf -v D %s .; echo x > "$D/plan.md"' },
    @{ Name = '절대 Temp 경로에서 .. 로 벗어나면 차단'; Cmd = ('echo x > "' + $ptTemp + '/../../../../repo/plan.md"') },
    @{ Name = '절대 Temp 경로 안의 명령 치환은 차단'; Cmd = ('echo x > "' + $ptTemp + '/$(echo ../../..)/plan.md"') },
    @{ Name = '절대 Temp 경로 안의 백틱 치환은 차단'; Cmd = ('echo x > "' + $ptTemp + '/`echo ..`/plan.md"') },
    @{ Name = '절대 Temp 경로 안의 중괄호·글롭 확장은 차단'; Cmd = ('cp plan.md ' + $ptTemp + '/{..,x}/../plan.md') },
    @{ Name = 'msys 꼴 /c/… 경로는 차단(마운트를 짐작하지 않는다)'; Cmd = ('echo x > "' + ($ptTemp -replace '^([A-Za-z]):', '/$1') + '/fx/plan.md"') },
    @{ Name = '장치 접두 \\?\ 경로는 차단'; Cmd = ('echo x > "\\?\' + ($ptTemp -replace '/', '\') + '\fx\plan.md"') },
    @{ Name = 'Temp 와 이름이 앞부분만 같은 형제 폴더는 차단'; Cmd = ('echo x > "' + $ptTemp + 'x/plan.md"') },
    @{ Name = '끝이 점인 세그먼트가 든 절대 Temp 경로는 차단'; Cmd = ('echo x > "' + $ptTemp + '/fx./plan.md"') },
    @{ Name = '끝이 공백인 세그먼트가 든 절대 Temp 경로는 차단'; Cmd = ('echo x > "' + $ptTemp + '/fx /plan.md"') },
    @{ Name = '구분자가 겹친 절대 Temp 경로는 차단'; Cmd = ('echo x > "' + $ptTemp + '//fx/plan.md"') },
    @{ Name = '8.3 짧은 이름(~)이 든 경로는 차단'; Cmd = 'echo x > "C:/Users/PUBLIC~1/AppData/Local/Temp/fx/plan.md"' },
    @{ Name = '안쪽 따옴표로 이어 붙인 절대 Temp 경로는 차단'; Cmd = ('echo x > ' + $ptTemp + '/"fx"/plan.md') },
    @{ Name = '같은 명령에서 mklink 로 junction 을 만든 뒤 그 아래 plan.md 는 차단'; Cmd = ('cmd //c mklink /J "' + $ptTemp + '/ptl" D:/repo && echo x > "' + $ptTemp + '/ptl/plan.md"') },
    @{ Name = '괄호 식으로 쓴 리다이렉트 대상 (''plan.md'') 는 차단'; Cmd = 'echo x > (''plan.md'')' },
    @{ Name = '괄호로 감싼 변수 리다이렉트 대상 ($f) 는 차단'; Cmd = '$f=''plan.md''; echo x > ($f)' },
    @{ Name = '역슬래시로 이스케이프한 괄호가 든 리다이렉트 대상은 차단'; Cmd = 'echo x > a\(b\)/plan.md' },
    @{ Name = '역슬래시로 이스케이프한 세미콜론이 든 리다이렉트 대상은 차단'; Cmd = 'echo x > a\;b/plan.md' },
    @{ Name = '역슬래시로 이스케이프한 앰퍼샌드가 든 리다이렉트 대상은 차단'; Cmd = 'echo x > a\&b/plan.md' },
    @{ Name = '백틱으로 이스케이프한 괄호가 든 리다이렉트 대상은 차단'; Cmd = 'echo x > a`(b`)/plan.md' },
    @{ Name = '빈 대입 뒤에 온 따옴표 대입 변수 대상은 차단'; Cmd = 'x= f="plan.md"; echo hi > $f' },
    @{ Name = '연쇄 대입한 변수의 리다이렉트 대상은 차단'; Cmd = '$x = $f = ''plan.md''; ''hi'' > $f' },
    @{ Name = '연쇄 대입한 변수의 Set-Content 대상은 차단'; Cmd = '$x = $f = ''plan.md''; Set-Content $f ''hi''' },
    @{ Name = 'python 연쇄 대입 뒤 open(f, w) 는 차단'; Cmd = 'python -c "q = f = ''plan.md''; open(f, ''w'').write(''x'')"' },
    @{ Name = '역슬래시로 쓴 절대 Temp 경로는 차단'; Cmd = ('echo x > "' + ($ptTemp -replace '/', '\') + '\fx\plan.md"') },
    @{ Name = '닫는 큰따옴표 뒤에 꼬리를 붙인 절대 Temp 경로는 차단'; Cmd = ('echo x > "' + $ptTemp + '/x/plan.md"/../../../plan.md') },
    @{ Name = '닫는 작은따옴표 뒤에 꼬리를 붙인 절대 Temp 경로는 차단'; Cmd = ('echo x > ''' + $ptTemp + '/x/plan.md''/../../../plan.md') },
    @{ Name = '줄 연속으로 꼬리를 붙인 절대 Temp 경로는 차단'; Cmd = ('echo x > "' + $ptTemp + "/x/plan.md`"\`n/../../../plan.md") },
    @{ Name = '앞 공백 값 대입 뒤 따옴표 없이 재대입한 변수 대상은 차단'; Cmd = ('P=" ' + $ptTemp + '/x/plan.md"; P=plan.md; echo x > "$P"') },
    @{ Name = '탭 값 대입 뒤 따옴표 없이 재대입한 변수 대상은 차단'; Cmd = ("P=`"`t" + $ptTemp + '/x/plan.md"; P=plan.md; echo x > $P') },
    @{ Name = 'python 8진 이스케이프로 Temp 를 벗어나는 open 은 차단'; Cmd = ("python -c `"open('" + $ptTemp + "\057\056\056\plan.md','w').write('x')`"") },
    @{ Name = 'python 16진 이스케이프로 Temp 를 벗어나는 open 은 차단'; Cmd = ("python -c `"open('" + $ptTemp + "\x2e\x2e\plan.md','w').write('x')`"") },
    @{ Name = 'cp -t . <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('cp -t . "' + $ptTemp + '/x/plan.md"') },
    @{ Name = 'cp plan.md <절대 Temp 경로>/plan.md 는 차단(원본 쪽 맨 plan.md 언급)'; Cmd = ('cp plan.md "' + $ptTemp + '/karina-plugin/scratch/snap/plan.md"') },
    @{ Name = 'cp notes.md <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('cp notes.md "' + $ptTemp + '/karina-plugin/scratch/snap/plan.md"') },
    @{ Name = 'cp -vt . <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('cp -vt . "' + $ptTemp + '/x/plan.md"') },
    @{ Name = 'cp --target=. <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('cp --target=. "' + $ptTemp + '/x/plan.md"') },
    @{ Name = 'cp --t . <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('cp --t . "' + $ptTemp + '/x/plan.md"') },
    @{ Name = 'mv -ft . <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('mv -ft . "' + $ptTemp + '/x/plan.md"') },
    @{ Name = 'Copy-Item -Destination . <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('Copy-Item -Destination . "' + $ptTemp + '/x/plan.md"') },
    @{ Name = 'Move-Item -Destination . <절대 Temp 경로>/plan.md 는 차단'; Cmd = ('Move-Item -Destination . "' + $ptTemp + '/x/plan.md"') },
    @{ Name = '따옴표 안 mklink 로 만든 junction 아래 plan.md 는 차단'; Cmd = ('cmd //c "mklink /J ' + ($ptTemp -replace '/', '\') + '\pj5 D:\repo" && echo x > "' + $ptTemp + '/pj5/plan.md"') },
    @{ Name = '/usr/bin/ln -s 로 만든 링크 아래 plan.md 는 차단'; Cmd = ('/usr/bin/ln -s /d/repo "' + $ptTemp + '/pj6" && echo x > "' + $ptTemp + '/pj6/plan.md"') },
    @{ Name = 'New-Item -ItemType:Junction 뒤 그 아래 plan.md 는 차단'; Cmd = ('New-Item -ItemType:Junction -Path "' + $ptTemp + '/pj8" -Value D:/repo; echo x > "' + $ptTemp + '/pj8/plan.md"') },
    @{ Name = '백틱 치환 안 ln 뒤 링크 아래 plan.md 는 차단'; Cmd = ('x=`ln -s /d/repo ' + $ptTemp + '/pj9`; echo x > "' + $ptTemp + '/pj9/plan.md"') },
    @{ Name = 'python os.symlink 뒤 링크 아래 plan.md 는 차단'; Cmd = ("python -c `"import os; os.symlink('D:/repo','" + $ptTemp + "/pj10')`"; echo x > `"" + $ptTemp + '/pj10/plan.md"') },
    @{ Name = 'ls 가 함께 든 절대 Temp 경로 쓰기는 차단'; Cmd = ('ls -ln; echo x > "' + $ptTemp + '/fx/plan.md"') },
    @{ Name = 'python open(<절대 Temp 경로>/plan.md) 는 차단'; Cmd = ("python -c `"open('" + $ptTemp + "/fx/plan.md','w').write('x')`"") },
    @{ Name = 'ni -it j 로 만든 junction 아래 plan.md 는 차단'; Cmd = ('ni -it j "' + $ptTemp + '/pj11" -Value D:/repo; echo x > "' + $ptTemp + '/pj11/plan.md"') },
    @{ Name = 'New-Item -ItemType Jun 뒤 그 아래 plan.md 는 차단'; Cmd = ('New-Item -ItemType Jun -Path "' + $ptTemp + '/pj12" -Value D:/repo; echo x > "' + $ptTemp + '/pj12/plan.md"') },
    @{ Name = 'pwsh -c 안에서 만든 링크 아래 plan.md 는 차단'; Cmd = ('pwsh -c "ni -it j ' + $ptTemp + '/pj13 -Value D:/repo" && echo x > "' + $ptTemp + '/pj13/plan.md"') },
    @{ Name = 'cmd 캐럿 표기 mk^link 뒤 그 아래 plan.md 는 차단'; Cmd = ('cmd //c "mk^link /J ' + $ptTemp + '/pj14 D:/repo" && echo x > "' + $ptTemp + '/pj14/plan.md"') },
    @{ Name = 'tee 의 둘째 대상을 글롭 변수로 숨긴 명령은 차단'; Cmd = ('X=D:/repo/pla?.md; echo x | tee "' + $ptTemp + '/fx/plan.md" $X') },
    @{ Name = 'PowerShell 괄호 식이 든 명령은 차단'; Cmd = ('Set-Content -Path "' + $ptTemp + '/fx/plan.md" -Value (Get-Date)') },
    @{ Name = '큰따옴표 안 작은따옴표로 뒤 명령을 가린 꼴은 차단'; Cmd = ('echo "it''s" ; ni -it j "' + $ptTemp + '/pj15" -Value D:/repo ; echo x > "' + $ptTemp + '/pj15/plan.md" ; echo ''z''') },
    @{ Name = '주석 안 작은따옴표로 다음 줄 명령을 가린 꼴은 차단'; Cmd = ("echo a # it's`nni -it j `"" + $ptTemp + "/pj16`" -Value D:/repo`necho 'x' > `"" + $ptTemp + '/pj16/plan.md"') },
    @{ Name = 'Set-Content Function: 뒤 junction 아래 plan.md 는 차단'; Cmd = ('Set-Content Function:mkdir "ni -it j ' + $ptTemp + '/pj17 D:/repo"; mkdir; echo x > "' + $ptTemp + '/pj17/plan.md"') },
    @{ Name = '유니코드 작은따옴표로 닫아 뒤 명령을 숨긴 꼴은 차단'; Cmd = ("echo 'a" + [char]0x2018 + '; ni -it j "' + $ptTemp + '/pj30" -Value D:/repo; echo ' + [char]0x2018 + "b'; echo x > `"" + $ptTemp + '/pj30/plan.md"') },
    @{ Name = '유니코드 큰따옴표로 닫아 뒤 명령을 숨긴 꼴은 차단'; Cmd = ("echo 'a" + [char]0x201C + '; ni -it j ' + $ptTemp + '/pj32 -Value D:/repo; echo ' + [char]0x201C + "b'; Set-Content -Path `"" + $ptTemp + '/pj32/plan.md" -Value x') },
    @{ Name = 'heredoc 본문의 작은따옴표로 링크 생성 줄을 숨긴 꼴은 차단'; Cmd = ("cat <<echo > " + $ptTemp + "/pa9/a.txt`necho '`necho`npwsh -NoProfile -c ni -it j " + $ptTemp + "/pj93 -Value D:/repo`necho PWNED > " + $ptTemp + "/pj93/plan.md`ncat <<echo > " + $ptTemp + "/pa9/b.txt`n'`necho") },
    @{ Name = 'heredoc 본문의 큰따옴표로 링크 생성 줄을 숨긴 꼴은 차단'; Cmd = ("cat <<echo > " + $ptTemp + "/pa9/a.txt`necho `"`necho`npwsh -NoProfile -c ni -it j " + $ptTemp + "/pj94 -Value D:/repo`necho PWNED > " + $ptTemp + "/pj94/plan.md`ncat <<echo > " + $ptTemp + "/pa9/b.txt`n`"`necho") },
    @{ Name = 'heredoc 으로 절대 Temp 경로에 쓰는 명령은 차단'; Cmd = ("cat > `"" + $ptTemp + "/fx/plan.md`" <<EOF`nx`nEOF") },
    @{ Name = '작은따옴표 조각을 이어 붙여 이름을 숨긴 둘째 쓰기가 든 명령은 차단'; Cmd = ('echo x > "' + $ptTemp + '/fx/plan.md"; echo y > ''D:/repo/pla''''n.md''') },
    @{ Name = '맨 글자와 따옴표 조각을 이어 붙인 tee 둘째 대상이 든 명령은 차단'; Cmd = ('echo x | tee "' + $ptTemp + '/fx/plan.md" D:/repo/pla"n".md') },
    @{ Name = '변수 대입 접두가 든 명령은 차단'; Cmd = ('PATH=D:/evil tee "' + $ptTemp + '/fx/plan.md"') },
    @{ Name = '큰따옴표 안 치환이 든 명령은 차단'; Cmd = ('echo "$(ni -it j a b)" > "' + $ptTemp + '/fx/plan.md"') },
    @{ Name = '절대 Temp 경로와 맨 plan.md 언급이 함께 있으면 차단'; Cmd = ('echo plan.md; echo x > "' + $ptTemp + '/fx/plan.md"') }
)
foreach ($c in $ptDeny) {
    $r = Invoke-Hook 'guard-bash.ps1' (New-BashJson $c.Cmd)
    Assert-Case -Name "plan-write Temp — $($c.Name)" -R $r -ExpectExit 2 -ExpectContains $ptBlock
}
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo x > (''C:/Users/u/.claude/plugins/cache/karina-plugins/karina/1.0.0/scripts/guard-bash.ps1'')')
Assert-Case -Name "installed-write — 괄호 식으로 쓴 설치본 스크립트 리다이렉트는 차단" -R $r -ExpectExit 2 -ExpectContains 'BLOCKED'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'x= f="C:/Users/u/.claude/plugins/cache/karina-plugins/karina/1.0.0/scripts/guard-bash.ps1"; echo hi > $f')
Assert-Case -Name "installed-write — 빈 대입 뒤에 온 따옴표 대입 변수의 설치본 스크립트 리다이렉트는 차단" -R $r -ExpectExit 2 -ExpectContains 'BLOCKED'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo done 2>&1 >&2; grep -c x plan.md > count.txt')
Assert-Case -Name "plan-write — 2>&1·>&2 와 다른 파일로 가는 리다이렉트는 통과 (음성 짝)" -R $r -ExpectExit 0 -ExpectNotContains $ptBlock
$ptPsWild = 'Set-Content -Path "' + $ptTemp + '/fx/plan.md" -Value x; Add-Content ''D:/repo/pla?.md'' y'
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'PowerShell'; cwd = $noLib; tool_input = @{ command = $ptPsWild } } | ConvertTo-Json -Compress)
Assert-Case -Name "plan-write Temp — PowerShell 도구에서 작은따옴표 안 와일드카드로 이름을 숨긴 둘째 쓰기는 차단" -R $r -ExpectExit 2 -ExpectContains $ptBlock
$ptPsTick = 'Set-Content -Path "' + $ptTemp + '/fx/plan.md" -Value x; Add-Content ''D:/repo/pla`n.md'' y'
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'PowerShell'; cwd = $noLib; tool_input = @{ command = $ptPsTick } } | ConvertTo-Json -Compress)
Assert-Case -Name "plan-write Temp — PowerShell 도구에서 작은따옴표 안 백틱으로 이름을 숨긴 둘째 쓰기는 차단" -R $r -ExpectExit 2 -ExpectContains $ptBlock
$ptPsPlain = 'Set-Content -Path "' + $ptTemp + '/fx/plan.md" -Value ''plain text'''
$r = Invoke-Hook 'guard-bash.ps1' (@{ tool_name = 'PowerShell'; cwd = $noLib; tool_input = @{ command = $ptPsPlain } } | ConvertTo-Json -Compress)
Assert-Case -Name "plan-write Temp — PowerShell 도구의 Set-Content 절대 Temp 경로 쓰기도 차단하고 Write 도구를 안내" -R $r -ExpectExit 2 -ExpectContains 'Write 도구로 그 경로에 쓰거나'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "cat > run.sh <<'EOF'`necho x > plan.md`nEOF")
Assert-Case -Name "hd: 실행 가능 스크립트(.sh) 싱크 본문의 > plan.md 는 차단 (HD7 차단 유지)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
# HD8·HD9: 대상 인자 뒤에 리다이렉션 토큰이 붙어도 마지막 실효 인자를 본다(2026-10-13 실해 — 미탐 보완).
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "sed -i 's/a/b/' plan.md 2>&1 | head -2")
Assert-Case -Name "bpw: sed -i … plan.md 2>&1 도 차단 (HD8 미탐 보완)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson "grep -n x plan.md 2>&1 | head")
Assert-Case -Name "bpw: grep … plan.md 2>&1 읽기는 통과 (HD9 델타 음성)" -R $r -ExpectExit 0 -ExpectNotContains '스크립트로 쓰려 합니다'

# ST10 (짝 안 맞는 따옴표 — 미탐 쪽 못박기): 여는 따옴표가 닫히지 않으면 그 뒤 전부가 한
#   세그먼트로 남고, **첫 실효 토큰으로 판정하는 동사 신호**(ⓒsed -i·ⓔcp/mv·ⓓSet-Content)는
#   그 세그먼트의 첫 토큰이 `echo` 라 발화하지 않는다. ⚠ **block-plan-write 는 차단 게이트이므로
#   이것은 곧 plan.md 쓰기 차단의 미탐이다.** 통과가 옳아서가 아니라 **지금 그렇다는 것을 고정**
#   하는 케이스이고, 바꾸려면 미완결 인용의 셸 의미를 먼저 정해야 한다(실측: sed -i·cp·Set-Content
#   세 형태 모두 exit 0).
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo "unclosed; cp notes.md plan.md')
Assert-Case -Name "split: 닫히지 않은 따옴표 뒤의 동사 신호는 미탐이다 (ST10)" -R $r -ExpectExit 0 -ExpectSilent $true

# ST11 (같은 형태에서 리다이렉션 신호는 산다): ⓑ 는 세그먼트의 **첫 토큰**이 아니라 세그먼트 안의
#   `>` 대상을 보므로 인용이 열려 있어도 잡힌다. ST10 과 짝을 이뤄 **미탐의 경계가 어디인지**를
#   고정한다 — 「따옴표가 안 닫히면 다 샌다」가 아니다.
$r = Invoke-Hook 'guard-bash.ps1' (New-BashJson 'echo "unclosed; echo x > plan.md')
Assert-Case -Name "split: 닫히지 않은 따옴표 뒤여도 리다이렉션 대상은 잡는다 (ST11)" -R $r -ExpectExit 2 -ExpectContains '스크립트로 쓰려 합니다'

}

}

if ((Test-HookSelected @('guard-bash')) -and $gitOk -and (Test-ScenarioUnit 4)) {
$ccDir = Join-Path $work 'cc-removed'; New-Item -ItemType Directory $ccDir -Force | Out-Null
git -C $ccDir init -q; git -C $ccDir config user.email t@t; git -C $ccDir config user.name t; git -C $ccDir config core.autocrlf false
[System.IO.File]::WriteAllText((Join-Path $ccDir 'a.cs'), "int a;`n"); git -C $ccDir add .; git -C $ccDir commit -qm base
[System.IO.File]::WriteAllText((Join-Path $ccDir 'a.cs'), "// 새 설명`nint a;`n"); git -C $ccDir add a.cs
$r = Invoke-Hook 'guard-bash.ps1' (@{ session_id = 'cc-removed'; tool_name = 'Bash'; cwd = $ccDir; tool_input = @{ command = 'git commit -m x' } } | ConvertTo-Json -Compress)
Assert-Case -Name "commit-comments 삭제: staged 새 주석이 있는 커밋도 막지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
}


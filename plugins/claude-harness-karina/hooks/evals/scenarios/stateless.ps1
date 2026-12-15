# scenarios/stateless.ps1 — 무상태 케이스 (hook-cases.json 구동 + 디스패처 전수 동등성) (dot-source 전용, 단독 실행 금지)
# 호출자(run-hook-evals.ps1)의 공용 헬퍼(Assert-Case·Invoke-Hook·New-WriteJson·New-CommitJson)와 공유 변수($work·$iso·$gitOk·$pw·$vdCache)를 그대로 쓴다.
# 파일명은 검증 대상 hook 기준이고, Invoke-Hook에 넘기는 문자열은 scripts/ 아래 hook 파일명이다.
# ==== 아래는 본체에서 원문 그대로 옮긴 구간 (순수 이동 — 재조립 등가 검사의 경계) ====
# =====================================================================
# 1) 무상태 케이스 (hook-cases.json)
# =====================================================================
Write-Host "== karina hook 골든 회귀 =="
if ($script:FilterSet) {
    Write-Host "⚠ 부분 실행 모드 (-Filter: $($script:FilterSet -join ', ')) — 중간 task 검증용, 최종 검증은 무인자 전체"
}
$cases = (Get-Content -LiteralPath $casesPath -Raw -Encoding UTF8 | ConvertFrom-Json).cases
# 샤드 필터 — 러너가 `stateless-<N>` 그룹으로 나눠 부르면 그중 자기 몫만 돈다.
#   나누는 이유는 이 그룹이 가장 커서 전체 wall-clock을 혼자 결정하기 때문이고,
#   나눠도 되는 이유는 무상태라 케이스 간 순서 의존이 없기 때문이다.
$shardIdx = if ($null -ne $script:ShardIndex) { [int]$script:ShardIndex } else { 0 }
$shardCnt = if ($script:ShardCount -and [int]$script:ShardCount -gt 0) { [int]$script:ShardCount } else { 1 }
$caseNo = -1
foreach ($c in $cases) {
    $caseNo++
    if (($caseNo % $shardCnt) -ne $shardIdx) { continue }
    # 무상태 케이스는 케이스 단위 필터: 개별 hook 선택 시 그 케이스, dispatch 에코는
    # "그 hook 선택 또는 guard-bash 선택" 시 실행(D10 — 에코만 따로 돌릴 수 있게).
    $hookBase = ($c.hook -replace '\.ps1$', '').ToLowerInvariant()
    $isDispatchEchoTarget = (-not [bool]$c.pending_fix) -and
        ($c.hook -eq 'guard-bash.ps1')
    $runIndividual = Test-HookSelected @($hookBase)
    $runDispatchEcho = $isDispatchEchoTarget -and (Test-HookSelected @($hookBase, 'guard-bash'))
    if (-not ($runIndividual -or $runDispatchEcho)) { continue }
    if (-not (Test-CaseSelected @("$($c.hook): $($c.name)", "dispatch=$($c.hook): $($c.name)"))) { continue }

    # tool_name 은 선택 필드 — 기본 Bash. PowerShell 도구 고유의 따옴표 규칙을 재는 케이스만 적는다(회차 44 T3).
    $toolName = if ($c.tool_name) { [string]$c.tool_name } else { 'Bash' }
    $json = @{ tool_name = $toolName; tool_input = @{ command = $c.command } } | ConvertTo-Json -Compress
    if ($runIndividual) {
        $r = Invoke-Hook $c.hook $json
        Assert-Case -Name "$($c.hook): $($c.name)" -R $r `
            -ExpectExit ([int]$c.expect_exit) `
            -ExpectContains ([string]$c.expect_contains) `
            -ExpectSilent ([bool]$c.expect_silent) `
            -ExpectNotContains ([string]$c.expect_not_contains) `
            -PendingFix ([bool]$c.pending_fix)
    }

    # [v1.99.0 T6] 디스패처 전수 동등성 — 3 hook의 stateless 케이스를 guard-bash.ps1에도
    #   같은 stdin으로 재공급해 개별 hook 경유와 일치하는지 실증(프로덕션 배선이 디스패처이므로
    #   대표 선별이 아닌 전수). block-destructive는 디스패처 무포함이라 제외.
    #   디스패처는 3 hook을 합산하므로 출력은 개별 hook의 상위집합이다 — 동등성 판정은
    #   ① exit code 일치(차단은 rtc만 유발, warn 2종은 항상 0이라 개별 exit와 동일) +
    #   ② 개별이 keyword를 요구하면 디스패처도 그 keyword 포함(상위집합). 개별 '무출력' 케이스는
    #   같은 명령이 다른 hook(예: 'git merge'가 warn-external)을 건드리면 디스패처 출력이 생기므로
    #   silent를 강제하지 않고 exit 0만 확인한다(그게 올바른 합산 동등성).
    #   pending_fix 케이스는 개별 hook 쪽에서만 판정(수정 전 red 실증용 — 디스패처 중복 불필요).
    #   `expect_not_contains`도 개별 전용이다 — 디스패처는 3 hook 합산이라 같은 문자열이
    #   다른 hook의 출력에서 정당하게 나올 수 있어, 상위집합에 「없어야 한다」를 걸면 오판한다.
    if ($runDispatchEcho) {
        $rd = Invoke-Hook 'guard-bash.ps1' $json
        Assert-Case -Name "dispatch=$($c.hook): $($c.name)" -R $rd `
            -ExpectExit ([int]$c.expect_exit) `
            -ExpectContains ([string]$c.expect_contains)
    }
}

# ---- [회차 44 T7] block-destructive 는 CLAUDE_HARNESS_QUICK 을 무시한다(끌 수 없음) — 계약을 케이스로 고정 ----
#   harness-conventions.md 「자격증명 취급」이 「우회 변수는 둘이며 서로 대체되지 않는다」고 적지만 재는 케이스가 없었다.
#   샤드마다 dot-source 되므로 0번 샤드에서만 돈다 — 아니면 같은 케이스가 샤드 수만큼 중복 집계된다.
if ((Test-HookSelected @('block-destructive')) -and ($shardIdx -eq 0)) {
    $savedQuickBd = $env:CLAUDE_HARNESS_QUICK
    try {
        $env:CLAUDE_HARNESS_QUICK = '1'
        $r = Invoke-Hook 'block-destructive.ps1' (@{ tool_name = 'Bash'; tool_input = @{ command = 'rm -rf /' } } | ConvertTo-Json -Compress)
        Assert-Case -Name "block-destructive.ps1: QUICK=1 이어도 rm -rf / 차단 (우회 변수 무시 계약, 회차 44 T7)" -R $r -ExpectExit 2 -ExpectContains '재귀 삭제 + 위험 루트 대상 감지'
    } finally { $env:CLAUDE_HARNESS_QUICK = $savedQuickBd }
}

if ((Test-HookSelected @('guard-bash')) -and ($shardIdx -eq 0)) {
    $caseItems = [System.Collections.Generic.List[object]]::new()
    $caseItems.Add(@{ ok = $true; line = '[PASS] guard-bash.ps1: 하나' })
    $caseItems.Add(@{ ok = $true; line = '[PASS] guard-bash.ps1: 둘' })
    $sel = Select-CaseResult -Items $caseItems -Case '^guard-bash\.ps1: 하나$'
    Assert-Case -Name "golden-runner: -Case 가 한 건만 고르면 집계가 1건을 센다 (해시테이블로 풀리지 않음)" -R @{ code = 0; out = "count=$($sel.Count)" } -ExpectExit 0 -ExpectContains 'count=1'
    $caseItems.Add(@{ ok = $false; line = '[FAIL] 그룹 stateless-1 — 완주하지 못했다' })
    $sel = Select-CaseResult -Items $caseItems -Case '없는 이름'
    Assert-Case -Name "golden-runner: -Case 가 아무것도 고르지 않아도 그룹 실패 줄은 남는다" -R @{ code = 0; out = "count=$($sel.Count) fail=$(@($sel | Where-Object { -not $_.ok }).Count)" } -ExpectExit 0 -ExpectContains 'count=1 fail=1'
    $sel = Select-CaseResult -Items $caseItems -Case ''
    Assert-Case -Name "golden-runner: -Case 가 없으면 집계를 거르지 않는다" -R @{ code = 0; out = "count=$($sel.Count)" } -ExpectExit 0 -ExpectContains 'count=3'
    $savedEvalCase = $EvalCase
    try {
        $EvalCase = '^guard-bash\.ps1: 하나$'
        Assert-Case -Name "golden-runner: Test-CaseSelected 는 이름이 맞는 무상태 케이스를 고른다" -R @{ code = 0; out = "sel=$(Test-CaseSelected @('guard-bash.ps1: 하나')) skip=$(Test-CaseSelected @('guard-bash.ps1: 둘', 'dispatch=guard-bash.ps1: 둘'))" } -ExpectExit 0 -ExpectContains 'sel=True skip=False'
    } finally { $EvalCase = $savedEvalCase }
}

if ((-not $script:FilterSet) -and ($shardIdx -eq 0)) {
    $driftOut = {
        param([hashtable]$Cost, [object[]]$Pairs)
        $d = Get-GroupCostDrift -CostSec $Cost -Measured @(for ($i = 0; $i -lt $Pairs.Count; $i += 2) { [pscustomobject]@{ Group = $Pairs[$i]; Sec = $Pairs[$i + 1] } })
        $g = @($d.Groups)
        @{ code = 0; out = ('drift={0} {1} overall={2}' -f $g.Count, (@($g | ForEach-Object { $_.Group }) -join ','), [int][bool]$d.Overall) }
    }
    $driftCost = @{ 'g-a' = 10; 'g-b' = 30; 'g-c' = 20 }
    Assert-Case -Name "golden-runner: 한 그룹만 비용표의 2배·15초를 넘게 벌어지면 그 그룹만 어긋남으로 낸다" -R (& $driftOut $driftCost @('g-a', 40, 'g-b', 31, 'g-c', 21)) -ExpectExit 0 -ExpectContains 'drift=1 g-a overall=0'
    Assert-Case -Name "golden-runner: 전 그룹이 같이 3배면 그룹별로는 내지 않고 전체 비율로 낸다" -R (& $driftOut $driftCost @('g-a', 30, 'g-b', 90, 'g-c', 60)) -ExpectExit 0 -ExpectContains 'drift=0  overall=1'
    Assert-Case -Name "golden-runner: 측정 그룹이 하나뿐이어도 비용표의 4배면 전체 비율로 낸다" -R (& $driftOut @{ 'g-a' = 10 } @('g-a', 40)) -ExpectExit 0 -ExpectContains 'drift=0  overall=1'
    $driftSmall = @{ 'big' = 73 }
    $driftSmallPairs = @('big', 200)
    1..6 | ForEach-Object { $driftSmall["s$_"] = 2; $driftSmallPairs += @("s$_", 5) }
    1..5 | ForEach-Object { $driftSmall["m$_"] = 30; $driftSmallPairs += @("m$_", 30) }
    Assert-Case -Name "golden-runner: 고정 오버헤드로 부푼 작은 그룹이 과반이어도 큰 그룹의 어긋남을 낸다" -R (& $driftOut $driftSmall $driftSmallPairs) -ExpectExit 0 -ExpectContains 'drift=1 big overall=0'
    $driftPair = @{ 'g-x' = 30; 'g-y' = 30 }
    Assert-Case -Name "golden-runner: 두 그룹이 3배 갈리면 느린 쪽 입력에서 둘 다 낸다" -R (& $driftOut $driftPair @('g-x', 30, 'g-y', 90)) -ExpectExit 0 -ExpectContains 'drift=2 g-x,g-y overall=0'
    Assert-Case -Name "golden-runner: 두 그룹이 3배 갈리면 빠른 쪽 입력에서도 둘 다 낸다 (짝수 대칭)" -R (& $driftOut $driftPair @('g-x', 10, 'g-y', 30)) -ExpectExit 0 -ExpectContains 'drift=2 g-x,g-y overall=0'
    Assert-Case -Name "golden-runner: 실측이 전부 0 이면 판정할 정보가 없어 아무것도 내지 않는다" -R (& $driftOut $driftCost @('g-a', 0, 'g-b', 0, 'g-c', 0)) -ExpectExit 0 -ExpectContains 'drift=0  overall=0'
    $driftMajor = @{}
    1..5 | ForEach-Object { $driftMajor["q$_"] = 30 }
    Assert-Case -Name "golden-runner: 과반이 같이 3배면 전체 비율로 낸다 — 그룹별 줄은 맞는 소수 쪽을 가리킨다" -R (& $driftOut $driftMajor @('q1', 90, 'q2', 90, 'q3', 90, 'q4', 30, 'q5', 30)) -ExpectExit 0 -ExpectContains 'drift=2 q4,q5 overall=1'
}

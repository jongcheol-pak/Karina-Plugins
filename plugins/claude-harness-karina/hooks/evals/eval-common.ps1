# eval-common.ps1 — 골든 러너 공용 격리 구성 + 헬퍼 (dot-source 전용, 단독 실행 금지)
#
# 무엇을: `run-hook-evals.ps1`(코디네이터)과 `run-scenario.ps1`(자식)이 **같은 정의를 공유**하도록
#   격리 환경 구성·공용 헬퍼·공유 픽스처를 한 곳에 모았다. v1.159.0 병렬화 전에는 이 내용이
#   run-hook-evals.ps1 본체에 있었고, 자식 프로세스를 도입하면서 복제하지 않고 추출했다 —
#   두 벌이 되면 갈리고, 갈린 쪽이 어느 케이스를 다르게 판정하는지 아무도 모른다.
#
# 호출자가 dot-source 전에 설정할 수 있는 입력(전부 선택):
#   $EvalFilter      [string[]] 부분 실행 필터(hook 기본명). 미설정이면 전체 실행.
#   $EvalOutJson     [string]   케이스 판정을 JSON 라인으로 append할 경로. 설정 시 증분 기록이 켜진다.
#   $EvalHomeSuffix  [string]   격리 홈·작업 폴더 이름의 접미. 병렬 자식이 서로 다른 값을 줘야 한다.
#   $EvalSkipFilterWarning [bool] 호출자가 필터 이름 경고를 이미 냈으면 $true. 순차 경로처럼
#                                코디네이터와 이 파일이 한 프로세스일 때 중복 출력을 막는다.
#
# 판정 출력은 이 파일이 하지 않는다 — 호출자가 $results를 받아 출력한다(종전 동작 보존).
#
# 정리는 호출자 책임이다 — 이 파일은 $EvalIso·$EvalWork를 만들고 경로를 노출하며,
#   지우는 시점은 호출자가 정한다(자식은 자기 것만, 코디네이터는 자기 것만).

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch {}

$evalsDir   = $PSScriptRoot
$pluginRoot = Split-Path (Split-Path $evalsDir -Parent) -Parent   # 하니스 루트(플러그인 루트)
$scriptsDir = Join-Path $pluginRoot 'scripts'
$casesPath  = Join-Path $evalsDir 'hook-cases.json'

# ---- 실제 홈 보관 (테스트는 USERPROFILE을 격리 홈으로 바꾸므로 종료 시 원복용) ----
$realHome = if ([string]::IsNullOrEmpty($env:USERPROFILE)) { $HOME } else { $env:USERPROFILE }

# ---- 세션 환경 오염 차단 ----
# CLAUDE_HARNESS_ALLOW_SECRET=1 세션에서 전체 실행하면 warn-commit-secrets의 차단 기대 케이스가
# 우회 완화되어 **거짓 FAIL 4건**이 난다(2026-07-23 실측 401/405). 자식 프로세스는 이 변수를
# 상속하므로 병렬화로 상속 경로가 넓어졌다 — 여기서 한 번 지워 모든 경로를 닫는다.
$env:CLAUDE_HARNESS_ALLOW_SECRET = $null

$env:CLAUDE_HARNESS_NO_PROC_CLEANUP = '1'

$env:KARINA_HOOK_SLOW_MS = [string][long][TimeSpan]::FromDays(1).TotalMilliseconds

# 실행마다 만드는 폴더는 `<베이스>\karina-hook-evals\run\<접미>` 아래로 모은다 — 최상위에 평면으로
# 흩어지면 중단된 실행의 잔여물이 사용자 눈에 그대로 쌓인다(2026-08-20 실측 80개·9.7MB).
# 경로 계산·정리 규칙의 정본은 `eval-paths.ps1`이며 코디네이터도 같은 파일을 읽는다.
. (Join-Path $evalsDir 'eval-paths.ps1')
$EvalRunTemp = Join-Path (Join-Path (Get-EvalRoot -Base 'Temp') $script:EvalParentName) 'run'
$EvalRunWork = Join-Path (Join-Path (Get-EvalRoot -Base 'Work') $script:EvalParentName) 'run'

$suffix = if ($EvalHomeSuffix) { $EvalHomeSuffix } else { [guid]::NewGuid().ToString('N').Substring(0, 8) }
$EvalIso = Join-Path $EvalRunTemp ("karina-hook-evals-" + $suffix)
$EvalWork = Join-Path $EvalRunWork ("karina-hook-evals-" + $suffix)
New-Item -ItemType Directory -Path $EvalIso -Force | Out-Null
New-Item -ItemType Directory -Path $EvalWork -Force | Out-Null
$evalTempRoot = [System.IO.Path]::GetTempPath().TrimEnd('\', '/') -replace '/', '\'
if ((($EvalWork -replace '/', '\') + '\').StartsWith($evalTempRoot + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "시나리오 프로젝트(`$EvalWork)가 시스템 임시 폴더 아래입니다 — guard-write 가 임시 폴더 하위를 통과시켜 차단 시나리오가 무력화됩니다: $EvalWork"
}
$env:USERPROFILE = $EvalIso        # 자식 hook 프로세스가 이 격리 홈의 .claude를 보게 함(.state 마커 등)
$env:CLAUDE_PROJECT_DIR = $null
Set-Location $EvalWork             # 중립 cwd — hook의 (Get-Location) 폴백이 레포 plan.md를 줍지 않게

# 시나리오가 직접 참조하는 이름(추출 전과 동일하게 유지 — 시나리오 파일들을 수정하지 않기 위함)
$iso  = $EvalIso
$work = $EvalWork

$results = New-Object System.Collections.Generic.List[object]

# ---- -Filter 정규화 + 섹션 선택 헬퍼 ----
# 섹션 태그 원칙: 각 시나리오 섹션은 자기가 실행하는 hook 전부를 태그로 갖고, 필터에 하나라도
# 걸리면 섹션 전체를 실행한다(소량 초과 실행 허용 — 케이스 단위 정밀 필터보다 구조 단순 우선).
# 이름 목록·정규화 규칙의 정본은 `filter-spec.ps1` — 복제하면 정규화가 갈릴 때 코디네이터의
# `-Resume` 스코프 키와 실제 게이트가 어긋난다(서로 다른 필터가 같은 스코프로 매핑되는 경로).
. (Join-Path $evalsDir 'filter-spec.ps1')

$script:FilterSet = Get-NormalizedFilter -Filter $EvalFilter
# 호출자가 이미 같은 경고를 냈으면($EvalSkipFilterWarning) 건너뛴다 — 순차 경로는 코디네이터와
# 이 파일이 한 프로세스에 있어 그러지 않으면 경고가 2회 나온다. 신호가 없으면 종전대로 낸다
# (`run-scenario.ps1` 단독 실행처럼 코디네이터를 거치지 않는 경로에서는 이것이 유일한 안내다).
if ($script:FilterSet -and -not $EvalSkipFilterWarning) { Write-UnknownFilterWarning -NormalizedFilter $script:FilterSet }

function Test-HookSelected {
    # $Hooks: 이 케이스/섹션이 실행하는 hook 기본명 목록. 필터 미지정이면 항상 실행.
    param([string[]]$Hooks)
    if (-not $script:FilterSet) { return $true }
    foreach ($h in $Hooks) {
        if ($script:FilterSet -contains $h.ToLowerInvariant()) { return $true }
    }
    return $false
}

function Test-CaseSelected {
    param([string[]]$Names)
    if (-not $EvalCase) { return $true }
    foreach ($n in $Names) { if ($n -match $EvalCase) { return $true } }
    return $false
}

function Test-ScenarioUnit {
    param([int]$Unit)
    $count = if ($script:ShardCount -and [int]$script:ShardCount -gt 1) { [int]$script:ShardCount } else { 1 }
    if ($count -eq 1) { return $true }
    $index = if ($null -ne $script:ShardIndex) { [int]$script:ShardIndex } else { 0 }
    return (($Unit % $count) -eq $index)
}

$gitOk = $null -ne (Get-Command git -ErrorAction SilentlyContinue)   # §4·§7·§9 게이트
$pw = Join-Path $work 'pwproj'; New-Item -ItemType Directory $pw -Force | Out-Null   # §6·§7 후속·Pre.cs 픽스처
$vdCache = Join-Path $iso '.claude/plugins/cache/karina-plugins/karina/1.0.0/scripts'      # §10 개조 차단·§11(d) 경로

function New-WriteJson([string]$cwd, [string]$file, [string]$tool = 'Write', [hashtable]$extra = @{}, [hashtable]$top = @{}) {
    # §2 require-plan·§2b guard-harness·§6 post-write 등 다수 섹션 공용
    # $top: tool_input이 아니라 stdin JSON 최상위에 병합할 필드 (예: transcript_path — AGENTS 게이트)
    $ti = @{ file_path = $file; content = 'class A {}' } + $extra
    return ((@{ tool_name = $tool; cwd = $cwd; tool_input = $ti } + $top) | ConvertTo-Json -Compress)
}

function New-CommitJson([string]$cwd, [string]$msg) {
    # §8 rtc·§8b dispatch 동등성 공용
    return (@{ tool_name = 'Bash'; cwd = $cwd; tool_input = @{ command = "git commit -m `"$msg`"" } } | ConvertTo-Json -Compress)
}

function Invoke-HookSlowGit([string]$InputJson, [hashtable]$ExtraEnv = @{}, [int]$LimitMs = 2000) {
    $slowDir = Join-Path $work 'slow-git'
    $slowLog = Join-Path $slowDir 'calls.log'
    if (-not (Test-Path -LiteralPath (Join-Path $slowDir 'git.cmd'))) {
        New-Item -ItemType Directory $slowDir -Force | Out-Null
        [System.IO.File]::WriteAllText((Join-Path $slowDir 'git.cmd'), "@echo x>>`"$slowLog`"`r`n@ping -n 60 127.0.0.1 >nul`r`n@exit /b 0`r`n")
    }
    [System.IO.File]::WriteAllText($slowLog, '')
    $saved = @{ PATH = $env:PATH; KARINA_COMMIT_GIT_TIMEOUT_MS = $env:KARINA_COMMIT_GIT_TIMEOUT_MS }
    foreach ($k in $ExtraEnv.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k) }
    try {
        $env:PATH = $slowDir + [System.IO.Path]::PathSeparator + $env:PATH
        if ($LimitMs -gt 0) { $env:KARINA_COMMIT_GIT_TIMEOUT_MS = [string]$LimitMs } else { $env:KARINA_COMMIT_GIT_TIMEOUT_MS = $null }
        foreach ($k in $ExtraEnv.Keys) { [Environment]::SetEnvironmentVariable($k, [string]$ExtraEnv[$k]) }
        $r = Invoke-Hook 'guard-bash.ps1' $InputJson -Process
        $calls = @([System.IO.File]::ReadAllLines($slowLog) | Where-Object { $_ }).Count
        $waited = $calls -gt 0 -and ([DateTime]::UtcNow - [System.IO.File]::GetLastWriteTimeUtc($slowLog)).TotalSeconds -ge 58
        $r.out = [string]$r.out + "`nwaited=$waited gitcalls=$calls"
        return $r
    } finally {
        foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k]) }
    }
}

function New-TranscriptLine {
    # transcript JSONL 한 줄을 만든다(§4 폴백·게이트 픽스처 공용).
    # 왜 헬퍼인가: 값을 문자열 이어붙이기로 끼우면 따옴표·백슬래시가 든 텍스트에서 JSON이
    #   조용히 깨진다 — 깨진 픽스처는 hook이 파싱에 실패해도 그냥 미차단으로 통과하므로
    #   그 케이스가 무엇을 검증하는지 알 수 없게 된다. 이스케이프를 ConvertTo-Json에 맡긴다.
    # [ordered]와 -Depth 10은 장식이 아니다: 일반 해시테이블은 키 순서가 보장되지 않고 기본
    #   Depth 2는 중첩 content[{type,text}]를 잘라내, 둘 중 하나만 빠져도 기존 리터럴과의
    #   문자열 동일성이 깨진다(전환 등가성의 성립 조건).
    # isMeta·tool_use 형태는 인자로 받지 않는다 — 이번에 전환한 3곳이 쓰지 않아서다.
    #   그 형태의 픽스처를 전환할 때 파라미터를 함께 추가한다.
    param(
        [ValidateSet('user', 'assistant')][string]$Type,
        [string]$Text
    )
    # 두 형태를 변수 하나로 합치지 않는다: 배열을 변수에 담아 넘기면 단일 요소가 언랩되어
    #   content가 `[{...}]`가 아니라 `{...}`로 직렬화된다(실측). hook은 @()로 감싸 읽어서
    #   골든은 green이지만 기존 리터럴과의 문자열 동일성은 그 자리에서 깨진다.
    if ($Type -eq 'assistant') {
        $entry = [ordered]@{ type = 'assistant'; message = [ordered]@{ content = @([ordered]@{ type = 'text'; text = $Text }) } }
    } else {
        $entry = [ordered]@{ type = 'user'; message = [ordered]@{ content = $Text } }
    }
    return ($entry | ConvertTo-Json -Compress -Depth 10)
}

function Assert-EvalParentAlive {
    # 코디네이터가 살아 있는지 본다 — 죽었으면 throw 해서 호출측의 `finally`(격리 홈 원복 +
    #   임시 폴더 정리)를 태운다. `exit`를 쓰지 않는 이유가 그것이다.
    # `$script:EvalParentProc`는 `run-scenario.ps1`이 `-ParentPid`를 받았을 때만 채운다 —
    #   비어 있으면 직접 실행이라 감시할 부모가 없다(무조건 통과).
    if ($null -eq $script:EvalParentProc) { return }
    if ($script:EvalParentProc.HasExited) {
        throw "코디네이터(PID $($script:EvalParentProc.Id))가 종료됐다 — 고아로 남지 않도록 중단한다"
    }
}

function Invoke-Hook {
    param([string]$ScriptName, [string]$InputJson, [switch]$Process, [string[]]$Arguments = @(), [switch]$SplitStreams)
    Assert-EvalParentAlive
    $path = if ([System.IO.Path]::IsPathRooted($ScriptName)) { $ScriptName } else { Join-Path $scriptsDir $ScriptName }
    if ($Process -or -not $IsWindows) { return Invoke-HookProcess $path $InputJson $Arguments $SplitStreams }
    return Invoke-HookInProcess $path $InputJson $Arguments $SplitStreams
}

function Invoke-HookProcess([string]$Path, [string]$InputJson, [string[]]$Arguments = @(), [bool]$SplitStreams = $false) {
    if (-not $script:hookOutEncFixed) {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
        $script:hookOutEncFixed = $true
    }
    if (-not $SplitStreams) {
        $out = $InputJson | pwsh -NoProfile -ExecutionPolicy Bypass -File $Path @Arguments 2>&1
        return @{ code = $LASTEXITCODE; out = (($out | Out-String)).Trim() }
    }
    $errFile = [System.IO.Path]::GetTempFileName()
    try {
        $out = $InputJson | pwsh -NoProfile -ExecutionPolicy Bypass -File $Path @Arguments 2> $errFile
        $code = $LASTEXITCODE
        $err = [System.IO.File]::ReadAllText($errFile, [System.Text.Encoding]::UTF8)
    } finally {
        [System.IO.File]::Delete($errFile)
    }
    return @{ code = $code; out = (($out | Out-String)).Trim(); err = $err.Trim() }
}

$script:HookRunspace = $null
$script:HookRunspaceHome = $null
$script:HookInvokeScript = @'
param($HookPath, $Location, $HookArgs)
Set-Location -LiteralPath $Location
$global:LASTEXITCODE = 0
$hookNamed = @{}
$hookPositional = @()
foreach ($a in @($HookArgs)) { if ($a -match '^-(\w+)$') { $hookNamed[$Matches[1]] = $true } else { $hookPositional += $a } }
try { & $HookPath @hookNamed @hookPositional *>&1 | Out-String } catch { $_ | Out-String; $global:LASTEXITCODE = 1 }
[int]$global:LASTEXITCODE
'@

function Get-EvalHookRunspace {
    if ($script:HookRunspace -and $script:HookRunspaceHome -eq $env:USERPROFILE) { return $script:HookRunspace }
    Close-EvalHookRunspace
    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $script:HookRunspace = $rs
    $script:HookRunspaceHome = $env:USERPROFILE
    return $rs
}

function Close-EvalHookRunspace {
    if ($null -eq $script:HookRunspace) { return }
    $script:HookRunspace.Dispose()
    $script:HookRunspace = $null
    $script:HookRunspaceHome = $null
}

function Restore-EvalEnvironment([System.Collections.IDictionary]$Snapshot) {
    foreach ($e in [Environment]::GetEnvironmentVariables().GetEnumerator()) {
        if (-not $Snapshot.Contains($e.Key)) { [Environment]::SetEnvironmentVariable($e.Key, $null) }
    }
    foreach ($e in $Snapshot.GetEnumerator()) {
        if ([Environment]::GetEnvironmentVariable($e.Key) -cne $e.Value) { [Environment]::SetEnvironmentVariable($e.Key, $e.Value) }
    }
}

function Invoke-HookInProcess([string]$Path, [string]$InputJson, [string[]]$Arguments = @(), [bool]$SplitStreams = $false) {
    # hook 의 `[Console]::InputEncoding` setter 는 `Console.In` 을 OS 표준입력 핸들에서 다시 만들어
    #   `[Console]::SetIn` 으로 넣은 입력을 버린다(.NET 동작). 그래서 표준입력 핸들 자체를 바꾼다.
    if (-not ('KarinaEval.StdHandle' -as [type])) {
        Add-Type -Namespace KarinaEval -Name StdHandle -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError = true)] public static extern IntPtr GetStdHandle(int nStdHandle);
[DllImport("kernel32.dll", SetLastError = true)] public static extern bool SetStdHandle(int nStdHandle, IntPtr hHandle);
'@
    }
    $stdInput = -10
    $rs = Get-EvalHookRunspace
    $location = (Get-Location).ProviderPath
    $envSnapshot = [Environment]::GetEnvironmentVariables()
    $cwdSnapshot = [Environment]::CurrentDirectory
    $outSnapshot = [Console]::Out
    $errSnapshot = [Console]::Error
    $inEncSnapshot = [Console]::InputEncoding
    $outEncSnapshot = [Console]::OutputEncoding
    $stdinSnapshot = [KarinaEval.StdHandle]::GetStdHandle($stdInput)

    $bytes = [System.Text.UTF8Encoding]::new($false).GetBytes([string]$InputJson)
    $server = [System.IO.Pipes.AnonymousPipeServerStream]::new([System.IO.Pipes.PipeDirection]::Out, [System.IO.HandleInheritability]::None, $bytes.Length + 4096)
    $client = [System.IO.Pipes.AnonymousPipeClientStream]::new([System.IO.Pipes.PipeDirection]::In, $server.ClientSafePipeHandle)
    $server.Write($bytes, 0, $bytes.Length)
    $server.Dispose()

    $captured = [System.Text.StringBuilder]::new()
    $writer = [System.IO.StringWriter]::new($captured)
    $errCaptured = [System.Text.StringBuilder]::new()
    $errWriter = if ($SplitStreams) { [System.IO.StringWriter]::new($errCaptured) } else { $writer }
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    $res = @()
    try {
        [Console]::SetOut($writer)
        [Console]::SetError($errWriter)
        $null = [KarinaEval.StdHandle]::SetStdHandle($stdInput, $client.SafePipeHandle.DangerousGetHandle())
        [Environment]::CurrentDirectory = $location
        $null = $ps.AddScript($script:HookInvokeScript).AddArgument($Path).AddArgument($location).AddArgument([string[]]$Arguments)
        $res = @($ps.Invoke())
    } finally {
        $null = [KarinaEval.StdHandle]::SetStdHandle($stdInput, $stdinSnapshot)
        [Console]::SetOut($outSnapshot)
        [Console]::SetError($errSnapshot)
        try { [Console]::InputEncoding = $inEncSnapshot } catch {}
        try { [Console]::OutputEncoding = $outEncSnapshot } catch {}
        [Environment]::CurrentDirectory = $cwdSnapshot
        Restore-EvalEnvironment $envSnapshot
        $ps.Dispose()
        $client.Dispose()
        $writer.Dispose()
        $errWriter.Dispose()
    }
    $code = 1
    $pipelineText = ''
    if ($res.Count -gt 0 -and $res[-1] -is [int]) {
        $code = $res[-1]
        $pipelineText = ($res | Select-Object -SkipLast 1 | ForEach-Object { [string]$_ }) -join ''
    }
    if ($SplitStreams) { return @{ code = $code; out = ($captured.ToString() + $pipelineText).Trim(); err = $errCaptured.ToString().Trim() } }
    return @{ code = $code; out = ($captured.ToString() + $pipelineText).Trim() }
}

function Assert-Case {
    param(
        [string]$Name, [hashtable]$R,
        [int]$ExpectExit = 0, [string]$ExpectContains = '', [bool]$ExpectSilent = $false,
        [string]$ExpectNotContains = '', [bool]$PendingFix = $false
    )
    $green = ($R.code -eq $ExpectExit)
    if ($green -and $ExpectContains) { $green = ($R.out -match [regex]::Escape($ExpectContains)) }
    # ExpectContains와 대칭 — 지정 시 해당 문자열이 출력에 '없어야' green (기본값 ''이면 미발동, 기존 호출 무영향)
    if ($green -and $ExpectNotContains) { $green = -not ($R.out -match [regex]::Escape($ExpectNotContains)) }
    if ($green -and $ExpectSilent)   { $green = [string]::IsNullOrWhiteSpace($R.out) }

    if ($PendingFix) {
        if ($green) {
            Add-EvalResult $false "[FAIL] $Name — pending_fix인데 이미 green(마킹 제거 필요: stale)" $Name
        } else {
            Add-EvalResult $true "[PENDING] $Name — red 기대대로 (수정 task 완료 시 마킹 제거)" $Name
        }
        return
    }
    if ($green) {
        Add-EvalResult $true "[PASS] $Name" $Name
    } else {
        $detail = "exit $($R.code) (기대 $ExpectExit)"
        if ($ExpectContains) { $detail += ", 기대 키워드 '$ExpectContains'" }
        if ($ExpectNotContains) { $detail += ", 미포함 기대 '$ExpectNotContains'" }
        if ($ExpectSilent)   { $detail += ", 무출력 기대" }
        $head = ($R.out -split "`r?`n" | Select-Object -First 2) -join ' / '
        Add-EvalResult $false "[FAIL] $Name — $detail | 출력: $head" $Name
    }
}

function Add-EvalResult {
    # 판정 1건을 누적하고, $EvalOutJson이 설정돼 있으면 **즉시 파일에 append**한다.
    # 증분 기록이 필요한 이유: 종전 러너는 결과를 메모리에만 모아 맨 끝에 일괄 출력했고,
    #   30분대 실행이 중단·kill되면 그때까지의 판정이 통째로 사라져 재실행이 곧 전량 재소요였다
    #   (백그라운드 kill로 프로세스가 동반 사망한 것이 2회 관측됐다).
    # **화면 출력은 하지 않는다** — 종전 러너가 판정을 메모리에 모아 맨 끝에 일괄 출력하는 동작을
    #   그대로 보존한다(`docs/golden-runner.md` 「코디네이터가 취합 전에 죽으면」의 "코디네이터가 판정을 끝에 일괄 출력"이
    #   이 동작을 전제한다). 출력 시점을 바꾸면 순차·병렬 등가 대조에서 형식이 어긋난다.
    #   그 일괄 출력은 기본으로 [PASS] 줄을 생략하므로 등가 대조는 `-Full` 출력으로 한다
    #   (`run-hook-evals.ps1` 「-Full 계약」).
    param([bool]$Ok, [string]$Line, [string]$Name)
    $script:results.Add(@{ ok = $Ok; line = $Line })
    if ($EvalOutJson) {
        # 판정 문자열(line)을 그대로 싣는다 — 코디네이터가 종전과 같은 화면 출력을 재현할 수 있어야 한다.
        $rec = [ordered]@{ ok = $Ok; line = $Line; name = $Name; scenario = $script:EvalCurrentScenario }
        Add-Content -LiteralPath $EvalOutJson -Value ($rec | ConvertTo-Json -Compress) -Encoding utf8NoBOM
    }
}

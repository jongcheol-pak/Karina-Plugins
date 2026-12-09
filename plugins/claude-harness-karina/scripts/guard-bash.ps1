# guard-bash.ps1 — PreToolUse hook: Bash/PowerShell 도구 호출 시 15종 검사를 한 프로세스에서 수행 — 근거는 `rules/bash-guard-rationale.md` §1

$script:GbEntryAt = [DateTime]::Now

# 공용 헬퍼 New-HookResult·Remove-HeredocBodyForJudge 는 여기 둔다 — 근거는 `rules/bash-guard-rationale.md` §2
function New-HookResult {
    param([bool]$Block = $false, [string[]]$Stderr = @(), [string]$Context = $null)
    return @{ Block = $Block; Stderr = $Stderr; Context = $Context }
}

# heredoc 블록 정규식 — 아래 함수들과 커밋 판정 라이브러리의 스트립이 공유한다.
$script:HeredocBlockRx = '(?m)^(?<line>[^\r\n]*<<-?\s*(?<q>["'']?)(?<tag>\w+)\k<q>[^\r\n]*)\r?\n(?<body>[\s\S]*?)\r?\n[ \t]*\k<tag>[ \t]*(?=\r?\n|$)'
# heredoc 본문 전량 스트립 (커밋 판정 전용) — 근거는 `rules/commit-secrets-rationale.md` §3a
function Remove-HeredocBodyForJudge([string]$s) {
    if ([string]::IsNullOrEmpty($s)) { return $s }
    if (-not $script:HeredocBlockRx) { return $s }
    return [regex]::Replace($s, $script:HeredocBlockRx, { param($m) $m.Groups['line'].Value })
}
# heredoc 데이터-싱크 본문 스트립 — 근거는 `rules/bash-guard-rationale.md` §16
function Remove-HeredocDataSink([string]$s) {
    if ([string]::IsNullOrEmpty($s)) { return $s }
    return [regex]::Replace($s, $script:HeredocBlockRx, {
        param($m)
        $line = $m.Groups['line'].Value
        $segs = @(Split-TopLevel $line $script:IsPsTool)
        $target = $null
        if (@($segs | Where-Object { $_ -match '<<' })[0] -match '(?i)^\s*(cat|tee)\b') {
            if ($segs[-1] -match '(?i)^\s*cat\b.*>\s*(\S+)') { $target = $Matches[1] }
            elseif ($segs[-1] -match '(?i)^\s*tee\b(?:\s+-\S+)*\s+(\S+)') { $target = $Matches[1] }
        }
        $isDataSink = $target -and ($target.Trim('"', "'") -notmatch '(?i)\.(sh|bash|py|ps1|psm1|js|rb|pl|cmd|bat)$')
        if ($isDataSink) { $line } else { $m.Value }
    })
}
# 데이터 명령 세그먼트의 따옴표 문자열 스트립 — 근거는 `rules/bash-guard-rationale.md` §17
function Remove-DataQuotes([string[]]$segs, [string]$src, $ops) {
    $qRx = '"(?:[^"\\]|\\.)*"|''[^'']*'''
    $pos = @(); $p = 0
    foreach ($s in $segs) { $a = $src.IndexOf($s, $p); if ($a -lt 0) { $a = $p }; $pos += $a; $p = $a + $s.Length }
    for ($i = 0; $i -lt $segs.Count; $i++) {
        if (-not $ops.dataCommandRx -or $segs[$i] -notmatch $ops.dataCommandRx) { continue }
        $bare = $segs[$i] -replace $qRx, ''
        if (@([regex]::Matches($bare, '(?:(?<![0-9&>])|\b1)>>?\s*(\S*)') | Where-Object { $_.Groups[1].Value -notmatch '^(/dev/null|\$null|NUL)$' }).Count) { continue }
        if ($src.Substring($pos[$i] + $segs[$i].Length) -match '^\s*&(?!&)') { continue }
        $ok = $true; $j = $i
        while ($ok -and $j + 1 -lt $segs.Count -and $src.Substring($pos[$j] + $segs[$j].Length) -match '^\s*\|(?!\|)') {
            $j++; $ok = $segs[$j] -match $ops.dataReceiverRx
        }
        if ($ok) { $segs[$i] = [regex]::Replace($segs[$i], $qRx, { param($m) if ($m.Value -match '\$\(|`') { $m.Value } else { '""' } }) }
    }
    return $segs
}
# 최상위 구분자 분리(따옴표 인식) — 근거는 `rules/bash-guard-rationale.md` §11
function Split-TopLevel([string]$s, [bool]$PsQuoting = $false) {
    $parts = New-Object System.Collections.Generic.List[string]
    $cur = ''
    $q = $null
    $chars = $s.ToCharArray()
    for ($i = 0; $i -lt $chars.Length; $i++) {
        $ch = $chars[$i]
        if ($q -eq "'") {
            $cur += $ch
            if ($ch -eq "'") { $q = $null }
        } elseif ($q -eq '"') {
            $esc = if ($PsQuoting) { '`' } else { '\' }
            if ($ch -eq $esc -and $i + 1 -lt $chars.Length) {
                $cur += $ch; $cur += $chars[$i + 1]; $i++
            } else {
                $cur += $ch
                if ($ch -eq '"') { $q = $null }
            }
        } else {
            if ((-not $PsQuoting) -and $ch -eq '\' -and $i + 1 -lt $chars.Length) {
                $cur += $ch; $cur += $chars[$i + 1]; $i++
            } elseif ($ch -eq '"' -or $ch -eq "'") {
                $q = $ch; $cur += $ch
            } elseif ($ch -eq ';' -or $ch -eq '|' -or $ch -eq '&' -or $ch -eq "`n" -or $ch -eq "`r") {
                $parts.Add($cur); $cur = ''
            } else {
                $cur += $ch
            }
        }
    }
    $parts.Add($cur)
    return $parts
}

# 분해·스트립 결과 캐시 — 근거는 `rules/bash-guard-rationale.md` §11
$script:TopLevelCache = [System.Collections.Generic.Dictionary[string, string[]]]::new([System.StringComparer]::Ordinal)
$script:SinkStripCache = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
function Get-TopLevelSegments([string]$s) {
    $key = [string][int]$script:IsPsTool + '|' + $s
    $hit = $null
    if (-not $script:TopLevelCache.TryGetValue($key, [ref]$hit)) {
        $hit = [string[]]@(Split-TopLevel $s $script:IsPsTool)
        $script:TopLevelCache[$key] = $hit
    }
    return $hit
}
function Get-HeredocSinkStripped([string]$s) {
    if ([string]::IsNullOrEmpty($s)) { return $s }
    $key = [string][int]$script:IsPsTool + '|' + $s
    $hit = $null
    if (-not $script:SinkStripCache.TryGetValue($key, [ref]$hit)) {
        $hit = Remove-HeredocDataSink $s
        $script:SinkStripCache[$key] = $hit
    }
    return $hit
}

# 셸 접두어를 벗긴 토큰 배열 — 근거는 `rules/bash-guard-rationale.md` §12
function Get-EffectiveTokens([string]$seg) {
    $tk = @(($seg -split '\s+') | Where-Object { $_ })
    $i = 0
    while ($i -lt $tk.Count -and ($tk[$i] -match '^(?i)(sudo|time|nohup|env)$' -or $tk[$i] -match '^[A-Za-z_]\w*=')) { $i++ }
    if ($i -ge $tk.Count) { return @() }
    return @($tk[$i..($tk.Count - 1)])
}

# warn-global-find: 루트 전역 탐색 경고 — 근거는 `rules/bash-guard-rationale.md` §3
function Invoke-WarnGlobalFind {
    param($data)
    $cmd = $data.tool_input.command
    if ([string]::IsNullOrWhiteSpace($cmd)) { return New-HookResult }

    $hits = New-Object System.Collections.Generic.List[string]
    foreach ($seg in Get-TopLevelSegments (Get-HeredocSinkStripped $cmd)) {
        $tokens = Get-EffectiveTokens $seg
        if ($tokens.Count -eq 0) { continue }

        if ($tokens[0] -notmatch '(?i)^(.*[\/])?find(\.exe)?$') { continue }

        $start = $null
        for ($j = 1; $j -lt $tokens.Count; $j++) {
            if ($tokens[$j].StartsWith('-')) { continue }
            $start = $tokens[$j].Trim('"', "'")
            break
        }
        if ([string]::IsNullOrWhiteSpace($start)) { continue }

        # 탐색 시작점의 대상 범위 — 근거는 `rules/bash-guard-rationale.md` §4
        if ($start -match '^(/|~/?|\$HOME/?|/[a-zA-Z]/?|[a-zA-Z]:[\/]?)$') { $hits.Add($start) }
    }

    if ($hits.Count -eq 0) { return New-HookResult }
    $where = (($hits | Select-Object -Unique) -join ', ')
    $msg = "[GLOBAL FIND WARNING] 루트 전역 탐색 감지 (시작점: $where) — 이 명령은 Bash 도구 시한 안에 끝나지 않고, 시한을 넘기면 백그라운드로 넘어가 끝날 때까지 CPU를 먹습니다. 세션이 먼저 끝나면 find가 고아로 남을 수 있고, 커널에 갇히면 재부팅 전까지 안 죽습니다."
    $ctx = "루트 전역 탐색($where)은 Bash 도구 시한 안에 끝나지 않아 백그라운드에서 오래 돌고, 세션이 먼저 끝나면 회수 불가능한 고아 프로세스를 남길 수 있습니다. 탐색 시작점을 좁히거나(예: ~/.cargo/registry), 프로젝트 안을 찾는 것이라면 Glob 도구를 쓰세요."
    return New-HookResult -Stderr @($msg) -Context $ctx
}

# bash-backslash: Windows Bash 도구가 명령의 역슬래시 둘을 하나로 줄이는 자리 — heredoc 본문·python -c 인자는 차단, 그 밖은 경고 — 근거는 `rules/bash-guard-rationale.md` §21
$script:BackslashAgentHow = '  - Write·PowerShell 도구가 없는 서브에이전트면 경로는 / 로 쓰고, python 안의 역슬래시 글자는 chr(92) 로 만드세요(heredoc·python -c 안에서도 그대로 돕니다).'
function Invoke-BashBackslash {
    param($data)
    if ($script:IsPsTool -or $env:OS -ne 'Windows_NT') { return New-HookResult }
    $cmd = [string]$data.tool_input.command
    if ($cmd.IndexOf('\\') -lt 0) { return New-HookResult }

    $blockAt = New-Object System.Collections.Generic.List[string]
    $where = New-Object System.Collections.Generic.List[string]
    foreach ($hm in [regex]::Matches($cmd, $script:HeredocBlockRx)) {
        if ($hm.Groups['body'].Value.Contains('\\')) { $blockAt.Add('heredoc 본문'); break }
    }
    $rest = Remove-HeredocBodyForJudge $cmd
    foreach ($pc in [regex]::Matches($rest, '(?i)(?:^|[\s;&|(])(?:python3?|py)(?:\.exe)?(?:\s+-[A-Za-z]+)*?\s+-c\s+(''[^'']*''|"(?:[^"\\]|\\.)*")')) {
        $arg = $pc.Groups[1].Value
        if (($arg.StartsWith("'") -and $arg.Contains('\\')) -or ($arg.StartsWith('"') -and $arg.Contains('\\\\'))) { $blockAt.Add('python -c 인자'); break }
    }
    if ($blockAt.Count -gt 0) {
        $at = $blockAt -join ' · '
        $commitHow = if ($cmd -match '(?i)\bgit\b[^\r\n;|&]*\bcommit\b') { @('  - 커밋 본문이면 Write 도구로 메시지 파일을 만들어 git commit -F <파일> 로 넘기거나 PowerShell 도구로 보내세요.') } else { @() }
        $agentHow = if ($data.agent_id) { @($script:BackslashAgentHow) } else { @() }
        return New-HookResult -Block $true -Stderr (@(
            "[HARNESS] BLOCKED: 역슬래시 둘이 bash 에 하나로 넘어갑니다 — $at",
            "  - Windows 의 Bash 도구는 명령을 bash 에 넘기기 전에 역슬래시 둘을 하나로 줄입니다 — 따옴표 heredoc 안에서도 줄어, Python 의 'C:\\' 같은 문자열은 닫는 따옴표를 잃고 \\n 은 실제 줄바꿈이 됩니다.",
            '  - 역슬래시가 든 스크립트는 Write 도구로 파일을 만들어 python <파일> 로 실행하거나, PowerShell 도구로 보내세요(PowerShell 도구는 그대로 넘깁니다).') + $agentHow + $commitHow + @(
            '  - 같은 명령을 다시 내도 통과하지 않습니다.'))
    }
    $inPlace = $false
    try {
        foreach ($seg in ($rest -split '&&|\|\||[;|\r\n]')) {
            $bare = $seg -replace '''[^'']*''', "''" -replace '"(?:[^"\\]|\\.)*"', '""'
            if ($bare -notmatch '(?:^|[\s(])(?:sed|perl)(?:\.exe)?\s' -or $bare -notmatch '\s(?:-[A-Za-z]*i\S*|--in-place\S*)(?=\s|$)') { continue }
            foreach ($sq in [regex]::Matches($seg, '''[^'']*''')) {
                if ($sq.Value.Contains('\\')) { $inPlace = $true; break }
            }
            if ($inPlace) { break }
        }
    } catch { $inPlace = $false }
    if ($inPlace) {
        return New-HookResult -Block $true -Stderr @(
            '[HARNESS] BLOCKED: 역슬래시 둘이 bash 에 하나로 넘어갑니다 — 쓰기형 sed·perl(-i)의 작은따옴표 문자열',
            "  - Windows 의 Bash 도구가 역슬래시 둘을 하나로 줄여, 's/\\r\\n/…/' 같은 치환이 의도와 다른 패턴으로 돌아 조용히 적용되지 않거나 다른 곳을 고칩니다.",
            '  - 치환은 PowerShell 도구(-replace)나 Edit 도구로 하세요(PowerShell 도구는 그대로 넘깁니다).',
            '  - 같은 명령을 다시 내도 통과하지 않습니다.')
    }
    foreach ($sq in [regex]::Matches($rest, '''[^'']*''')) {
        if ($sq.Value.Contains('\\')) { $where.Add('작은따옴표 문자열'); break }
    }
    foreach ($dq in [regex]::Matches($rest, '"(?:[^"\\]|\\.)*"')) {
        if ($dq.Value.Contains('\\\\')) { $where.Add('큰따옴표 문자열(역슬래시 넷 이상)'); break }
    }
    if ($where.Count -eq 0) { return New-HookResult }

    $at = $where -join ' · '
    $msg = "[BASH BACKSLASH WARNING] Windows 의 Bash 도구는 명령을 bash 에 넘기기 전에 역슬래시 둘을 하나로 줄입니다 — 작은따옴표·따옴표 heredoc 안에서도 줄어, Python 의 'C:\\' 같은 문자열은 닫는 따옴표를 잃습니다(위치: $at)."
    $ctx = "이 명령의 $at 에 든 역슬래시 둘은 bash 에 하나로 넘어갑니다. 역슬래시가 든 스크립트는 Write 도구로 파일을 만들어 python <파일> 로 실행하거나, PowerShell 도구로 보내세요(PowerShell 도구는 그대로 넘깁니다)."
    if ($data.agent_id) { $ctx += ' ' + $script:BackslashAgentHow.Trim(' ', '-') }
    return New-HookResult -Stderr @($msg) -Context $ctx
}

# warn-dangerous-assignment: 위험 경로를 담은 변수를 삭제 명령에 쓰는 형태 경고 — 근거는 `rules/bash-guard-rationale.md` §5
function Invoke-WarnDangerousAssignment {
    param($data)
    $cmd = $data.tool_input.command
    if ([string]::IsNullOrWhiteSpace($cmd)) { return New-HookResult }

    # 위험값: 루트·홈 최상위·드라이브 루트. — 근거는 `rules/bash-guard-rationale.md` §6
    $dangerRx = '^(/|~/?|\$HOME/?|/[a-zA-Z]/?|[a-zA-Z]:[\\/]?)$'
    $deleteRx = '(?i)^(.*[\\/])?(rm|rmdir|unlink|shred|del|erase|rd|remove-item|ri)(\.exe)?$'

    $assigned = @{}
    $hits = New-Object System.Collections.Generic.List[string]
    foreach ($seg in Get-TopLevelSegments (Get-HeredocSinkStripped $cmd)) {
        $t = $seg.Trim()
        if ([string]::IsNullOrWhiteSpace($t)) { continue }

        $decl = $t -replace '^(?i)(export|declare|local|typeset)\s+', ''
        $asg = [regex]::Match($decl, '^\$?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(\S*)$')
        if ($asg.Success) {
            $assigned[$asg.Groups[1].Value] = $asg.Groups[2].Value.Trim('"', "'")
            continue
        }

        $tokens = Get-EffectiveTokens $t
        if ($tokens.Count -eq 0 -or $tokens[0] -notmatch $deleteRx) { continue }

        for ($j = 1; $j -lt $tokens.Count; $j++) {
            foreach ($m in [regex]::Matches($tokens[$j], '\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?')) {
                $name = $m.Groups[1].Value
                if (-not $assigned.ContainsKey($name)) { continue }
                if ($assigned[$name] -match $dangerRx) {
                    $pair = '$' + $name + ' = ' + $assigned[$name]
                    if (-not $hits.Contains($pair)) { $hits.Add($pair) }
                }
            }
        }
    }

    if ($hits.Count -eq 0) { return New-HookResult }
    $where = ($hits -join ', ')
    $msg = "[DANGEROUS ASSIGNMENT WARNING] 삭제 명령의 대상이 같은 줄에서 루트·홈 경로로 대입된 변수입니다 ($where) — 변수를 한 번 거치면 block-destructive의 정규식 차단을 통과하므로(의도된 미탐) 이 명령은 차단되지 않습니다."
    $ctx = "삭제 대상 변수($where)가 루트·홈·드라이브 루트를 가리킵니다. 실행하면 그 아래 전체가 지워질 수 있고 차단 hook은 이 형태를 잡지 못합니다 — 대입값이 의도한 것인지 확인하고, 아니면 대상 경로를 좁히세요."
    return New-HookResult -Stderr @($msg) -Context $ctx
}

# 셸 쓰기 구문의 대상 인자를 $IsTarget 으로 판정해 걸린 구문 이름을 모은다 — 근거는 `rules/bash-guard-rationale.md` §23
function Get-ShellWriteHits {
    param([string]$cmd, [scriptblock]$IsTarget)
    $assigned = @{}
    foreach ($m in [regex]::Matches($cmd, '(?:^|[\s;&|("''])\s*\$?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*[''"]([^''"]*)[''"]')) {
        $assigned[$m.Groups[1].Value] = $m.Groups[2].Value
    }
    function Test-PlanTarget([string]$arg) {
        if ([string]::IsNullOrWhiteSpace($arg)) { return $false }
        $a = $arg.Trim().Trim('"', "'", '(', ')', ',')
        if ($a -match '^\$?\{?([A-Za-z_][A-Za-z0-9_]*)\}?$' -and $assigned.ContainsKey($Matches[1])) {
            $a = $assigned[$Matches[1]]
        }
        return [bool](& $IsTarget $a)
    }

    $hits = New-Object System.Collections.Generic.List[string]

    foreach ($m in [regex]::Matches($cmd, '(?i)\bopen\s*\(\s*([^,()]+?)\s*,\s*[''"]([rwaxb+]+)[''"]')) {
        if ($m.Groups[2].Value -match '[wa]' -and (Test-PlanTarget $m.Groups[1].Value)) { $hits.Add('open(w)') }
    }
    foreach ($m in [regex]::Matches($cmd, '(?i)\bPath\s*\(\s*([^()]+?)\s*\)\s*\.\s*(write_text|write_bytes|open)\s*\(\s*(?:mode\s*=\s*)?(?:[''"]([rwaxb+]+)[''"])?')) {
        $isWrite = ($m.Groups[2].Value -ne 'open') -or ($m.Groups[3].Value -match '[wa]')
        if ($isWrite -and (Test-PlanTarget $m.Groups[1].Value)) { $hits.Add('pathlib') }
    }
    $stripped = Get-HeredocSinkStripped $cmd
    foreach ($m in [regex]::Matches($stripped, '>>?\s*("[^"]*"|''[^'']*''|\S+)')) {
        if (Test-PlanTarget $m.Groups[1].Value) { $hits.Add('>') }
    }
    foreach ($m in [regex]::Matches($cmd, '(?i)\[(?:System\.)?IO\.File\]::(WriteAll\w+|AppendAllText)\s*\(\s*([^,()]+)')) {
        if (Test-PlanTarget $m.Groups[2].Value) { $hits.Add('[System.IO.File]') }
    }
    foreach ($seg in Get-TopLevelSegments $stripped) {
        $tk = Get-EffectiveTokens $seg
        if ($tk.Count -eq 0) { continue }
        $verb = ($tk[0] -replace '^.*[\\/]', '') -replace '(?i)\.exe$', ''
        $rest = if ($tk.Count -gt 1) { @($tk[1..($tk.Count - 1)] | Where-Object { $_ -notmatch '^\d*[<>]' }) } else { @() }
        if ($verb -match '^(?i)(cp|mv|copy-item|move-item|rename-item)$') {
            if (Test-PlanTarget (@($rest) | Select-Object -Last 1)) { $hits.Add('cp/mv') }
        } elseif ($verb -match '^(?i)sed$') {
            if (($seg -match '(?i)(\s-[a-z]*i\b|--in-place)') -and (Test-PlanTarget (@($rest) | Select-Object -Last 1))) { $hits.Add('sed -i') }
        } elseif ($verb -match '^(?i)(set-content|add-content|out-file|tee)$') {
            $t = $null
            for ($j = 0; $j -lt $rest.Count - 1; $j++) {
                if ($rest[$j] -match '^(?i)-(Path|LiteralPath|FilePath|Destination)$') { $t = $rest[$j + 1]; break }
            }
            if (-not $t) { $t = @($rest | Where-Object { $_ -notmatch '^-' }) | Select-Object -First 1 }
            if (Test-PlanTarget $t) { $hits.Add($verb) }
        }
    }
    return , $hits
}

# block-plan-write: plan.md 를 대상으로 하는 쓰기 명령 차단 — 근거는 `rules/bash-guard-rationale.md` §10
function Invoke-BlockPlanWrite {
    param($data)
    $cmd = $data.tool_input.command
    if ([string]::IsNullOrWhiteSpace($cmd)) { return New-HookResult }
    $hits = Get-ShellWriteHits $cmd { param($a) $a -match '(^|[\\/])plan\.md$' }
    if ($hits.Count -eq 0) { return New-HookResult }
    $where = (($hits | Select-Object -Unique) -join ', ')
    return New-HookResult -Block $true -Stderr @(
        "[HARNESS] BLOCKED: plan.md 를 스크립트로 쓰려 합니다.",
        "감지된 쓰기 구문: $where.",
        "gitignore 라 잘못 쓰면 복구할 수 없습니다 — 전체 교체는 Write, 부분 수정은 Edit 도구로 하세요(`plan/SKILL.md` 「Step 5」). 읽기는 막지 않습니다.",
        '임시 폴더의 픽스처 plan.md 도 셸 명령으로는 쓸 수 없습니다(명령만 보고는 실제로 어디에 쓰는지 확인할 수 없습니다) — Write 도구로 그 경로에 쓰거나, 쓰는 코드를 Write 도구로 만든 스크립트 파일 안에 두고 그 파일을 실행하세요.'
    ) -Context "plan.md 쓰기가 차단됐습니다($where). Write·Edit 도구를 쓰세요 — 그 둘은 파일 상태를 추적해 잘림을 막습니다."
}

# block-installed-write: 설치본 hook 자산을 대상으로 하는 셸 쓰기 차단 — 근거는 `rules/bash-guard-rationale.md` §23
$installedWtRx = '(?i)^.*/\.claude/worktrees/[^/]+'
$installedAssetRx = '(?i)/\.claude/.*/(hooks\.json|scripts/rules/[^/]+\.json|scripts/[^/]+\.ps1)$'
function Test-InstalledAssetPath([string]$a) {
    $n = '/' + ($a -replace '\\', '/')
    return (($n -replace $installedWtRx, '') -match $installedAssetRx)
}
function Invoke-BlockInstalledAssetWrite {
    param($data)
    $cmd = $data.tool_input.command
    if ([string]::IsNullOrWhiteSpace($cmd)) { return New-HookResult }
    $hits = Get-ShellWriteHits $cmd { param($a) Test-InstalledAssetPath $a }
    if ($hits.Count -eq 0) { return New-HookResult }
    $where = (($hits | Select-Object -Unique) -join ', ')
    return New-HookResult -Block $true -Stderr @(
        "[HARNESS] BLOCKED: 설치본 하니스 hook 자산을 셸로 쓰려 합니다.",
        "감지된 쓰기 구문: $where. 대상: .claude/ 아래 scripts/*.ps1 · scripts/rules/*.json · hooks.json.",
        "설치본을 고치면 그 hook 의 차단이 조용히 바뀝니다 — 하니스 수정은 개발 레포(경로에 .claude 없음)에서 plan 게이트를 거쳐 진행하세요. 읽기는 막지 않습니다."
    ) -Context "설치본 하니스 hook 자산 쓰기가 차단됐습니다($where). 개발 레포의 원본을 고치세요."
}

# ---- warn-external-ops ----
function Invoke-WarnExternalOps {
    param($data)
    $cmd = $data.tool_input.command
    if ([string]::IsNullOrWhiteSpace($cmd)) { return New-HookResult }

    # 메시지성 값 스트립 — 그 값 속 push/merge/tag 텍스트가 실제 경고를 삼키지 않게(값만 제거, 플래그 토큰 보존). — 근거는 `rules/bash-guard-rationale.md` §7
    $scanCmd = $cmd
    if ($scanCmd -match '(?i)(^|\s)git(\s|$)') {
        $scanCmd = $scanCmd -replace '(?i)(^|\s)(-[a-z]*m|--message)(=|\s+)("[^"]*"|''[^'']*''|\S+)', ' '
    }
    if ($scanCmd -match '(?i)(^|\s)gh(\s|$)') {
        $scanCmd = $scanCmd -replace '(?i)(^|\s)(--notes|--body)(=|\s+)("[^"]*"|''[^'']*''|\S+)', ' '
    }

    # 판정 데이터·문면 외부화와 로드 실패 격리 — 근거는 `rules/bash-guard-rationale.md` §13
    try {
        $ops = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'rules/external-ops.json') -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
    } catch {
        [Console]::Error.WriteLine('[guard-bash] rules/external-ops.json 로드 실패 — 외부·비가역 작업 경고 미수행(fail-open). 나머지 검사는 계속 동작합니다.')
        return New-HookResult
    }

    $src = [regex]::Replace((Get-HeredocSinkStripped $scanCmd), $script:HeredocBlockRx, {
        param($m)
        if ($m.Groups['line'].Value -match '(?i)(^|[\s;&|(])(python3?|py|node|ruby|perl)(\.exe)?(\s+[^\s<]+)*\s*<<') { $m.Groups['line'].Value } else { $m.Value }
    })
    $segments = Remove-DataQuotes (Get-TopLevelSegments $src) $src $ops
    $hits = New-Object System.Collections.Generic.List[string]
    $hitsLocal = New-Object System.Collections.Generic.List[string]
    $hitContext = $false; $hitAlways = $false
    foreach ($seg in $segments) {
        if ([string]::IsNullOrWhiteSpace($seg)) { continue }
        $segIsQuery = $seg -match '--dry-run|(^|\s)--help(\s|$)'
        foreach ($op in $ops.externalOps) {
            if ($seg -match $op.rx) {
                if ($segIsQuery) { continue }
                if (-not $hits.Contains($op.label)) { $hits.Add($op.label) }
                if ($op.approval -eq 'context') { $hitContext = $true } else { $hitAlways = $true }
            }
        }
        foreach ($op in $ops.localOps) {
            if ($seg -match $op.rx -and -not $hitsLocal.Contains($op.label)) { $hitsLocal.Add($op.label) }
        }
    }

    if ($hitContext -and -not $hitAlways) {
        $roundDir = if ($data.cwd) { [string]$data.cwd } else { (Get-Location).Path }
        $sid = [string]$data.session_id
        $userHome = if ([string]::IsNullOrEmpty($env:USERPROFILE)) { $HOME } else { $env:USERPROFILE }
        $running = (-not [string]::IsNullOrWhiteSpace($sid)) -and (Test-Path -LiteralPath (Join-Path $userHome ('.claude/.state/loop-continue/' + ($sid -replace '[^A-Za-z0-9._-]', '_') + '.active')))
        if (-not $running -and (Test-Path function:Test-ActivePlanRound) -and (Test-Path function:Find-RoundPlan)) {
            $running = Test-ActivePlanRound (Find-RoundPlan -StartDir $roundDir)
        }
        if ($running) { $hits.Clear(); $hitContext = $false }
    }
    if ($hits.Count -eq 0 -and $hitsLocal.Count -eq 0) { return New-HookResult }

    $lines = @()
    $t = $ops.messages
    if ($hits.Count -gt 0) {
        $lines += $t.externalHead
        foreach ($h in $hits) { $lines += "  - $h" }
    }
    if ($hitsLocal.Count -gt 0) {
        $lines += $t.localHead
        foreach ($h in $hitsLocal) { $lines += "  - $h" }
    }
    $lines += ""
    if ($hitContext) { $lines += $t.contextBody }
    if ($hitAlways) { $lines += $t.alwaysBody }
    if ($hitsLocal.Count -gt 0) { $lines += $t.localBody }
    $lines += $t.footer
    $msg = ($lines -join "`n")
    return New-HookResult -Block $false -Stderr @($msg) -Context $msg
}

function Get-VerifyAppSkill([string]$Dir) {
    $agents = $null
    $cur = $Dir
    while ($cur -and (Test-Path -LiteralPath $cur -PathType Container)) {
        $cand = Join-Path $cur 'AGENTS.md'
        if (Test-Path -LiteralPath $cand -PathType Leaf) { $agents = $cand; break }
        if (Test-Path -LiteralPath (Join-Path $cur '.git')) { break }
        $parent = [System.IO.Path]::GetDirectoryName($cur.TrimEnd('\', '/'))
        if (-not $parent -or $parent -eq $cur) { break }
        $cur = $parent
    }
    if (-not $agents) { return $null }
    foreach ($l in @(Get-Content -LiteralPath $agents -Encoding UTF8 -ErrorAction SilentlyContinue)) {
        $vm = [regex]::Match([string]$l, '^- \*\*Verify \(앱 조작\)\*\*:\s*(.*)$')
        if (-not $vm.Success) { continue }
        $verify = $vm.Groups[1].Value.Trim()
        if (-not $verify -or $verify -match '^\W*없음') { return $null }
        return $verify
    }
    return $null
}

# warn-reference-cat: 스킬 참조 문서·SKILL.md 통째 읽기 경고 — 근거는 `rules/bash-guard-rationale.md` §26
function Invoke-WarnReferenceCat {
    param($data)
    $cmd = [string]$data.tool_input.command
    if ($cmd -notmatch '(?i)(SKILL|references[\\/][^\s"'']+)\.md') { return New-HookResult }
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($piece in ((Get-HeredocSinkStripped $cmd) -split '&&|\|\||;|\r?\n')) {
        if ($piece -match '\|') { continue }
        $toks = @([regex]::Matches(($piece -replace '^[\s(&]+', ''), '"[^"]*"|''[^'']*''|\S+') | ForEach-Object { $_.Value.Trim('"', "'") })
        if ($toks.Count -lt 2 -or $toks[0] -notmatch '^(?i)(cat|gc|get-content)$') { continue }
        if ($toks[0] -notmatch '^(?i)cat$' -and @($toks | Where-Object { $_ -match '^(?i)-(TotalCount|Head|Tail|First|Last)$' }).Count -gt 0) { continue }
        foreach ($t in $toks[1..($toks.Count - 1)]) {
            $n = $t -replace '\\', '/'
            if ($n -match '(?i)(^|/)skills/[^/]+/(references/[^/]+|SKILL)\.md$') { $names.Add([System.IO.Path]::GetFileName($n)) }
        }
    }
    if ($names.Count -eq 0) { return New-HookResult }
    $msg = (@(
        "[REFERENCE CAT WARNING] 스킬 문서를 셸로 통째 읽습니다($($names -join ' · ')) — 출력이 크면 파일로 빠져 같은 내용을 Read 로 다시 읽게 됩니다.",
        "  - Read 도구로 읽고, 목차가 있는 문서는 grep -n '^## ' 로 줄 번호를 얻어 필요한 절만 offset·limit 으로 읽으세요.",
        "  - 이 경고는 차단이 아닙니다."
    ) -join "`n")
    return New-HookResult -Block $false -Stderr @($msg) -Context $msg
}

# warn-screen-verifier: implement 루프 중 메인의 Verify 스킬 직접 실행 경고 — 근거는 `rules/bash-guard-rationale.md` §25
function Invoke-WarnScreenVerifier {
    param($data)
    if ($data.agent_id) { return New-HookResult }
    $cmd = [string]$data.tool_input.command
    if ($cmd -notmatch '(?i)skills[\\/]') { return New-HookResult }
    $sid = [string]$data.session_id
    if ([string]::IsNullOrWhiteSpace($sid)) { return New-HookResult }
    $userHome = if ([string]::IsNullOrEmpty($env:USERPROFILE)) { $HOME } else { $env:USERPROFILE }
    $marker = Join-Path $userHome ('.claude/.state/loop-continue/' + ($sid -replace '[^A-Za-z0-9._-]', '_') + '.active')
    if (-not (Test-Path -LiteralPath $marker)) { return New-HookResult }
    $cwd = if ($data.cwd) { [string]$data.cwd } else { (Get-Location).Path }
    $verify = Get-VerifyAppSkill $cwd
    if (-not $verify) { return New-HookResult }
    $sm = [regex]::Match(($verify -replace '\\', '/'), 'skills/[^/\s`"'']+')
    if (-not $sm.Success) { return New-HookResult }
    $key = $sm.Value.ToLower() + '/'
    $hits = New-Object System.Collections.Generic.List[string]
    $vars = @{}
    foreach ($seg in Get-TopLevelSegments (Get-HeredocSinkStripped $cmd)) {
        $toks = @([regex]::Matches(($seg -replace '^[\s(&]+', ''), '"[^"]*"|''[^'']*''|\S+') | ForEach-Object { $_.Value })
        $i = 0
        while ($i -lt $toks.Count -and $toks[$i] -match '^([A-Za-z_]\w*)=(.*)$') { $vars[$Matches[1]] = $Matches[2].Trim('"', "'"); $i++ }
        if ($i -ge $toks.Count) { continue }
        $toks = @($toks | ForEach-Object { $_.Trim('"', "'") })
        $cands = if ($toks[$i] -match '^(?i)(pwsh|powershell|bash|sh|python3?|py|node|cmd)(\.exe)?$') { @($toks[($i + 1)..($toks.Count - 1)]) } else { @($toks[$i]) }
        foreach ($c in $cands) {
            $c = [regex]::Replace($c, '\$\{?([A-Za-z_]\w*)\}?', { param($m) if ($vars.ContainsKey($m.Groups[1].Value)) { $vars[$m.Groups[1].Value] } else { $m.Value } })
            $n = ($c -replace '\\', '/').ToLower()
            if ($n.Contains($key) -and $n -match '\.(ps1|sh|py|cmd|bat|js)$') { $hits.Add([System.IO.Path]::GetFileNameWithoutExtension($n)) }
        }
    }
    if (-not $hits.Count) { return New-HookResult }
    $seen = Join-Path $userHome ('.claude/.state/screen-verifier-warn/' + ($sid -replace '[^A-Za-z0-9._-]', '_'))
    if (Test-Path -LiteralPath $seen) {
        $lifecycleOnly = -not @($hits | Where-Object { $_ -notin @('launch', 'doctor', 'cleanup') }).Count
        if ($lifecycleOnly -and $cmd -notmatch '(?i)\b(computer|shot)\b') { return New-HookResult }
        $msg = '[SCREEN VERIFIER WARNING] (이 세션 반복 — 전문은 첫 경고) 검증 스킬 스크립트 직접 실행 — karina:screen-verifier 에 맡깁니다'
        return New-HookResult -Block $false -Stderr @($msg) -Context $msg
    }
    try {
        New-Item -ItemType Directory -Path (Split-Path -Parent $seen) -Force | Out-Null
        [System.IO.File]::WriteAllText($seen, '')
    } catch {}
    $msg = (@(
        "[SCREEN VERIFIER WARNING] implement 루프 중 메인 세션이 Verify (앱 조작) 검증 스킬 스크립트를 직접 실행합니다 — task 루프의 화면 조작은 karina:screen-verifier 에 맡깁니다(implement 스킬 references/screen-scenarios.md 「화면 시나리오 실행」).",
        "  - 메인이 직접 띄우면 앱 출력·스크린샷이 이 세션 컨텍스트에 쌓이고, 판정이 통과 조건과 대조되지 않습니다.",
        "  - 시한 초과로 screen-verifier 를 쓸 수 없거나 디버깅 재현이면 그대로 진행하세요. 화면 조작 없이 CLI 실기용으로 앱을 띄우고 내리는 기동·점검·정리 스크립트도 그대로 진행하세요(같은 세션에서 그것만 든 호출은 다시 알리지 않습니다). 이 경고는 차단이 아닙니다."
    ) -join "`n")
    return New-HookResult -Block $false -Stderr @($msg) -Context $msg
}

# warn-base-worktree: 화면 기준선 worktree 경고 — 근거는 `rules/bash-guard-rationale.md` §24
function Invoke-WarnBaseWorktree {
    param($data)
    $cmd = [string]$data.tool_input.command
    if ($cmd -notmatch '(?i)\bworktree\s+add\b') { return New-HookResult }
    $cwd = if ($data.cwd) { [string]$data.cwd } else { (Get-Location).Path }
    $here = $cwd
    foreach ($seg in Get-TopLevelSegments (Get-HeredocSinkStripped $cmd)) {
        $toks = @([regex]::Matches(($seg -replace '^[\s(&]+', ''), '"[^"]*"|''[^'']*''|\S+') | ForEach-Object { $_.Value })
        $i = 0
        while ($i -lt $toks.Count -and $toks[$i] -match '^[A-Za-z_]\w*=') { $i++ }
        if ($i -ge $toks.Count) { continue }
        if ($toks[$i] -match '^(?i)(cd|chdir|pushd|sl|Set-Location)$') {
            if ($i + 1 -lt $toks.Count) {
                $c = $toks[$i + 1].Trim('"', "'") -replace '^/([A-Za-z])/', '$1:/'
                $next = if ([System.IO.Path]::IsPathRooted($c)) { $c } else { Join-Path $here $c }
                if (Test-Path -LiteralPath $next -PathType Container) { $here = $next }
            }
            continue
        }
        if ($toks[$i] -notmatch '^(?i)git(\.exe)?$') { continue }
        $i++
        $dir = $here
        while ($i -lt $toks.Count -and $toks[$i].StartsWith('-')) {
            if ($toks[$i] -cmatch '^-[cC]$') {
                if ($toks[$i] -ceq '-C' -and $i + 1 -lt $toks.Count) {
                    $c = $toks[$i + 1].Trim('"', "'")
                    $dir = if ([System.IO.Path]::IsPathRooted($c)) { $c } else { Join-Path $dir $c }
                }
                $i += 2
            } else { $i++ }
        }
        if ($i + 1 -ge $toks.Count -or $toks[$i] -cne 'worktree' -or $toks[$i + 1] -cne 'add') { continue }
        $i += 2
        $added = $null
        while ($i -lt $toks.Count -and $null -eq $added) {
            if ($toks[$i] -cmatch '^(-b|-B|--reason)$') { $i += 2 }
            elseif ($toks[$i].StartsWith('-')) { $i++ }
            else { $added = $toks[$i].Trim('"', "'") }
        }
        if ($added -and ((($added -replace '[\\/]+$', '') -replace '^.*[\\/]', '') -like 'chain-parent-*')) { continue }
        if (-not (Get-VerifyAppSkill $dir)) { continue }
        $msg = (@(
            "[SCREEN BASELINE WARNING] 이 레포는 AGENTS.md 에 「Verify (앱 조작)」 가 있습니다 — 화면 기준선은 같은 작업 트리에서 편집 전에 찍습니다. BASE worktree 금지(implement 스킬 references/screen-scenarios.md 「화면 시나리오 실행」).",
            "  - 빌드 산출물 폴더를 공유하면 HEAD 판이 BASE 산출물을 물어 거짓 판정이 납니다(Karina 3회 재발).",
            "  - 화면 기준선이 아니라 등가·성능 측정용 worktree 면 그대로 진행하세요. 이 경고는 차단이 아닙니다."
        ) -join "`n")
        return New-HookResult -Block $false -Stderr @($msg) -Context $msg
    }
    return New-HookResult
}

function Get-ShellPathEnv([string]$Name) {
    if ($Name -notin @('TEMP', 'TMP', 'HOME', 'USERPROFILE', 'LOCALAPPDATA')) { return $null }
    $v = [Environment]::GetEnvironmentVariable($Name)
    if (-not $v -and $Name -eq 'HOME') { $v = $env:USERPROFILE }
    if ($v) { return $v } else { return $null }
}

# 무조건 실행되는 대입 자리인가(묶음 깊이 0 · 앞 구분자 ; 줄바꿈) — 근거는 `rules/bash-guard-rationale.md` §14
function Test-ShellAssignUnconditional([string]$Prefix) {
    $p = [regex]::Replace((Remove-HeredocBodyForJudge $Prefix), '"[^"]*"|''[^'']*''', '""')
    $stack = New-Object System.Collections.Generic.List[string]
    $sep = ';'
    $cmdPos = $true
    foreach ($t in [regex]::Matches($p, '\$\(|;;|&&|\|\||(?:\$\{[^}]*\}|\{[^\s{}]*\}|[<>]&|&>|[^\s;&|(){}])+|[|&;\n(){}]')) {
        $v = $t.Value
        $top = if ($stack.Count) { $stack[$stack.Count - 1] } else { '' }
        if ($v -in @('$(', '(')) { $stack.Add('('); $cmdPos = $true; continue }
        if ($v -eq ')') { if ($top -eq '(') { $stack.RemoveAt($stack.Count - 1) }; $cmdPos = ($top -eq 'c'); continue }
        if ($v -in @(';', "`n", ';;', '&&', '||', '|', '&')) { $sep = $v; $cmdPos = $true; continue }
        if ($v -eq '{') { $stack.Add('b'); $cmdPos = $true; continue }
        if (-not $cmdPos) { continue }
        $cmdPos = $v -in @('then', 'do', 'else', 'elif', '!')
        switch ($v) {
            { $_ -in @('if', 'while', 'until', 'for', 'select') } { $stack.Add('k'); $cmdPos = $_ -notin @('for', 'select') }
            'case' { $stack.Add('c') }
            { $_ -in @('fi', 'done') } { if ($top -eq 'k') { $stack.RemoveAt($stack.Count - 1) } }
            'esac' { if ($top -eq 'c') { $stack.RemoveAt($stack.Count - 1) } }
            '}' { if ($top -eq 'b') { $stack.RemoveAt($stack.Count - 1) } }
        }
    }
    return ($stack.Count -eq 0 -and $sep -in @(';', "`n"))
}

# 경로 속 셸 변수 펼치기 — 근거는 `rules/bash-guard-rationale.md` §14
function Expand-ShellPathVars([string]$Text, [string]$Cmd) {
    $limit = $Cmd.IndexOf($Text)
    if ($limit -lt 0) { $limit = $Cmd.Length }
    $vals = @{}
    $tainted = @{}
    $varRx = '\$(?:\{(?<n>\w+)\}|(?<n>[A-Za-z_]\w*))'
    $sub = { param($s) [regex]::Replace($s, $varRx, { param($m) $n = $m.Groups['n'].Value; if ($tainted.ContainsKey($n)) { $m.Value } elseif ($vals.ContainsKey($n)) { $vals[$n] } elseif ($null -ne ($e = Get-ShellPathEnv $n)) { $e } else { $m.Value } }) }
    foreach ($m in [regex]::Matches($Cmd, '(?:^|[\s;&|(])(?<n>[A-Za-z_]\w*)=(?:"(?<d>[^"`]*)"|''(?<s>[^'']*)''|(?<d>[^\s;&|"''`]*))(?=[\s;&|)]|$)')) {
        if ($m.Index -ge $limit) { break }
        $n = $m.Groups['n'].Value
        if (-not (Test-ShellAssignUnconditional $Cmd.Substring(0, $m.Groups['n'].Index))) { $tainted[$n] = $true; continue }
        $vals[$n] = if ($m.Groups['s'].Success) { $m.Groups['s'].Value } else { & $sub $m.Groups['d'].Value }
    }
    $out = & $sub $Text
    if ($out -match '^~(?=[/\\]|$)') { $h = Get-ShellPathEnv 'HOME'; if ($h) { $out = $h + $out.Substring(1) } }
    if ($out.Contains('$')) { return $null }
    return $out
}

# 커밋 메시지 읽기(전문 — 제목은 첫 줄) — 근거는 `rules/bash-guard-rationale.md` §14
function Get-CommitMessage([string]$cmd, [string]$baseDir) {
    $judge = [regex]::Replace((Remove-HeredocBodyForJudge $cmd), '(?s)@([''"])[ \t]*\r?\n.*?\r?\n\1@', { param($m) '@' + $m.Groups[1].Value + ' ' + $m.Groups[1].Value + '@' })
    $cm = [regex]::Match($judge, $script:GitCommitRx)
    if (-not $cm.Success) { return $null }
    $seg = @(Get-TopLevelSegments $judge.Substring($cm.Index))[0]
    $hereDocBody = $null
    foreach ($hm in [regex]::Matches($cmd, $script:HeredocBlockRx)) {
        if ($hm.Groups['line'].Value -match $script:GitCommitRx) { $hereDocBody = $hm.Groups['body'].Value; break }
    }
    $hs = [regex]::Match($cmd, '(?s)@([''"])[ \t]*\r?\n(?<body>.*?)\r?\n\1@')
    $hereStrBody = if ($hs.Success) { $hs.Groups['body'].Value } else { $null }

    $mms = [regex]::Matches($seg, '(?i)(?:^|\s)(?:-[a-z]*m|--message)(?:=|\s+)(?:"([^"]*)"|''([^'']*)''|(\S+))')
    if ($mms.Count) {
        $vals = @($mms | ForEach-Object { if ($_.Groups[2].Success) { $_.Groups[2].Value } elseif ($_.Groups[1].Success) { $_.Groups[1].Value } else { $_.Groups[3].Value } })
        if (-not $mms[0].Groups[2].Success) {
            $val = $vals[0]
            if ($val -match '^\s*\$\(\s*cat\s+<<') { if ($null -ne $hereDocBody) { return $hereDocBody } else { return $false } }
            if ($val -match '^@[''"]') { if ($null -ne $hereStrBody) { return $hereStrBody } else { return $false } }
            if ($val -match '^\$(\{|[A-Za-z_])') { return $false }
        }
        return ($vals -join "`n`n")
    }
    $fm = [regex]::Match($seg, '(?:^|\s)(?:-F|--file)(?:=|\s+)(?:"([^"]*)"|''([^'']*)''|(\S+))')
    if (-not $fm.Success) { return $null }
    $path = @($fm.Groups[1], $fm.Groups[2], $fm.Groups[3] | Where-Object { $_.Success })[0].Value
    if ($path -eq '-') {
        if ($null -ne $hereDocBody) { return $hereDocBody }
        if ($null -ne $hereStrBody) { return $hereStrBody }
        return $false
    }
    $catTargets = foreach ($hm in [regex]::Matches($cmd, $script:HeredocBlockRx)) {
        $ht = [regex]::Match($hm.Groups['line'].Value, '(?:^|[\s;&|(])cat\b[^>\r\n]*?>\s*(?<t>"[^"]+"|''[^'']+''|[^\s;&|<>]+)')
        if ($ht.Success) { [pscustomobject]@{ Path = $ht.Groups['t'].Value.Trim('"', "'"); Body = $hm.Groups['body'].Value; End = $hm.Index + $hm.Length } }
    }
    # 펼치기 전 원문 대조 — 근거는 `rules/bash-guard-rationale.md` §14
    if ($path.Contains('$')) {
        $names = @([regex]::Matches($path, '\$(?:\{(?<n>\w+)\}|(?<n>[A-Za-z_]\w*))') | ForEach-Object { [regex]::Escape($_.Groups['n'].Value) })
        foreach ($ct in $catTargets) {
            if ($ct.Path -cne $path) { continue }
            if ($names.Count -and [regex]::IsMatch($cmd.Substring($ct.End), '(?:^|[\s;&|(])(?:' + ($names -join '|') + ')=')) { continue }
            return $ct.Body
        }
    }
    if ($path.Contains('$') -or $path.StartsWith('~')) { $path = Expand-ShellPathVars $path $cmd; if ($null -eq $path) { return $false } }
    foreach ($ct in $catTargets) {
        $tp = $ct.Path
        if ($tp.Contains('$') -or $tp.StartsWith('~')) { $tp = Expand-ShellPathVars $tp $cmd }
        if ($tp -eq $path) { return $ct.Body }
    }
    if ($path -match '^/tmp(/.*)?$') { $path = $env:TEMP + ($Matches[1] -replace '/', '\') }
    elseif ($path -match '^/([A-Za-z])/(.*)$') { $path = $Matches[1] + ':\' + ($Matches[2] -replace '/', '\') }
    if (-not [System.IO.Path]::IsPathRooted($path)) {
        $path = Join-Path $baseDir $path
    }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    try { return [string](Get-Content -LiteralPath $path -Raw -Encoding UTF8) } catch { return $false }
}

function Invoke-RequireTaskCheckbox {
    param($data)
    $cmd = $data.tool_input.command
    if ([string]::IsNullOrWhiteSpace($cmd)) { return New-HookResult }

    if ($cmd -notmatch $script:GitCommitRx) { return New-HookResult }

    $startDir = $null
    if ($data.cwd) { $startDir = $data.cwd }
    elseif ($env:CLAUDE_PROJECT_DIR) { $startDir = $env:CLAUDE_PROJECT_DIR }
    else { $startDir = (Get-Location).Path }
    # 커밋이 도는 레포(`-C`·앞선 `cd`)의 plan 을 본다 — 근거는 `rules/bash-guard-rationale.md` §19
    $startDir = Resolve-GitCommitDir (Remove-HeredocBodyForJudge $cmd) $startDir

    # 완료 커밋 제목 판정 — 근거는 `rules/bash-guard-rationale.md` §14
    $msgTitle = Get-CommitMessage $cmd $startDir
    if ($null -eq $msgTitle) { return New-HookResult }
    if ($msgTitle -isnot [bool]) { $msgTitle = @($msgTitle -split '\r?\n')[0] }
    if ($msgTitle -is [bool]) {
        if ($env:CLAUDE_HARNESS_QUICK -eq '1' -or -not (Find-SinglePlanUpwards -StartDir $startDir)) { return New-HookResult }
        $w = '[HARNESS] 커밋 제목을 읽지 못해 task 체크박스 검사를 건너뜁니다 — heredoc -m 을 쓰거나, Write 도구로 메시지 파일을 만든 뒤 리터럴 경로로 -F 를 쓰세요(변수 -m · 본문 없는 -F - · 없는 -F 파일).'
        return New-HookResult -Stderr @($w) -Context $w
    }
    $m = [regex]::Match($msgTitle, '^\s*(?:(?:기능|수정|리팩토링|문서|설정)\s*:\s*)?T(\d+(?:-\d+)?)\s*(?::|—|-)')
    if (-not $m.Success) { return New-HookResult }
    $taskNum = $m.Groups[1].Value
    $idRx = if ($taskNum.Contains('-')) { [regex]::Escape($taskNum) + '(?![\w-])' } else { $taskNum + '(-\d+)?\b' }

    if ($env:CLAUDE_HARNESS_QUICK -eq '1') {
        return New-HookResult -Block $false -Stderr @("[HARNESS] QUICK 모드: T$taskNum 체크박스 검사 우회")
    }

    $planFile = Find-SinglePlanUpwards -StartDir $startDir
    if (-not $planFile) { return New-HookResult }

    try {
        $planText = Get-Content -LiteralPath $planFile -Raw -Encoding UTF8
    } catch {
        return New-HookResult
    }
    if ([string]::IsNullOrWhiteSpace($planText)) { return New-HookResult }

    # 미완료 마커 매칭·코드 펜스 제외 — 근거는 `rules/bash-guard-rationale.md` §15
    $planFenceRx = '(?ms)^ {0,3}([`~])\1{2,}[^\r\n]*\r?$.*?(?:^ {0,3}\1{3}[^\r\n]*\r?$|\z)'
    $planBulletRx = '(?m)^\s*([-*+]|\d+[.)])\s*'
    $unchecked = [regex]::Match([regex]::Replace($planText, $planFenceRx, ''), $planBulletRx + '\[[ /~-]\]\s*\**T' + $idRx)
    if (-not $unchecked.Success) { return New-HookResult }

    $foundLine = $unchecked.Value.Trim()
    if ($foundLine.Length -gt 80) { $foundLine = $foundLine.Substring(0, 80) + '...' }
    $lines = @(
        "[HARNESS] BLOCKED: T$taskNum 완료 커밋인데 plan의 T$taskNum 체크박스가 아직 미완료입니다.",
        "",
        "plan 파일 : $planFile",
        "발견한 줄 : $foundLine",
        "",
        "구현 완료 커밋 규약: 완료 커밋 전에 해당 task 체크박스를 [x]로 갱신합니다.",
        "",
        "해결 방법:",
        "  Edit 도구로 plan의 위 줄을 '[x]' 로 고친 뒤, 별도 호출로 다시 commit 하세요.",
        "  편집과 commit 을 한 명령에 묶으면 이 검사는 편집 전 plan 을 봅니다.",
        "  하위 항목 일부만 끝낸 중간 커밋이면 제목에서 T$taskNum — · T${taskNum}: 를 빼세요(예: {유형}: <무엇을> (T$taskNum 진행))."
    )
    return New-HookResult -Block $true -Stderr $lines
}

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch {}
try { [Console]::InputEncoding = [System.Text.UTF8Encoding]::new($false) } catch {}

$inputJson = $(if ($null -ne $global:KarinaHookStdin) { $global:KarinaHookStdin } else { [Console]::In.ReadToEnd() })
try {
    $data = $inputJson | ConvertFrom-Json
} catch {
    exit 0   # 파싱 실패 시 통과 (검사 실패가 차단보다 안전)
}

$script:IsPsTool = ([string]$data.tool_name -eq 'PowerShell')

$cmdText = [string]$data.tool_input.command

# 커밋·add 판정식 — 차단 게이트가 쓰므로 상시 로드하고, 없으면 commit 이 든 명령을 막는다 — 근거는 `rules/bash-guard-rationale.md` §18
$commitMatchPath = Join-Path $PSScriptRoot 'git-commit-match.ps1'
if (Test-Path -LiteralPath $commitMatchPath) { . $commitMatchPath }
if (-not $script:GitCommitRx) {
    if ($cmdText -match 'commit') {
        [Console]::Error.WriteLine('[HARNESS] BLOCKED: 커밋 판정 정의(git-commit-match.ps1)를 읽지 못해 커밋 검사를 할 수 없습니다 — 플러그인을 재설치하세요.')
        exit 2
    }
    $script:GitCommitRx = '(?!)'
}

# plan 탐색·회차 판정 헬퍼 — 체크박스 게이트가 쓰므로 없으면 커밋 명령을 막는다 — 근거는 `rules/bash-guard-rationale.md` §13
$planRoundPath = Join-Path $PSScriptRoot 'plan-round.ps1'
if (Test-Path -LiteralPath $planRoundPath) { . $planRoundPath }
if (-not (Test-Path function:Find-SinglePlanUpwards) -and $cmdText -match $script:GitCommitRx) {
    [Console]::Error.WriteLine('[HARNESS] BLOCKED: plan 탐색 정의(plan-round.ps1)를 읽지 못해 task 체크박스 검사를 할 수 없습니다 — 플러그인을 재설치하세요.')
    exit 2
}

# 커밋 시점 검사는 별도 파일이고 로드 실패를 침묵시키지 않는다 — 근거는 `rules/stale-docs-rationale.md` §2
$loadCommitLibs = $cmdText -match $script:GitCommitRx
foreach ($lib in @(@('timed-git.ps1', 'Invoke-TimedGit'),
                   @('guard-commit-secrets.ps1', 'Invoke-WarnCommitSecrets'),
                   @('guard-stale-docs.ps1', 'Invoke-WarnStaleDocs'),
                   @('guard-task-audit.ps1', 'Invoke-WarnTaskAudit'),
                   @('guard-commit-comments.ps1', 'Invoke-BlockCommitComments'))) {
    $libPath = Join-Path $PSScriptRoot $lib[0]
    if (Test-Path -LiteralPath $libPath) {
        if (-not $loadCommitLibs) { continue }
        . $libPath
        if (Test-Path ("function:" + $lib[1])) { continue }
    }
    [Console]::Error.WriteLine("[guard-bash] $($lib[0]) 로드 실패 — 그 검사 미수행(fail-open). 플러그인 재설치를 권장합니다.")
}

if ($cmdText -match '(?i)\bpy(?:thon3?)?\b|\bsed\b[^\r\n]*\s-[A-Za-z]*i|\btee\b|\b(?:printf|echo|cat)\b[^\r\n]*>') {
    try { . (Join-Path $PSScriptRoot 'python-newcode.ps1') } catch {}
    if (-not (Test-Path function:Test-PythonNewCodeScript)) {
        [Console]::Error.WriteLine('[guard-bash] python-newcode.ps1 로드 실패 — 그 검사 미수행(fail-open). 플러그인 재설치를 권장합니다.')
    }
}

# block-python-newcode: python·셸 명령(sed·printf·echo·cat·tee)으로 소스 파일에 새 코드·주석을 쓰는 명령 차단 — 근거는 `rules/bash-guard-rationale.md` §22
function Invoke-BlockPythonNewCode {
    param($data)
    if (-not (Test-Path function:Test-PythonNewCodeScript)) { return New-HookResult }
    $cwd = [string]$data.cwd
    foreach ($inv in (Get-PythonInvocations ([string]$data.tool_input.command) $script:HeredocBlockRx)) {
        $text = $inv.Text
        $baseline = $null
        if ($inv.Kind -eq 'file') {
            $p = $inv.Path
            if (-not [System.IO.Path]::IsPathRooted($p) -and $cwd) { $p = Join-Path $cwd $p }
            if (-not (Test-Path -LiteralPath $p -PathType Leaf) -or (Get-Item -LiteralPath $p).Length -gt 1MB) { continue }
            $dir = Split-Path -Parent $p
            $leaf = Split-Path -Leaf $p
            $st = & git -C $dir status --porcelain --ignored -- $leaf 2>$null
            if ($LASTEXITCODE -eq 0 -and -not $st) { continue }
            if ($LASTEXITCODE -eq 0 -and @($st).Count -eq 1 -and [string]$st -match '^[ MARC][ MD] ') {
                $head = & git -C $dir show "HEAD:./$leaf" 2>$null
                if ($LASTEXITCODE -eq 0) { $baseline = @($head) -join "`n" }
            }
            $text = [System.IO.File]::ReadAllText($p)
        }
        $v = Test-PythonNewCodeScript $text $baseline
        if (-not $v.Block) { continue }
        return New-HookResult -Block $true -Stderr @(
            "[HARNESS] BLOCKED: python 스크립트로 소스 파일에 새 코드·주석을 씁니다 — $($v.Target) : $($v.Line)",
            '  - 새 코드·주석은 Edit·Write 도구로 쓰세요. 쓰는 순간의 주석 게이트는 python 쓰기에 닿지 않습니다.',
            '  - 기계적 치환은 바꿀 줄과 같은 꼴의 검색 리터럴을 두거나 한 줄 리터럴로 하세요.',
            '  - 임시 폴더 실험이면 스크립트 안 대상 리터럴을 절대 임시 경로(C:/Users/<이름>/AppData/Local/Temp/… · /tmp/…)로 적으세요 — 인자·변수로 이은 경로와 앞 cd 는 판정에 쓰지 않습니다.',
            '  - 같은 명령을 다시 내도 통과하지 않습니다. 이 판정이 틀렸으면 멈추고 사용자에게 보고하세요.')
    }
    $cmdRaw = [string]$data.tool_input.command
    foreach ($w in (Get-ShellNewCodeWrites $cmdRaw $script:HeredocBlockRx)) {
        $t = [string]$w.Target
        if ($t.Contains('$') -or $t.StartsWith('~')) {
            $x = Expand-ShellPathVars $t $cmdRaw
            if ($null -ne $x) { $w.Target = $x }
        }
        $line = Test-ShellNewCode $w
        if ($null -eq $line) { continue }
        return New-HookResult -Block $true -Stderr @(
            "[HARNESS] BLOCKED: 셸 명령으로 소스 파일에 새 코드·주석을 씁니다 — $($w.Target) : $line",
            '  - 새 코드·주석은 Edit·Write 도구로 쓰세요. 쓰는 순간의 주석 게이트는 sed·printf·echo·cat·tee 쓰기에 닿지 않습니다.',
            '  - 기계적 치환은 한 줄 sed 로, 바꿀 줄과 같은 꼴의 검색 패턴을 두세요.',
            '  - 임시 폴더 실험이면 쓰기 대상을 절대 임시 경로($TEMP/… · /tmp/…)로 적으세요 — 앞 cd 는 판정에 쓰지 않습니다.',
            '  - 같은 명령을 다시 내도 통과하지 않습니다. 이 판정이 틀렸으면 멈추고 사용자에게 보고하세요.')
    }
    return New-HookResult
}

# [이벤트 로깅] 차단/경고 이벤트를 오탐 리뷰 데이터로 적재 — 근거는 `rules/bash-guard-rationale.md` §8
try { . (Join-Path $PSScriptRoot 'hook-event-log.ps1') } catch {}
function Write-DispatchEvent {
    param([string]$HookName, [string]$Decision, [object]$Result)
    try {
        if (Test-Path function:Write-HookEvent) {
            $rule = if ($Result.Stderr -and @($Result.Stderr).Count -gt 0) { [string](@($Result.Stderr)[0]) } else { '' }
            Write-HookEvent $HookName $Decision $rule $script:cmdText -SessionId ([string]$data.session_id)
        }
    } catch {}
}
function Write-GbSlowEvent {
    try {
        if (Test-Path function:Write-HookSlowEvent) {
            $detail = 'load_ms=' + $script:GbLoadMs + ' checks=' + ((@($script:GbCheckMs | Where-Object { $_.Ms -ge 10 } | ForEach-Object { $_.Name + ':' + $_.Ms })) -join ',')
            Write-HookSlowEvent 'guard-bash' $script:cmdText -SessionId ([string]$data.session_id) -EntryAt $script:GbEntryAt -Detail $detail
        }
    } catch {}
}

# 검사 15종을 한 프로세스에 담는 구조 — 근거는 `rules/bash-guard-rationale.md` §2
# 순서: 원 hooks.json 순서에서 block-destructive — 근거는 `rules/bash-guard-rationale.md` §8
$checks = @(
    @{ fn = 'Invoke-WarnExternalOps';     name = 'warn-external-ops' },
    @{ fn = 'Invoke-RequireTaskCheckbox'; name = 'require-task-checkbox' },
    @{ fn = 'Invoke-BlockPlanWrite';      name = 'block-plan-write' },
    @{ fn = 'Invoke-BlockInstalledAssetWrite'; name = 'block-installed-write' },
    @{ fn = 'Invoke-WarnCommitSecrets';   name = 'warn-commit-secrets' },
    @{ fn = 'Invoke-WarnGlobalFind';      name = 'warn-global-find' },
    @{ fn = 'Invoke-BashBackslash';       name = 'bash-backslash' },
    @{ fn = 'Invoke-WarnDangerousAssignment'; name = 'warn-dangerous-assignment' },
    @{ fn = 'Invoke-WarnStaleDocs';       name = 'warn-stale-docs' },
    @{ fn = 'Invoke-WarnTaskAudit';       name = 'warn-task-audit' },
    @{ fn = 'Invoke-BlockCommitComments'; name = 'block-commit-comments' },
    @{ fn = 'Invoke-BlockPythonNewCode';  name = 'block-python-newcode' },
    @{ fn = 'Invoke-WarnBaseWorktree';    name = 'warn-base-worktree' },
    @{ fn = 'Invoke-WarnScreenVerifier';  name = 'warn-screen-verifier' },
    @{ fn = 'Invoke-WarnReferenceCat';    name = 'warn-reference-cat' }
)
$results = New-Object System.Collections.Generic.List[object]
$script:GbLoadMs = [long]([DateTime]::Now - $script:GbEntryAt).TotalMilliseconds
$script:GbCheckMs = New-Object System.Collections.Generic.List[object]
$gbWatch = [System.Diagnostics.Stopwatch]::new()
foreach ($c in $checks) {
    if (-not (Test-Path ("function:" + $c.fn))) { continue }
    $gbWatch.Restart()
    try {
        $r = & $c.fn $data
        if ($r) { $r['Name'] = $c.name; $results.Add($r) }
    } catch {
        $results.Add(@{ Name = $c.name; Stderr = @("[guard-bash] $($c.name) 검사가 예외로 건너뜀: $($_.Exception.Message) — 그 검사 미수행(fail-open)") })
    }
    $script:GbCheckMs.Add([pscustomobject]@{ Name = $c.name; Ms = $gbWatch.ElapsedMilliseconds })
}

$blocked = @($results | Where-Object { $_.Block })
if ($blocked.Count -gt 0) {
    foreach ($b in $blocked) {
        foreach ($l in $b.Stderr) { [Console]::Error.WriteLine($l) }
        try { if (Test-Path function:Get-HookRepeatNotice) { $rn = Get-HookRepeatNotice $b['Name'] ([string]$data.session_id); if ($rn) { [Console]::Error.WriteLine($rn) } } } catch {}
        Write-DispatchEvent $b['Name'] 'block' $b
    }
    Write-GbSlowEvent
    exit 2
}

$contexts = New-Object System.Collections.Generic.List[string]
foreach ($r in $results) {
    foreach ($l in $r.Stderr) { [Console]::Error.WriteLine($l) }
    if (($r.Stderr -and @($r.Stderr).Count -gt 0) -or $r.Context) { Write-DispatchEvent $r['Name'] 'warn' $r }
    if ($r.Context) { $contexts.Add($r.Context) }
}
if ($contexts.Count -gt 0) {
    $merged = ($contexts -join "`n`n")
    $payload = @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; additionalContext = $merged } } | ConvertTo-Json -Compress -Depth 5
    [Console]::Out.WriteLine($payload)
}
Write-GbSlowEvent
exit 0

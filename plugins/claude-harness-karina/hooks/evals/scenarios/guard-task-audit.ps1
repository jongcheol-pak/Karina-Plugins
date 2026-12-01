if (Test-HookSelected @('guard-bash', 'guard-task-audit')) {
if (-not $gitOk) {
    Write-Host '[SKIP] guard-task-audit: git 없음 — 변경 판정이 성립하지 않는다'
} else {
$taRoot = Join-Path $work 'ta-repo'
try {
    $taCmd = 'cargo test --lib -- doc_audit'
    $taRule = '- **Test (감사)**: `' + $taCmd + '` · 증가: `^\s*pub\s+fn\b` · 경로: `*.rs` · 또는: `cargo test --no-fail-fast` · 또는: `cargo test`'
    $taMdRule = '- **Test (감사)**: `md-audit-run` · 증가: `^TODO` · 경로: `*.md`'
    $nl = [Environment]::NewLine
    New-Item -ItemType Directory (Join-Path $taRoot 'src') -Force | Out-Null
    New-Item -ItemType Directory (Join-Path $taRoot 'sub') -Force | Out-Null
    ('# AGENTS.md' + $nl + $nl + '## Build & Test' + $nl + $nl + $taRule + $nl + $taMdRule + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    ('# AGENTS.md' + $nl + $nl + '- **Test (감사)**: `sub-audit-run` · 증가: `^\s*pub\s+fn\b` · 경로: `*.rs`' + $nl) | Set-Content (Join-Path $taRoot 'sub/AGENTS.md')
    'pub fn old() {}' | Set-Content (Join-Path $taRoot 'src/lib.rs')
    'fn inner() {}' | Set-Content (Join-Path $taRoot 'sub/x.rs')
    '# 문서' | Set-Content (Join-Path $taRoot 'README.md')
    & git -C $taRoot init -q 2>$null
    & git -C $taRoot add -A 2>$null
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q -m 'init' 2>$null

    function Reset-TaRepo {
        & git -C $taRoot reset -q --hard 2>$null
        & git -C $taRoot clean -fdq 2>$null
    }
    function New-TaCommitCmd([string]$Title, [string]$Body, [string]$Prefix = '', [string]$Flags = '') {
        return $Prefix + 'git commit ' + $Flags + '-m "$(cat <<''MSG''' + "`n" + $Title + "`n`n" + $Body + "`nMSG`n)" + '"'
    }
    function Invoke-TaCase([string]$Command, [string]$Cwd = $taRoot) {
        $json = @{ hook_event_name = 'PreToolUse'; tool_name = 'Bash'; cwd = $Cwd
                   tool_input = @{ command = $Command } } | ConvertTo-Json -Compress
        Push-Location $Cwd
        try { return (Invoke-Hook 'guard-bash.ps1' $json) } finally { Pop-Location }
    }
    $taTitle = '기능: T1 — 항목 추가'
    $taBodyNone = '검증 결과:' + "`n" + '- cargo test --lib -- computer_guard → ok'

    Reset-TaRepo
    ('pub fn old() {}' + $nl + 'pub fn added() {}') | Set-Content (Join-Path $taRoot 'src/lib.rs')
    & git -C $taRoot add -A 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: pub 증가 + 명령 없음 → 명령을 지목해 경고(exit 0)' -R $r -ExpectExit 0 -ExpectContains $taCmd
    Assert-Case -Name 'task-audit: 경고는 보충 커밋 경로를 안내한다' -R $r -ExpectExit 0 -ExpectContains '--allow-empty'
    $r = Invoke-TaCase (New-TaCommitCmd '기능: T1-2 — 항목 추가' $taBodyNone)
    Assert-Case -Name 'task-audit: 하위 ID 완료 커밋은 경고와 보충 커밋 제목에 하위 ID 를 그대로 쓴다' -R $r -ExpectExit 0 -ExpectContains 'T1-2 완료 커밋에'
    $taNoCl = Join-Path $work 'ta-no-comment-lines'; New-Item -ItemType Directory $taNoCl -Force | Out-Null
    Copy-Item (Join-Path $scriptsDir '*') $taNoCl -Recurse -Force -Exclude 'comment-lines.ps1'
    if (Test-Path -LiteralPath (Join-Path $taNoCl 'comment-lines.ps1')) { throw 'task-audit 사본에 comment-lines.ps1 이 남았다 — 전제 깨짐' }
    $taNoClJson = @{ hook_event_name = 'PreToolUse'; tool_name = 'Bash'; cwd = $taRoot
                     tool_input = @{ command = (New-TaCommitCmd $taTitle $taBodyNone) } } | ConvertTo-Json -Compress
    Push-Location $taRoot
    try { $r = Invoke-Hook (Join-Path $taNoCl 'guard-bash.ps1') $taNoClJson -Process } finally { Pop-Location }
    Assert-Case -Name 'task-audit: 감사 파서(comment-lines.ps1) 로드 실패면 경고하고 통과(fail-open)' -R $r -ExpectExit 0 -ExpectContains 'task 감사 누락 검사 미수행'

    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ('검증 결과:' + "`n" + '- `' + $taCmd + '` → test result: ok'))
    Assert-Case -Name 'task-audit: 본문에 명령 있음 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true

    $r = Invoke-TaCase (New-TaCommitCmd '기능: 정리' $taBodyNone)
    Assert-Case -Name 'task-audit: 완료 커밋 아님 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true

    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ('- cargo test --no-fail-fast > out.txt 2>&1 → 0 failed'))
    Assert-Case -Name 'task-audit: 대안 명령 + 리다이렉션 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ('- ' + $taCmd + ' → test result: ok'))
    Assert-Case -Name 'task-audit: 백틱 없는 명령 + 화살표 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ('- cargo test computer_guard → ok'))
    Assert-Case -Name 'task-audit: 대안 명령에 위치 인자 필터 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd

    $r = Invoke-TaCase ('git commit -m "' + $taTitle + '" -m "' + $taCmd + ' → ok"')
    Assert-Case -Name 'task-audit: 두 번째 -m 의 명령도 읽는다 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    [System.IO.File]::WriteAllText((Join-Path $taRoot 'msg.txt'), ($taTitle + "`r`n`r`n- " + $taCmd + "`r`n"), [System.Text.UTF8Encoding]::new($false))
    $r = Invoke-TaCase 'git commit -F msg.txt'
    Assert-Case -Name 'task-audit: -F 파일의 CRLF 줄 끝 명령도 읽는다 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true

    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: 걸리지 않은 규칙의 명령은 지목하지 않는다' -R $r -ExpectExit 0 -ExpectContains $taCmd -ExpectNotContains 'md-audit-run'

    Reset-TaRepo
    'pub fn renamed() {}' | Set-Content (Join-Path $taRoot 'src/lib.rs')
    & git -C $taRoot add -A 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: 순증 0 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true

    Reset-TaRepo
    ('# 문서' + $nl + 'pub fn in_doc() {}') | Set-Content (Join-Path $taRoot 'README.md')
    & git -C $taRoot add -A 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: 경로 밖 파일 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true

    Reset-TaRepo
    ('# AGENTS.md' + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    ('pub fn old() {}' + $nl + 'pub fn added() {}') | Set-Content (Join-Path $taRoot 'src/lib.rs')
    & git -C $taRoot add src/lib.rs 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: Test (감사) 줄 없음 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true

    ('# AGENTS.md' + $nl + '- **Test (감사)**: `broken-run` · 증가: `(` · 경로: `*.rs`' + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: 깨진 정규식 줄 → 규칙을 읽지 못함 경고' -R $r -ExpectExit 0 -ExpectContains '규칙을 읽지 못함'

    Reset-TaRepo
    'pub fn fresh() {}' | Set-Content (Join-Path $taRoot 'src/new.rs')
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone 'git add src/new.rs && ')
    Assert-Case -Name 'task-audit: add && commit 의 미추적 새 파일 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: 선행 add 없는 미추적 새 파일은 세지 않는다 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true

    Reset-TaRepo
    ('pub fn old() {}' + $nl + 'pub fn added() {}') | Set-Content (Join-Path $taRoot 'src/lib.rs')
    ('# 문서' + $nl + '본문') | Set-Content (Join-Path $taRoot 'README.md')
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone 'git add README.md && ')
    Assert-Case -Name 'task-audit: add 명시 경로 밖의 미스테이징 증가는 세지 않는다 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    & git -C $taRoot add README.md 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone)
    Assert-Case -Name 'task-audit: add 없는 커밋은 staged 만 센다 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone 'git add src/lib.rs && ')
    Assert-Case -Name 'task-audit: add 명시 경로의 증가 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    $r = Invoke-TaCase ((New-TaCommitCmd $taTitle $taBodyNone) + ' -- src/lib.rs')
    Assert-Case -Name 'task-audit: commit -- <경로> 의 미스테이징 증가 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone 'git add -A && ')
    Assert-Case -Name 'task-audit: add -A 는 작업 트리 전체를 센다 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    & git -C $taRoot add src/lib.rs 2>$null
    $r = Invoke-TaCase ((New-TaCommitCmd $taTitle $taBodyNone) + ' -- README.md')
    Assert-Case -Name 'task-audit: commit -- <경로> 는 다른 경로의 staged 증가를 세지 않는다 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase ((New-TaCommitCmd $taTitle $taBodyNone '' '-i ') + ' -- README.md')
    Assert-Case -Name 'task-audit: commit -i -- <경로> 는 staged 증가도 센다 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd

    Reset-TaRepo
    ('pub fn old() {}' + $nl + 'pub fn added() {}') | Set-Content (Join-Path $taRoot 'src/lib.rs')
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone '' '-a ')
    Assert-Case -Name 'task-audit: -a 커밋의 미스테이징 변경 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd

    & git -C $taRoot add -A 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone) (Join-Path $taRoot 'src')
    Assert-Case -Name 'task-audit: 하위 폴더 커밋 → 최상위 AGENTS.md 규칙으로 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    Reset-TaRepo
    ('fn inner() {}' + $nl + 'pub fn more() {}') | Set-Content (Join-Path $taRoot 'sub/x.rs')
    & git -C $taRoot add -A 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $taBodyNone) (Join-Path $taRoot 'sub')
    Assert-Case -Name 'task-audit: 하위 폴더에 AGENTS.md 가 있으면 그쪽 규칙만 따른다' -R $r -ExpectExit 0 -ExpectContains 'sub-audit-run' -ExpectNotContains $taCmd

    Reset-TaRepo
    $taSubCmd = 'cargo test --lib -- test_doc_audit'
    ('# AGENTS.md' + $nl + '- **Test (감사)**: `' + $taSubCmd + '` · 증가: `^\s*pub\s+fn\b` · 경로: `*.rs` · 또는: `cargo test`' + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    ('pub fn old() {}' + $nl + 'pub fn added() {}') | Set-Content (Join-Path $taRoot 'src/lib.rs')
    & git -C $taRoot add src/lib.rs 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --lib -- doc_audit → 5 passed')
    Assert-Case -Name 'task-audit: 감사 필터를 부분 문자열로 품는 cargo 필터 실행 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --lib -- other_audit → ok')
    Assert-Case -Name 'task-audit: 감사 필터에 들지 않는 cargo 필터 → 경고' -R $r -ExpectExit 0 -ExpectContains $taSubCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --lib -- doc_audit --exact → ok')
    Assert-Case -Name 'task-audit: --exact 가 붙은 부분 필터 → 경고' -R $r -ExpectExit 0 -ExpectContains $taSubCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test -- doc_audit → ok')
    Assert-Case -Name 'task-audit: 필터 앞부분이 감사 명령과 다른 cargo 실행 → 경고' -R $r -ExpectExit 0 -ExpectContains $taSubCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --lib --no-fail-fast -- _audit → ok')
    Assert-Case -Name 'task-audit: 대상 선택 뒤에 --no-fail-fast 가 낀 부분 필터 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --no-fail-fast --lib -- doc_audit → ok')
    Assert-Case -Name 'task-audit: 대상 선택 앞에 --no-fail-fast 가 낀 부분 필터 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --bin karina --no-fail-fast -- doc_audit → ok')
    Assert-Case -Name 'task-audit: 대상 선택이 다른(--bin) 부분 필터 → 경고' -R $r -ExpectExit 0 -ExpectContains $taSubCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --no-fail-fast -- doc_audit → ok')
    Assert-Case -Name 'task-audit: 실행 플래그만 있고 --lib 이 없는 부분 필터 → 경고' -R $r -ExpectExit 0 -ExpectContains $taSubCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- cargo test --lib && cargo test -- doc_audit → ok')
    Assert-Case -Name 'task-audit: 명령 구분자 앞의 --lib 은 뒤 실행의 대상 선택이 아니다 → 경고' -R $r -ExpectExit 0 -ExpectContains $taSubCmd

    $ttTemplate = '- **Test (task)**: `python docs/test-task.py <출력 파일> <대상…> _audit every_child_process_hides_its_console` (빌드 포함)'
    ('# AGENTS.md' + $nl + $taRule + $nl + $ttTemplate + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    & git -C $taRoot add src/lib.rs 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- python docs/test-task.py target/fix-zoom-msg.txt zoom_badge _audit every_child_process_hides_its_console → exit 0')
    Assert-Case -Name 'task-audit: Test (task) 실행의 _audit 필터가 감사 필터에 들면 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle 'GREEN: python docs/test-task.py target/fix.txt session_cookies _audit every_child_process_hides_its_console → 실행 1077건 · cargo exit 0')
    Assert-Case -Name 'task-audit: 줄 머리 GREEN: 이 붙은 Test (task) 실행 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- python docs/test-task.py target/t.txt other_audit → ok')
    Assert-Case -Name 'task-audit: Test (task) 필터가 감사 필터에 들지 않으면 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- python docs/test-task.py doc_audit zoom_badge → ok')
    Assert-Case -Name 'task-audit: Test (task) 출력 파일 자리만 감사 필터와 같으면 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- python docs/test-task.py target/t.txt zoom_badge && echo _audit → ok')
    Assert-Case -Name 'task-audit: Test (task) 의 명령 구분자 뒤 토큰은 필터가 아니다 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd
    ('# AGENTS.md' + $nl + $taRule + $nl + '- **Test (task)**: `python t.py <대상>`' + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    & git -C $taRoot add src/lib.rs 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- python t.py _audit → ok')
    Assert-Case -Name 'task-audit: 정본 서식 <대상> 템플릿의 Test (task) 실행 → 무출력' -R $r -ExpectExit 0 -ExpectSilent $true
    ('# AGENTS.md' + $nl + $taRule + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    & git -C $taRoot add src/lib.rs 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '- python docs/test-task.py target/fix-zoom-msg.txt zoom_badge _audit every_child_process_hides_its_console → exit 0')
    Assert-Case -Name 'task-audit: Test (task) 줄이 없는 레포의 같은 본문 → 경고' -R $r -ExpectExit 0 -ExpectContains $taCmd

    Reset-TaRepo
    $teBase = (& git -C $taRoot rev-parse HEAD 2>$null)
    $tePlan = Join-Path $taRoot 'plan.md'
    @('# plan', '', '## Goal', '', ('> BASE: ' + $teBase), '', '## 작업 단계', '', '### T1. 항목', '',
      '- [x] **T1-1** 항목을 더한다', '- **Files**: `src/lib.rs` — 케이스: 「항목」 (RED)', '- **화면**: 시나리오 열기 · 스크린샷 t1.png · 통과 조건 보인다', '',
      '### T2. 문서', '', '- [x] **T2-1** 문서', '- **Files**: `README.md` — `[면제 ①]` 문서') | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $teOk = '검증 결과: ok' + "`n" + '- `' + $taCmd + '` → ok'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: (RED) task 완료 커밋에 RED 줄이 없으면 차단 (TE-redblock)' -R $r -ExpectExit 2 -ExpectContains 'BLOCKED: 완료 커밋에 RED 줄이 없습니다 — T1'
    Assert-Case -Name 'task-evidence: RED 차단 메시지가 같은 결과의 화면 판정 줄 누락도 싣는다' -R $r -ExpectExit 2 -ExpectContains '화면 판정 줄'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + 'RED: 미확인 — 판정형 task 라 실패 출력이 없다' + "`n" + '화면: HEAD 참 — t1.png'))
    Assert-Case -Name 'task-evidence: 「RED: 미확인 — 사유」 줄이면 차단하지 않는다 (TE-redunverified)' -R $r -ExpectExit 0 -ExpectSilent $true
    $teSnap = Join-Path ([System.IO.Path]::GetTempPath()) ('karina-plugin/scratch/untracked-start-ta-repo-' + ([string]$teBase).Substring(0, 7) + '.txt')
    New-Item -ItemType Directory (Split-Path -Parent $teSnap) -Force | Out-Null
    'extra.md' | Set-Content -LiteralPath $teSnap
    'x' | Set-Content (Join-Path $taRoot 'extra.md')
    try {
        $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk 'git add extra.md && ')
        Assert-Case -Name 'task-evidence: 회차 전 untracked 경고와 합쳐도 RED 누락 차단을 유지한다 (TE-redblock-untracked)' -R $r -ExpectExit 2 -ExpectContains '회차 전부터 있던 untracked 파일'
    } finally {
        Remove-Item -LiteralPath $teSnap -Force -ErrorAction SilentlyContinue
        & git -C $taRoot reset -q -- extra.md 2>$null
        Remove-Item -LiteralPath (Join-Path $taRoot 'extra.md') -Force -ErrorAction SilentlyContinue
    }
    $tePlanText = Get-Content -LiteralPath $tePlan -Raw
    ($tePlanText -replace '(?m)^> BASE: .*$', '> BASE: 0000000') | Set-Content -LiteralPath $tePlan -Encoding UTF8 -NoNewline
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence (음성): BASE log 를 못 읽으면 RED 누락은 경고로 통과 (TE-redblock-nobase)' -R $r -ExpectExit 0 -ExpectContains 'RED 줄 없음'
    ($tePlanText -replace '(?m)^> BASE: .*\r?\n', '') | Set-Content -LiteralPath $tePlan -Encoding UTF8 -NoNewline
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence (음성): plan 에 BASE 줄이 없으면 RED 누락은 경고로 통과 (TE-redblock-nobaseline)' -R $r -ExpectExit 0 -ExpectContains 'RED 줄 없음'
    $tePlanText | Set-Content -LiteralPath $tePlan -Encoding UTF8 -NoNewline
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + 'RED(구현 전): 케이스 FAIL' + "`n" + '화면(verify-karina): 보인다'))
    Assert-Case -Name 'task-evidence: 서식이 다른 화면 줄은 인용해 기대 서식을 보인다' -R $r -ExpectExit 0 -ExpectContains '화면(verify-karina): 보인다' -ExpectNotContains 'RED 줄'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + 'RED(구현 전): 케이스 FAIL' + "`n" + '화면: HEAD 참 — t1.png'))
    Assert-Case -Name 'task-evidence: RED·화면 판정 줄이 있으면 경고 없음' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + 'RED(구현 전): 케이스 FAIL' + "`n" + '화면: 묶음 대기 — T1~T3'))
    Assert-Case -Name 'task-evidence: 묶음 대기 줄은 화면 판정이 아니다 — 판정 줄 없음 경고 (TE-bundle)' -R $r -ExpectExit 0 -ExpectContains '화면 판정 줄 없음'
    Assert-Case -Name 'task-evidence: 묶음 대기 안내를 내지 않는다 (TE-bundle-nonote)' -R $r -ExpectExit 0 -ExpectNotContains '화면은 묶음 대기'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + 'RED(구현 전): 케이스 FAIL' + "`n" + '화면: T1~T6 묶음 판정으로 넘김'))
    Assert-Case -Name 'task-evidence: 「화면: T1~T6 묶음 판정으로 넘김」 도 판정 줄 없음 경고 (TE-bundle-orig)' -R $r -ExpectExit 0 -ExpectContains '화면 판정 줄 없음' -ExpectNotContains '화면은 묶음 대기'
    $r = Invoke-TaCase (New-TaCommitCmd '기능: T1-2 — 하위' $teOk)
    Assert-Case -Name 'task-evidence: 하위 ID 커밋은 RED·화면을 재지 않는다' -R $r -ExpectExit 0 -ExpectNotContains 'RED 줄'
    $r = Invoke-TaCase (New-TaCommitCmd '문서: T2 — 문서' $teOk)
    Assert-Case -Name 'task-evidence: (RED)·화면 줄이 없는 task 는 재지 않는다' -R $r -ExpectExit 0 -ExpectSilent $true
    ('# AGENTS.md' + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle '검증 결과: ok')
    Assert-Case -Name 'task-evidence: 감사 규칙이 없는 레포에서도 RED 누락을 차단' -R $r -ExpectExit 2 -ExpectContains 'RED 줄'
    & git -C $taRoot checkout -q -- AGENTS.md 2>$null
    Rename-Item -LiteralPath $tePlan -NewName 'plan-off.md'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: plan.md 가 없으면 침묵' -R $r -ExpectExit 0 -ExpectSilent $true
    Rename-Item -LiteralPath (Join-Path $taRoot 'plan-off.md') -NewName 'plan.md'

    $teCheck = Join-Path $scriptsDir '../skills/plan/scripts/check-plan.ps1'
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m $taTitle -m $teOk 2>$null
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 같은 본문을 check-plan -Base 도 RED·화면 위반으로 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'no-red-evidence T1'
    Assert-Case -Name 'task-evidence: 같은 이력에 hook 도 RED 누락을 차단한다 (사본 정합)' -R $r -ExpectExit 2 -ExpectContains 'RED 줄 없음'
    Assert-Case -Name 'task-evidence: 같은 이력에 hook 도 화면 누락을 함께 낸다 (사본 정합)' -R $r -ExpectExit 2 -ExpectContains '화면 판정 줄 없음'
    Assert-Case -Name 'task-evidence: 같은 본문을 check-plan -Base 도 화면 위반으로 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'no-screen-verdict T1'
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m '문서: 화면 일괄 판정 — T1' -m '화면: T1 HEAD 참 — t1.png' 2>$null
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + 'RED(구현 전): 케이스 FAIL'))
    Assert-Case -Name 'task-evidence: 다른 커밋의 지목 줄 「화면: T1 HEAD 참」 은 T1 판정이 아니다 (TE-tagged)' -R $r -ExpectExit 0 -ExpectContains '화면 판정 줄 없음'
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m '기능: T1 — 앞 커밋' -m ($teOk + "`n" + 'RED(구현 전): 케이스 FAIL' + "`n" + '화면: HEAD 참 — t1.png') 2>$null
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 앞 T1 커밋 본문에 RED·화면 판정이 있으면 경고 없음' -R $r -ExpectExit 0 -ExpectSilent $true
    Assert-Case -Name 'task-evidence: 그 이력을 check-plan -Base 도 통과시킨다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'no-task-commit T2' -ExpectNotContains 'T1'

    Reset-TaRepo
    $teBase = (& git -C $taRoot rev-parse HEAD 2>$null)
    ($tePlanText -replace '(?m)^> BASE: .*$', ('> BASE: ' + $teBase)) | Set-Content -LiteralPath $tePlan -Encoding UTF8 -NoNewline
    $teParen = $teOk + "`n" + 'GREEN: bot_tools_model 8 통과' + "`n" + 'RED(구현 전): 미확인 — 케이스와 구현을 한 번에 씀' + "`n" + '화면: HEAD 참 — t1.png' + "`n" + 'Acceptance: 케이스 통과 — 참'
    $r = Invoke-TaCase ('git commit -F - <<''EOF''' + "`n" + $taTitle + "`n`n" + $teParen + "`nEOF")
    Assert-Case -Name 'task-evidence: -F - heredoc 의 「RED(구현 전): 미확인 — 사유」 줄이면 차단하지 않는다 (TE-redparen)' -R $r -ExpectExit 0 -ExpectNotContains 'RED 줄'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + '- RED(구현 전): 미확인. 케이스를 구현과 같은 차례에 썼다.' + "`n" + '- 화면: HEAD 참 — t1.png'))
    Assert-Case -Name 'task-evidence: 불릿 「- RED(구현 전): 미확인.」 줄이면 차단하지 않는다 (TE-redparen-dot)' -R $r -ExpectExit 0 -ExpectNotContains 'RED 줄'
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m $taTitle -m $teParen 2>$null
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 같은 이력을 check-plan -Base 도 RED 위반 대신 red-unverified note 로 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'red-unverified T1' -ExpectNotContains 'no-red-evidence'

    Reset-TaRepo
    $teBase = (& git -C $taRoot rev-parse HEAD 2>$null)
    @('# plan', '', '## Goal', '', ('> BASE: ' + $teBase), '', '## 작업 단계', '', '### T1. 항목', '',
      '- [x] **T1-1** 항목을 더한다', '- **Files**: `src/lib.rs`', '- **화면**: 시나리오 열기 · 스크린샷 t1.png · 통과 조건 보인다', '',
      '### T2. 문서', '', '- [x] **T2-1** 문서', '- **Files**: `README.md` — `[면제 ①]` 문서') | Set-Content -LiteralPath $tePlan -Encoding UTF8
    ('# AGENTS.md' + $nl + $taRule + $nl + '- **Verify (앱 조작)**: `.claude/skills/verify-demo/`' + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    $teUnshot = $teOk + "`n" + '화면: 미촬영(HUMAN-VERIFY) · 스크린샷 t1.png · 사유 Launch 가 세 번 실패'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teUnshot)
    Assert-Case -Name 'task-evidence: 검증 스킬 레포의 시도 칸 없는 미촬영은 경고 (TE-attempt)' -R $r -ExpectExit 0 -ExpectContains '시도 칸 없음'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teUnshot + ' · 시도 karina-computer-use'))
    Assert-Case -Name 'task-evidence: 시도 칸이 있으면 경고 없음 (TE-attempt-ok)' -R $r -ExpectExit 0 -ExpectSilent $true
    foreach ($teEmpty in @('없음', '—', '-', '없음 — 도구 막힘', '없음(이 커밋 뒤 바로 재실행)')) {
        $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teUnshot + ' · 시도 ' + $teEmpty))
        Assert-Case -Name "task-evidence: 시도 칸 값이 「$teEmpty」 면 시도 없음으로 경고 (TE-attempt-empty)" -R $r -ExpectExit 0 -ExpectContains '시도 칸 없음'
    }
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teUnshot + ' · 시도 -NoProfile 재기동'))
    Assert-Case -Name 'task-evidence: - 로 시작하는 실제 시도 값은 경고 없음 (TE-attempt-dashval)' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teUnshot + ' · 시도 image-diff 재촬영'))
    Assert-Case -Name 'task-evidence: 시도 칸에 수단이 있으면 경고 없음 (TE-attempt-means)' -R $r -ExpectExit 0 -ExpectSilent $true
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + '화면: 미촬영(HUMAN-VERIFY) · 사유 기준선 흔들림 12 px bbox 1,2,3,4'))
    Assert-Case -Name 'task-evidence: 기준선 흔들림 사유는 시도 칸 없이 경고 없음 (TE-attempt-base)' -R $r -ExpectExit 0 -ExpectSilent $true
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m $taTitle -m $teUnshot 2>$null
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 같은 본문을 check-plan -Base 도 screen-unshot-attempt 로 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'screen-unshot-attempt T1'
    & git -C $taRoot reset -q --soft $teBase 2>$null
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m $taTitle -m ($teUnshot + ' · 시도 없음(이 커밋 뒤 바로 재실행)') 2>$null
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 「시도 없음(…)」 본문을 check-plan -Base 도 screen-unshot-attempt 로 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'screen-unshot-attempt T1'
    ('# AGENTS.md' + $nl + $taRule + $nl) | Set-Content (Join-Path $taRoot 'AGENTS.md')
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teUnshot)
    Assert-Case -Name 'task-evidence: Verify 줄이 없는 레포는 시도 칸 없어도 경고 없음 (TE-attempt-off)' -R $r -ExpectExit 0 -ExpectNotContains '시도 칸 없음'

    Reset-TaRepo
    $teBase = (& git -C $taRoot rev-parse HEAD 2>$null)
    @('# plan', '', '## Goal', '', ('> BASE: ' + $teBase), '', '## 작업 단계', '', '### T1. 항목', '',
      '- [x] **T1-1** 항목을 더한다', '- **Files**: `src/lib.rs`', '- **Acceptance**: `a · b` 참 (착수 0 · 기대 1) · 둘째 기준', '',
      '### T2. 문서', '', '- [x] **T2-1** 문서', '- **Files**: `README.md` — `[면제 ①]` 문서') | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $teAcc1 = $teOk + "`n" + 'Acceptance: 첫째 — 참'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teAcc1)
    Assert-Case -Name 'task-evidence: Acceptance 항목 2개에 판정 줄 1개면 경고 (TE-accept)' -R $r -ExpectExit 0 -ExpectContains 'Acceptance 판정 줄 1/2'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle 'Acceptance: 첫째 — 참')
    Assert-Case -Name 'task-evidence: 검증 기록이 없는 커밋은 Acceptance 를 재지 않는다 (TE-accept-noevidence)' -R $r -ExpectExit 0 -ExpectNotContains 'Acceptance 판정 줄'
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m $taTitle -m $teAcc1 2>$null
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 같은 이력을 check-plan -Base 도 acceptance-evidence T1 1/2 로 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'acceptance-evidence T1 1/2'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 같은 이력에 hook 도 Acceptance 1/2 경고를 낸다 (사본 정합)' -R $r -ExpectExit 0 -ExpectContains 'Acceptance 판정 줄 1/2'
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + '- Acceptance: 둘째 — 참'))
    Assert-Case -Name 'task-evidence: 앞 T1 커밋과 합쳐 판정 줄이 항목 수면 경고 없음 (TE-accept-ok)' -R $r -ExpectExit 0 -ExpectSilent $true

    Reset-TaRepo
    $teBase = (& git -C $taRoot rev-parse HEAD 2>$null)
    $teOrigin = @('# plan', '', '## Goal', '', ('> BASE: ' + $teBase), '', '## 작업 단계', '', '### T1. 항목', '',
      '- [x] **T1-1** 항목을 옮긴다', '- **Files**: `src/lib.rs`', '- **원본**: `upstream/lib.rs` — 옮김', '',
      '### T2. 문서', '', '- [x] **T2-1** 문서', '- **Files**: `README.md` — `[면제 ①]` 문서', '', '## Progress Log', '')
    ($teOrigin + @('- 판정: T1 원본 목록 대신 표를 썼다 — 더 단순 — 근거: 없음 — 틀리면: 재작업')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 원본 줄 task 의 근거 없는 「대신」 판정 줄은 경고 (TE-origin)' -R $r -ExpectExit 0 -ExpectContains '원본 이탈 판정 줄 근거 없음'
    Assert-Case -Name 'task-evidence: 원본 이탈 항목은 plan.md 근거 칸 수정을 처방한다 (TE-origin-fix)' -R $r -ExpectExit 0 -ExpectContains '보충 커밋 본문은 읽지 않는다'
    Assert-Case -Name 'task-evidence: 원본 이탈 항목뿐이면 보충 커밋을 권하지 않는다 (TE-origin-noamend)' -R $r -ExpectExit 0 -ExpectNotContains '--allow-empty'
    Assert-Case -Name 'task-evidence: 원본 이탈 항목뿐이어도 비차단 고지는 남긴다 (TE-origin-notice)' -R $r -ExpectExit 0 -ExpectContains '커밋을 막지 않습니다'
    $teOriginAcc = @($teOrigin | ForEach-Object { if ($_ -like '- **원본**:*') { $_; '- **Acceptance**: `a · b` 참 (착수 0 · 기대 1) · 둘째 기준' } else { $_ } })
    ($teOriginAcc + @('- 판정: T1 원본 목록 대신 표를 썼다 — 더 단순 — 근거: 없음 — 틀리면: 재작업')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle ($teOk + "`n" + 'Acceptance: 첫째 — 참'))
    Assert-Case -Name 'task-evidence: 다른 항목과 섞이면 보충 커밋 처방을 유지한다 (TE-origin-mixed)' -R $r -ExpectExit 0 -ExpectContains '--allow-empty'
    ($teOrigin + @('- 판정: T1 원본 목록 대신 표를 썼다 — 더 단순 — 근거: 없음 — 틀리면: 재작업')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    & git -C $taRoot -c user.email=t@t -c user.name=t commit -q --allow-empty -m $taTitle -m $teOk 2>$null
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 같은 plan 을 check-plan -Base 도 origin-unjustified T1 로 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
    ($teOrigin + @('- 판정: T1 원본 목록 대신 표를 썼다 — 원본 API 없음 — 근거: `cargo build` → error E0425 — 틀리면: 재작업')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 근거 칸에 명령 출력이 있으면 원본 이탈 경고 없음 (TE-origin-ok)' -R $r -ExpectExit 0 -ExpectSilent $true
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 그 plan 을 check-plan -Base 도 origin-unjustified 없이 낸다 (사본 정합)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectNotContains 'origin-unjustified'
    (($teOrigin | Where-Object { $_ -notlike '- **원본**:*' }) + @('- 판정: T1 원본 목록 대신 표를 썼다 — 더 단순 — 근거: 없음 — 틀리면: 재작업')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 원본 줄이 없는 task 의 「대신」 판정 줄은 재지 않는다 (TE-origin-none)' -R $r -ExpectExit 0 -ExpectSilent $true
    ($teOrigin + @('- 판정: T1 원본의 수 꼬리는 빼고 잰다 — 근거: `ActivityItem` 필드 — 틀리면: 재작업')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 원본 줄 task 의 근거 없는 「빼고」 판정 줄도 경고 (TE-origin-omit)' -R $r -ExpectExit 0 -ExpectContains '원본 이탈 판정 줄 근거 없음'
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 같은 plan 을 check-plan -Base 도 origin-unjustified T1 로 낸다 (사본 정합 · 빼고)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'origin-unjustified T1'
    ($teOrigin + @('- 판정: 원본 출처 팝오버는 옮기지 않음 — 미리보기가 늘 빔 — 근거: src/detail.rs access_rows — 틀리면: 팝오버 추가')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 작업 번호 없이 시작하는 근거 없는 원본 이탈 판정 줄도 경고 (TE-origin-untagged)' -R $r -ExpectExit 0 -ExpectContains '원본 이탈 판정 줄 근거 없음'
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 같은 plan 을 check-plan -Base 도 origin-unjustified untagged 로 낸다 (TE-origin-untagged-parity)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectContains 'origin-unjustified untagged'
    ($teOrigin + @('- 판정: T2 원본 목록 대신 표 — 근거: 없음 — 틀리면: 재작업', '- 판정(정정): D1 원본 목록 대신 표 — 근거: 없음')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 다른 task 번호·D 지목으로 시작하는 판정 줄은 원본 이탈로 세지 않는다 (TE-origin-scope)' -R $r -ExpectExit 0 -ExpectNotContains '원본 이탈 판정 줄 근거 없음'
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 같은 plan 을 check-plan -Base 도 origin-unjustified 없이 낸다 (TE-origin-scope-parity)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectNotContains 'origin-unjustified'
    ($teOrigin + @('- 판정: T1 원본 메뉴 대신 버튼 — 근거: Orca a.tsx `n === 0 → null` — 틀리면: 재작업')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 근거 칸의 코드 인용 속 화살표는 출력 근거가 아니다 (TE-origin-code-arrow)' -R $r -ExpectExit 0 -ExpectContains '원본 이탈 판정 줄 근거 없음'
    ($teOrigin + @('```text', '- 판정: T1 원본 목록 대신 표를 썼다 — 더 단순 — 근거: 없음 — 틀리면: 재작업', '```')) | Set-Content -LiteralPath $tePlan -Encoding UTF8
    $r = Invoke-TaCase (New-TaCommitCmd $taTitle $teOk)
    Assert-Case -Name 'task-evidence: 코드 펜스 안의 예시 판정 줄은 재지 않는다 (TE-origin-fence)' -R $r -ExpectExit 0 -ExpectSilent $true
    $teCp = (& pwsh -NoProfile -File $teCheck $tePlan -Base $teBase 2>&1) -join ' '; $teCpCode = $LASTEXITCODE
    Assert-Case -Name 'task-evidence: 그 plan 을 check-plan -Base 도 origin-unjustified 없이 낸다 (사본 정합 · 펜스)' -R @{ code = $teCpCode; out = "cp=$teCp" } -ExpectExit 1 -ExpectNotContains 'origin-unjustified'
} finally {
    if (Test-Path $taRoot) { Remove-Item $taRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

$utMark = '회차 전부터 있던 untracked 파일'
$utScratch = Join-Path ([System.IO.Path]::GetTempPath()) 'karina-plugin/scratch'
New-Item -ItemType Directory $utScratch -Force | Out-Null
$utTop = Join-Path $work ('ut-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$utSnaps = @()
try {
    New-Item -ItemType Directory (Join-Path $utTop 'sub/docs') -Force | Out-Null
    New-Item -ItemType Directory (Join-Path $utTop 'docs') -Force | Out-Null
    'x' | Set-Content (Join-Path $utTop 'README.md')
    & git -C $utTop init -q 2>$null
    & git -C $utTop add -A 2>$null
    & git -C $utTop -c user.email=t@t -c user.name=t commit -q -m 'init' 2>$null
    $utSha = ((& git -C $utTop rev-parse HEAD) | Out-String).Trim().Substring(0, 7)
    ("# plan`n`n## Goal`n`n> BASE: $utSha`n") | Set-Content (Join-Path $utTop 'plan.md')
    'old' | Set-Content (Join-Path $utTop 'docs/release.md')
    $utSnap = Join-Path $utScratch ('untracked-start-' + (Split-Path -Leaf $utTop) + '-' + $utSha + '.txt')
    "docs/release.md`nplan.md" | Set-Content $utSnap
    $utSnaps += $utSnap
    function Invoke-UtCase([string]$Command, [string]$Cwd) {
        $json = @{ hook_event_name = 'PreToolUse'; tool_name = 'Bash'; cwd = $Cwd; tool_input = @{ command = $Command } } | ConvertTo-Json -Compress
        Push-Location $Cwd
        try { return (Invoke-Hook 'guard-bash.ps1' $json) } finally { Pop-Location }
    }

    $r = Invoke-UtCase 'git add docs && git commit -m "정리: 문서"' $utTop
    Assert-Case -Name 'untracked-start: 같은 명령의 git add docs 가 회차 전 untracked 를 담으면 경고 (UT-add)' -R $r -ExpectExit 0 -ExpectContains $utMark
    Assert-Case -Name 'untracked-start: 경고가 파일 이름과 rm --cached 를 안내 (UT-add-hint)' -R $r -ExpectExit 0 -ExpectContains 'git rm --cached docs/release.md'
    & git -C $utTop add docs/release.md 2>$null
    $r = Invoke-UtCase 'git commit -m "기능: 항목"' $utTop
    Assert-Case -Name 'untracked-start: 이미 stage 된 회차 전 untracked 도 경고 (UT-staged)' -R $r -ExpectExit 0 -ExpectContains $utMark
    & git -C $utTop reset -q 2>$null
    'new' | Set-Content (Join-Path $utTop 'docs/new.md')
    Remove-Item (Join-Path $utTop 'docs/release.md') -Force
    $r = Invoke-UtCase 'git add docs && git commit -m "정리: 문서"' $utTop
    Assert-Case -Name 'untracked-start (음성): 스냅숏 밖 새 파일만이면 침묵 (UT-new)' -R $r -ExpectExit 0 -ExpectNotContains $utMark
    'old' | Set-Content (Join-Path $utTop 'docs/release.md')
    ("# plan`n`n## Goal`n`n> BASE: 0000000`n") | Set-Content (Join-Path $utTop 'plan.md')
    $r = Invoke-UtCase 'git add docs && git commit -m "정리: 문서"' $utTop
    Assert-Case -Name 'untracked-start (음성): 그 BASE 의 스냅숏 파일이 없으면 침묵 (UT-nosnap)' -R $r -ExpectExit 0 -ExpectNotContains $utMark
    "# plan`n" | Set-Content (Join-Path $utTop 'plan.md')
    $r = Invoke-UtCase 'git add docs && git commit -m "정리: 문서"' $utTop
    Assert-Case -Name 'untracked-start (음성): plan 에 BASE 가 없으면 침묵 (UT-nobase)' -R $r -ExpectExit 0 -ExpectNotContains $utMark

    $utSub = Join-Path $utTop 'sub'
    ("# plan`n`n## Goal`n`n> BASE: $utSha`n") | Set-Content (Join-Path $utSub 'plan.md')
    'old' | Set-Content (Join-Path $utSub 'docs/r.md')
    $utSubSnap = Join-Path $utScratch ('untracked-start-sub-' + $utSha + '.txt')
    $utSubBackup = $null
    if (Test-Path -LiteralPath $utSubSnap) { $utSubBackup = Get-Content -LiteralPath $utSubSnap -Raw }
    "docs/r.md" | Set-Content $utSubSnap
    try {
        $r = Invoke-UtCase 'git add docs && git commit -m "정리: 문서"' $utSub
        Assert-Case -Name 'untracked-start: 하위 폴더 plan 의 스냅숏 경로를 최상위 기준으로 맞춰 경고 (UT-subdir)' -R $r -ExpectExit 0 -ExpectContains $utMark
    } finally {
        if ($null -ne $utSubBackup) { Set-Content -LiteralPath $utSubSnap -Value $utSubBackup -NoNewline } else { Remove-Item -LiteralPath $utSubSnap -Force -ErrorAction SilentlyContinue }
    }
} finally {
    foreach ($s in $utSnaps) { Remove-Item -LiteralPath $s -Force -ErrorAction SilentlyContinue }
    if (Test-Path $utTop) { Remove-Item $utTop -Recurse -Force -ErrorAction SilentlyContinue }
}
}
}

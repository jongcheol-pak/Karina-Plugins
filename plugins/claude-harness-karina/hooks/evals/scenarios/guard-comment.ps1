if (Test-HookSelected @('guard-comment', 'guard-harness')) {

$gc = Join-Path $work 'gcproj'; New-Item -ItemType Directory $gc -Force | Out-Null
$gcSeq = 0
function Invoke-GcEdit {
    param([string]$Name, [string]$Old, [string]$New, [string]$Session = '')
    $script:gcSeq++
    $sid = if ($Session) { $Session } else { "gc-$($script:gcSeq)" }
    $j = @{ session_id = $sid; tool_name = 'Edit'; cwd = $gc; tool_input = @{ file_path = (Join-Path $gc $Name); old_string = $Old; new_string = $New } } | ConvertTo-Json -Compress -Depth 5
    return (Invoke-Hook 'guard-harness.ps1' $j)
}
function Invoke-GcWrite {
    param([string]$Path, [string]$Content, [string]$Session = '')
    $script:gcSeq++
    $sid = if ($Session) { $Session } else { "gc-$($script:gcSeq)" }
    $j = @{ session_id = $sid; tool_name = 'Write'; cwd = $gc; tool_input = @{ file_path = $Path; content = $Content } } | ConvertTo-Json -Compress -Depth 5
    return (Invoke-Hook 'guard-harness.ps1' $j)
}
$gcBlock = '[HARNESS] BLOCKED: 새 주석을 더하는 편집을 막습니다'

$r = Invoke-GcEdit 'line.rs' 'fn a() {}' "// 섹션의 첫 행인가`nfn a() {}" 'gc-retry'
Assert-Case -Name "guard-comment: 줄 주석을 더한 Edit 첫 시도는 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
Assert-Case -Name "guard-comment: 차단 사유가 예외 목록과 다시 내도 통과하지 않음을 낸다" -R $r -ExpectExit 2 -ExpectContains '같은 편집을 다시 내도 통과하지 않습니다'
Assert-Case -Name "guard-comment: 차단 사유가 낡은 옛 주석을 고치거나 지우라고 안내한다" -R $r -ExpectExit 2 -ExpectContains '새 주석만 빼고 낡은 주석을 남기지 마세요'
Assert-Case -Name "guard-comment: 새 주석 차단 메시지가 보존 등록·rationale 선작성을 안내한다" -R $r -ExpectExit 2 -ExpectContains 'Comment (보존) 경로에 그 파일을 등록한 뒤, 근거 포인터 주석이면 가리키는 .md 문서를 먼저 만든'
Assert-Case -Name "guard-comment: 차단 사유가 막힌 줄만 빼고 같은 내용으로 다시 내라고 안내한다 (GC-resubmit)" -R $r -ExpectExit 2 -ExpectContains '막힌 주석 줄만 빼고 나머지는 같은 내용으로 다시 내세요'
Assert-Case -Name "guard-comment: 감사·라이브러리 없는 .rs 차단은 doc 통과 예외 없음을 낸다 (GC-criterion-none)" -R $r -ExpectExit 2 -ExpectContains 'doc 통과 예외(레포 감사·라이브러리 공개 항목)가 없어'
$r = Invoke-GcEdit 'many.rs' 'fn m() {}' "// 하나`n// 둘`n// 셋`n// 넷`n// 다섯`nfn m() {}"
Assert-Case -Name "guard-comment: 막힌 줄이 미리보기 3줄을 넘으면 남은 줄 수를 낸다 (GC-preview-more)" -R $r -ExpectExit 2 -ExpectContains '외 2줄'

$r = Invoke-GcEdit 'doc.rs' 'pub fn b() {}' "/// 그 모니터 작업 영역 가운데.`npub fn b() {}"
Assert-Case -Name "guard-comment: doc 주석(///) 추가도 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
Assert-Case -Name "guard-comment: 차단 사유가 원본 심볼 대응을 doc 주석 대신 커밋 본문으로 안내한다" -R $r -ExpectExit 2 -ExpectContains '원본 심볼 대응(원본 X)은 doc 주석 대신 커밋 본문에'
$gcRep1 = Invoke-GcEdit 'rep.rs' 'fn r() {}' "// 반복 차단`nfn r() {}" 'gc-repeat'
$gcRep2 = Invoke-GcEdit 'rep.rs' 'fn r() {}' "// 반복 차단`nfn r() {}" 'gc-repeat'
$gcRep3 = Invoke-GcEdit 'rep.rs' 'fn r() {}' "// 반복 차단`nfn r() {}" 'gc-repeat'
Assert-Case -Name "repeat-notice: guard-comment 같은 세션 2회째는 안내 없음" -R $gcRep2 -ExpectExit 2 -ExpectNotContains '회째'
Assert-Case -Name "repeat-notice: guard-comment 같은 세션 3회째는 '3회째' 안내 · 차단 유지" -R $gcRep3 -ExpectExit 2 -ExpectContains 'guard-comment 차단 3회째'
$multiEdits = @(@{ old_string = 'const a = 0;'; new_string = 'const a = 1;' }, @{ old_string = 'const b = 2;'; new_string = "// 설명`nconst b = 2;" })
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'gc-multi'; tool_name = 'MultiEdit'; cwd = $gc; tool_input = @{ file_path = (Join-Path $gc 'multi.ts'); edits = $multiEdits } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "guard-comment: MultiEdit 둘째 편집 쌍의 주석도 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'block.cs' 'int x = 1;' "/* 첫 줄`n * 둘째 줄`n * 셋째 줄 */`nint x = 1;"
Assert-Case -Name "guard-comment: 블록 주석은 블록 안 줄까지 센다" -R $r -ExpectExit 2 -ExpectContains '주석 3줄'
$r = Invoke-GcEdit 'tool.ps1' '$a = 1' "# 설명`n`$a = 1"
Assert-Case -Name "guard-comment: .ps1 # 주석도 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
Assert-Case -Name "guard-comment: doc 언어가 아닌 파일의 차단에는 doc 통과 기준 줄이 없다 (GC-criterion-nondoc)" -R $r -ExpectExit 2 -ExpectNotContains '통과 기준(doc)'
$r = Invoke-GcEdit 'word.ts' 'const r = 1;' "// 이 region 좌표는 화면 기준`nconst r = 1;"
Assert-Case -Name "guard-comment: 지시문 낱말이 본문 중간에 있으면 제외하지 않는다" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'requires.cs' 'int p = 0;' "// Requires admin rights to open the port`nint p = 0;"
Assert-Case -Name "guard-comment: Requires 로 시작하는 일반 주석은 .ps1 지시문이 아니다" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'region.ts' 'let q = 0;' "// region of interest is the visible rect`nlet q = 0;"
Assert-Case -Name "guard-comment: region 으로 시작하는 일반 주석은 접기 지시문이 아니다" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'go.py' 'v = 0' "# go: 이 값은 첫 화면 기준`nv = 0"
Assert-Case -Name "guard-comment: .py 의 go: 로 시작하는 주석은 Go 지시문이 아니다" -R $r -ExpectExit 2 -ExpectContains $gcBlock

$r = Invoke-GcEdit 'ps_directive.ps1' '$z = 0' "#Requires -Version 7`n#region Helpers`n#endregion`n`$z = 0"
Assert-Case -Name "guard-comment: .ps1 의 #Requires·#region 지시문은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'mod.psm1' '$m = 1' "# 설명`n`$m = 1"
Assert-Case -Name "guard-comment: .psm1 # 주석 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'man.psd1' '@{ A = 1 }' "<# 첫 줄`n 둘째 줄`n 셋째 줄 #>`n@{ A = 1 }"
Assert-Case -Name "guard-comment: .psd1 <# #> 블록은 블록 안 줄까지 센다" -R $r -ExpectExit 2 -ExpectContains '주석 3줄'
$r = Invoke-GcEdit 'conf.yaml' 'a: 1' "# 설명`na: 1"
Assert-Case -Name "guard-comment: .yaml # 주석 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'ci.yml' 'on: push' "# 설명`non: push"
Assert-Case -Name "guard-comment: .yml # 주석 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'cfg.toml' 'a = 1' "# 설명`na = 1"
Assert-Case -Name "guard-comment: .toml # 주석 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'lint.yaml' 'b: 1' "# yamllint 규칙은 느슨하게 둔다`nb: 1"
Assert-Case -Name "guard-comment: .yaml 의 yamllint 로 시작하는 일반 주석은 지시문이 아니다" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'ps_directive.psm1' '$z = 0' "#Requires -Version 7`n#region Helpers`n#endregion`n`$z = 0"
Assert-Case -Name "guard-comment: .psm1 의 #Requires·#region 지시문은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcWrite (Join-Path $gc 'lic.yaml') "# SPDX-License-Identifier: MIT`nc: 1"
Assert-Case -Name "guard-comment: .yaml 라이선스 줄만 있는 Write 는 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'color.toml' 'a = 1' "a = 1`ncolor = `"#000`""
Assert-Case -Name "guard-comment: .toml 문자열 속 # 은 주석이 아니다" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcWrite (Join-Path $gc 'cloud.yaml') "#cloud-config`n# yaml-language-server: `$schema=./s.json`n# yamllint disable-line rule:line-length`n# yamllint enable`nd: 1"
Assert-Case -Name "guard-comment: .yaml 의 cloud-config·yaml-language-server·yamllint 지시문은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcWrite (Join-Path $gc 'schema.toml') "#:schema ./s.json`ne = 1"
Assert-Case -Name "guard-comment: .toml 의 #:schema 지시문은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'go_directive.go' 'var w = 0' "//go:generate stringer -type=W`n// #region A`n// #endregion`nvar w = 0"
Assert-Case -Name "guard-comment: // 계열의 //go:·// #region 지시문은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'move.rs' "// 기존 설명`nfn a() {}" "fn b() {}`n// 기존 설명"
Assert-Case -Name "guard-comment: 옮기기만 한 주석은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'lint.ts' 'f();' "// eslint-disable-next-line`n// @ts-ignore`n// prettier-ignore`nf();"
Assert-Case -Name "guard-comment: 린트·포매터 지시문만 더하면 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcWrite (Join-Path $gc 'head.sh') "#!/usr/bin/env bash`n# SPDX-License-Identifier: MIT`necho hi"
Assert-Case -Name "guard-comment: shebang·라이선스 줄만 있는 Write 는 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'note.md' '본문' "<!-- 메모 -->`n본문"
Assert-Case -Name "guard-comment: 문서 HTML 주석은 대상이 아니다" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'ptr.c' 'int y;' "int y;`n*ptr = 1;"
Assert-Case -Name "guard-comment: 블록 밖 * 시작 줄은 주석이 아니다" -R $r -ExpectExit 0 -ExpectSilent $true
$r = Invoke-GcEdit 'code.rs' 'let x = 1;' "let x = 1;`nlet y = 2;"
Assert-Case -Name "guard-comment: 주석 없는 편집은 통과" -R $r -ExpectExit 0 -ExpectSilent $true

$r = Invoke-GcWrite (Join-Path $gc 'new.py') "# 설명`nx = 1" 'gc-newwrite'
Assert-Case -Name "guard-comment: 새 파일 Write 의 새 주석도 차단한다 — 커밋 게이트가 없다 (GC-newwrite)" -R $r -ExpectExit 2 -ExpectContains $gcBlock
Assert-Case -Name "guard-comment: 새 파일 Write 차단은 파일 전체의 주석을 센다 (GC-newwrite-count)" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
Assert-Case -Name "guard-comment: 새 파일 Write 차단은 걸린 줄을 미리 보인다 (GC-newwrite-preview)" -R $r -ExpectExit 2 -ExpectContains '# 설명'
Assert-Case -Name "guard-comment: 새 파일 Write 차단은 파일을 새로 짜지 말고 그 줄만 빼라고 안내한다 (GC-newwrite-how)" -R $r -ExpectExit 2 -ExpectContains '같은 content 에서 아래 줄만 지웁니다'
$gcEvents = Join-Path $env:USERPROFILE ('.claude/.state/hook-events/' + (Get-Date).ToString('yyyy-MM') + '.jsonl')
$gcWarnRows = @(if (Test-Path -LiteralPath $gcEvents) { Get-Content -LiteralPath $gcEvents | Where-Object { $_.Contains('"hook":"guard-comment"') -and $_.Contains('"session_id":"gc-newwrite"') } })
Assert-Case -Name "guard-comment: 새 파일 Write 차단은 hook-events 에 block 으로 남는다 (GC-newwrite-event)" -R @{ code = 0; out = ('rows=' + $gcWarnRows.Count + ' ' + ($gcWarnRows -join ' ')) } -ExpectExit 0 -ExpectContains '"decision":"block"' -ExpectNotContains '"decision":"warn"'
$r = Invoke-GcEdit 'absent.py' 'x = 1' "# 설명`nx = 1"
Assert-Case -Name "guard-comment: 디스크에 없는 파일의 Edit 는 그대로 차단한다 (GC-newedit)" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$gcExisting = Join-Path $gc 'existing.go'
[System.IO.File]::WriteAllText($gcExisting, "// 기존 설명`nvar a = 1", [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcWrite $gcExisting "// 기존 설명`n// 새 설명`nvar a = 1"
Assert-Case -Name "guard-comment: 기존 파일 Write 는 새로 더한 주석만 센다" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
$r = Invoke-GcWrite $gcExisting "// 기존 설명`nvar a = 1`nvar b = 2"
Assert-Case -Name "guard-comment: 기존 파일 Write 의 원래 주석은 다시 막지 않는다" -R $r -ExpectExit 0 -ExpectSilent $true

$gcTempFile = Join-Path ([System.IO.Path]::GetTempPath()) 'karina-gc-scratch.py'
$r = Invoke-GcWrite $gcTempFile "# 스크래치 설명`nx = 1"
Assert-Case -Name "guard-comment: 시스템 임시 폴더 아래 파일은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
$gcKeep = Join-Path $env:LOCALAPPDATA 'karina-plugin'
$r = Invoke-GcWrite (Join-Path $gcKeep 'scratch\gc-probe\probe.py') "# 설명`nx = 1"
Assert-Case -Name "guard-comment: 보관 루트 scratch 아래 파일은 통과" -R $r -ExpectExit 0 -ExpectSilent $true
foreach ($sub in 'scratchx\probe.py', 'scratch\..\backup\probe.py', 'backup\probe.py', 'verify\probe.py') {
    $r = Invoke-GcWrite (Join-Path $gcKeep $sub) "# 설명`nx = 1"
    Assert-Case -Name "guard-comment: 보관 루트의 $sub 는 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
}

function New-GcRepo([string]$Name, [hashtable]$Files, [switch]$GitFile) {
    $d = Join-Path $gc $Name
    New-Item -ItemType Directory -Force -Path $d | Out-Null
    if ($GitFile) { [System.IO.File]::WriteAllText((Join-Path $d '.git'), 'gitdir: elsewhere') } else { New-Item -ItemType Directory -Force -Path (Join-Path $d '.git') | Out-Null }
    foreach ($k in $Files.Keys) {
        $p = Join-Path $d $k
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $p) | Out-Null
        [System.IO.File]::WriteAllText($p, [string]$Files[$k], [System.Text.UTF8Encoding]::new($false))
    }
    return $d
}
function Invoke-GcEditAt {
    param([string]$Path, [string]$Old, [string]$New, [string]$Session = '')
    $script:gcSeq++
    $sid = if ($Session) { $Session } else { "gc-$($script:gcSeq)" }
    $j = @{ session_id = $sid; tool_name = 'Edit'; cwd = (Split-Path -Parent $Path); tool_input = @{ file_path = $Path; old_string = $Old; new_string = $New } } | ConvertTo-Json -Compress -Depth 5
    return (Invoke-Hook 'guard-harness.ps1' $j)
}
$gcAuditAgents = "# A`n`n- **Test (감사)**: ``cargo test --lib -- doc_audit`` · 증가: ``^\s*pub(\([^)]*\))?\s+((async|unsafe|const|extern)\s+)*(fn|struct|enum|trait|const|static|type|mod|union)\b`` · 경로: ``*.rs```n"
$gcAudit = New-GcRepo 'audit' @{ 'Cargo.toml' = "[package]`nname = `"a`"`npublish = false`n"; 'src/lib.rs' = ''; 'src/q.rs' = "pub enum FollowUp {}`n"; 'AGENTS.md' = $gcAuditAgents }
$gcApp = New-GcRepo 'app' @{ 'Cargo.toml' = "[package]`nname = `"b`"`npublish = false`n"; 'src/lib.rs' = ''; 'src/x.rs' = "pub fn run() {}`n" }
$gcLib = New-GcRepo 'lib' @{ 'Cargo.toml' = "[package]`nname = `"c`"`n[lib]`n"; 'src/lib.rs' = "pub fn api() {}`nfn inner() {}`npub(crate) fn mid() {}`n"; 'docs/x.md' = '문서' }
$gcTs = New-GcRepo 'tslib' @{ 'package.json' = '{ "name": "t" }'; 'index.ts' = "export function f() {}`n" }
$gcCs = New-GcRepo 'cslib' @{ 'L.csproj' = '<Project><PropertyGroup><OutputType>Library</OutputType></PropertyGroup></Project>'; 'A.cs' = "public class A {}`n" }
$gcWt = New-GcRepo 'wt' @{ 'docs/rule.md' = '규칙'; 'tool.ps1' = "`$x = 1`n" } -GitFile
$gcKeep = New-GcRepo 'keep' @{ 'AGENTS.md' = "# K`n`n- **Comment (보존)**: ``.`` · 경로: ``scripts/head.ps1```n"; 'scripts/head.ps1' = "`$h = 1`n"; 'scripts/other.ps1' = "`$o = 1`n" }
$gcOld = Join-Path $gc 'olddoc.rs'
[System.IO.File]::WriteAllText($gcOld, "/// 옛 설명`nfn o() {}`n", [System.Text.UTF8Encoding]::new($false))

$r = Invoke-GcEdit 'retry2.rs' 'fn a() {}' "// 섹션의 첫 행인가`nfn a() {}" 'gc-retry2'
$r = Invoke-GcEdit 'retry2.rs' 'fn a() {}' "// 섹션의 첫 행인가`nfn a() {}" 'gc-retry2'
Assert-Case -Name "guard-comment: 같은 편집 두 번째도 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt (Join-Path $gcAudit 'src/q.rs') 'pub enum FollowUp {}' "/// 작업 중 보낸 메시지가 가는 곳.`n#[derive(Clone)]`npub enum FollowUp {}"
Assert-Case -Name "guard-comment: 감사 레포 pub enum 위 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/h.rs'), "fn helper() {}`n")
$r = Invoke-GcEditAt (Join-Path $gcAudit 'src/h.rs') 'fn helper() {}' "/// 감사 대상이 아닌 비공개 함수.`nfn helper() {}"
Assert-Case -Name "guard-comment: 감사 레포 비공개 fn 위 /// 차단" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
Assert-Case -Name "guard-comment: 감사 레포 차단 사유에 그 파일의 감사 정규식과 줄을 통과 기준으로 낸다 (GC-criterion-audit)" -R $r -ExpectExit 2 -ExpectContains '레포 감사 정규식 `^\s*pub(\([^)]*\))?\s+'
Assert-Case -Name "guard-comment: 감사 통과 기준 줄이 AGENTS.md 줄 번호와 막히는 대상을 낸다 (GC-criterion-audit-line)" -R $r -ExpectExit 2 -ExpectContains 'AGENTS.md:3) 위 doc 만 통과합니다 — 그 밖의 비공개 fn·필드·trait 메서드 위 doc 과 (원본 X) doc 은 막힙니다'
$gcNoTa = Join-Path $work 'gc-no-task-audit'; New-Item -ItemType Directory $gcNoTa -Force | Out-Null
Copy-Item (Join-Path $scriptsDir '*') $gcNoTa -Recurse -Force -Exclude 'guard-task-audit.ps1'
if (Test-Path -LiteralPath (Join-Path $gcNoTa 'guard-task-audit.ps1')) { throw 'guard-comment 사본에 guard-task-audit.ps1 이 남았다 — 전제 깨짐' }
$gcNoTaExe = Join-Path $gcNoTa 'guard-harness.ps1'
$gcNoTaJson = { param($p, $o, $n) @{ session_id = "gc-nota-$($script:gcSeq++)"; tool_name = 'Edit'; cwd = (Split-Path -Parent $p); tool_input = @{ file_path = $p; old_string = $o; new_string = $n } } | ConvertTo-Json -Compress -Depth 5 }
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/q2.rs'), "pub enum Mode {}`n")
$r = Invoke-Hook $gcNoTaExe (& $gcNoTaJson (Join-Path $gcAudit 'src/q2.rs') 'pub enum Mode {}' "/// 작업 모드.`npub enum Mode {}") -Process
Assert-Case -Name "guard-comment: guard-task-audit.ps1 없는 사본에서도 감사 레포 pub enum 위 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/h2.rs'), "fn helper2() {}`n")
$r = Invoke-Hook $gcNoTaExe (& $gcNoTaJson (Join-Path $gcAudit 'src/h2.rs') 'fn helper2() {}' "/// 감사 대상이 아닌 비공개 함수.`nfn helper2() {}") -Process
Assert-Case -Name "guard-comment: guard-task-audit.ps1 없는 사본에서도 감사 레포 비공개 fn 위 /// 차단" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/dup.rs'), "/// # Errors`npub fn a() {}`nfn helper() {}`n")
$r = Invoke-GcEditAt (Join-Path $gcAudit 'src/dup.rs') 'fn helper() {}' "/// # Errors`nfn helper() {}"
Assert-Case -Name "guard-comment: 같은 문구 사본: 비공개 fn 위 /// 차단(첫 사본은 pub fn 위)" -R $r -ExpectExit 2 -ExpectContains $gcBlock
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/dup2.rs'), "/// 내부 설명`nfn first() {}`npub fn api() {}`n")
$r = Invoke-GcEditAt (Join-Path $gcAudit 'src/dup2.rs') 'pub fn api() {}' "/// 내부 설명`npub fn api() {}"
Assert-Case -Name "guard-comment: 같은 문구 사본: pub fn 위 /// 통과(첫 사본은 비공개 fn 위)" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/attr.rs'), "pub struct S;`n")
$r = Invoke-GcEditAt (Join-Path $gcAudit 'src/attr.rs') 'pub struct S;' "/// 계약.`n#[derive(`n    Debug,`n)]`npub struct S;"
Assert-Case -Name "guard-comment: 여러 줄 속성 #[derive(…)] 뒤 pub struct 위 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/attr1.rs'), "pub struct T;`n")
$r = Invoke-GcEditAt (Join-Path $gcAudit 'src/attr1.rs') 'pub struct T;' "/// 계약.`n#[derive(Debug)]`npub struct T;"
Assert-Case -Name "guard-comment: 단일 줄 속성 뒤 pub struct 위 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$gcTest = New-GcRepo 'testdoc' @{ 'Cargo.toml' = "[package]`nname = `"t`"`npublish = false`n"; 'src/lib.rs' = ''; 'src/t.rs' = "#[test]`nfn t_one() {}`n"; 'src/d.rs' = "#[derive(Debug)]`nstruct P;`n"; 'AGENTS.md' = "# T`n`n- **Test (감사)**: ``cargo test --lib -- test_doc_audit`` · 증가: ``^\s*#\[(tokio::)?test\]`` · 경로: ``*.rs```n" }
$r = Invoke-GcEditAt (Join-Path $gcTest 'src/t.rs') "#[test]`nfn t_one() {}" "/// 시험 설명.`n#[test]`nfn t_one() {}"
Assert-Case -Name "guard-comment: 시험 doc 감사 선언 레포의 #[test] 위 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcTest 'src/d.rs') "#[derive(Debug)]`nstruct P;" "/// 비공개 구조체 설명.`n#[derive(Debug)]`nstruct P;"
Assert-Case -Name "guard-comment: 시험 doc 감사 선언 레포의 #[derive] 비공개 struct 위 /// 차단" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
[System.IO.File]::WriteAllText((Join-Path $gcApp 'src/t2.rs'), "#[test]`nfn t_two() {}`n")
$r = Invoke-GcEditAt (Join-Path $gcApp 'src/t2.rs') "#[test]`nfn t_two() {}" "/// 시험 설명.`n#[test]`nfn t_two() {}"
Assert-Case -Name "guard-comment: 감사 선언 없는 레포의 #[test] 위 /// 차단" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/multi.rs'), "/// 표지`nfn first() {}`nfn gap() {}`npub fn api() {}`n")
$gcMultiDup = @(@{ old_string = 'fn gap() {}'; new_string = "fn gap() {}`nfn gap2() {}" }, @{ old_string = 'pub fn api() {}'; new_string = "/// 표지`npub fn api() {}" })
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'gc-mdup'; tool_name = 'MultiEdit'; cwd = $gcAudit; tool_input = @{ file_path = (Join-Path $gcAudit 'src/multi.rs'); edits = $gcMultiDup } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "guard-comment: MultiEdit: 첫 사본은 비공개 fn 위인 파일에서 앞 쌍이 위쪽 줄 수를 늘린 뒤 뒤 쌍이 pub fn 위에 단 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gcAudit 'src/ra.rs'), "#[x]`npub fn a() {}`n#[x]`nfn b() {}`n")
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'gc-ra'; tool_name = 'Edit'; cwd = $gcAudit; tool_input = @{ file_path = (Join-Path $gcAudit 'src/ra.rs'); old_string = '#[x]'; new_string = "/// 표시`n#[x]"; replace_all = $true } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "guard-comment: replace_all: 같은 쌍이 pub fn(위쪽)과 비공개 fn(아래쪽) 두 자리에 /// 를 넣으면 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/lib.rs') 'pub fn api() {}' "/// 공개 계약.`npub fn api() {}"
Assert-Case -Name "guard-comment: 라이브러리 크레이트 pub fn 위 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/lib.rs') 'fn inner() {}' "/// 내부 설명.`nfn inner() {}"
Assert-Case -Name "guard-comment: 라이브러리 크레이트 비공개 fn 차단은 공개 항목 기준을 낸다 (GC-criterion-lib)" -R $r -ExpectExit 2 -ExpectContains '통과 기준(doc): 라이브러리 공개 항목(`pub `)'
$r = Invoke-GcEditAt (Join-Path $gcTs 'index.ts') 'export function f() {}' "/**`n * 공개 함수.`n */`nexport function f() {}"
Assert-Case -Name "guard-comment: export 위 /** */ 통과(private 아닌 package.json)" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcCs 'A.cs') 'public class A {}' "/// <summary>공개 형식.</summary>`npublic class A {}"
Assert-Case -Name "guard-comment: .csproj 라이브러리 public 위 /// 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/lib.rs') 'fn inner() {}' "// 근거는 ``docs/x.md```nfn inner() {}"
Assert-Case -Name "guard-comment: 실재 .md 경로 포인터 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcWt 'tool.ps1') '$x = 1' "# 근거는 ``docs/rule.md```n`$x = 1"
Assert-Case -Name "guard-comment: worktree(.git 파일) 레포의 실재 경로 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEdit 'issue.ts' 'g();' "// https://github.com/o/r/issues/12`ng();"
Assert-Case -Name "guard-comment: /issues/12 URL 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEdit 'tracker.cs' 'int t;' "// PROJ-123 벤더 버그 회피`nint t;"
Assert-Case -Name "guard-comment: PROJ-123 트래커 키 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcApp 'src/x.rs') 'pub fn run() {}' "/// 실행 진입점.`npub fn run() {}" 'gc-app2'
$r = Invoke-GcEditAt (Join-Path $gcApp 'src/x.rs') 'pub fn run() {}' "/// 실행 진입점.`npub fn run() {}" 'gc-app2'
Assert-Case -Name "guard-comment: publish=false·감사 없음 레포 pub fn 위 /// 두 번째도 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/lib.rs') 'fn inner() {}' "/// 내부 함수.`nfn inner() {}" 'gc-priv2'
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/lib.rs') 'fn inner() {}' "/// 내부 함수.`nfn inner() {}" 'gc-priv2'
Assert-Case -Name "guard-comment: 라이브러리 비공개 fn 위 /// 두 번째도 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$gcMultiLib = @(@{ old_string = 'fn inner() {}'; new_string = 'pub fn inner() {}' }, @{ old_string = 'pub fn inner() {}'; new_string = "/// 이제 공개.`npub fn inner() {}" })
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'gc-mlib'; tool_name = 'MultiEdit'; cwd = $gcLib; tool_input = @{ file_path = (Join-Path $gcLib 'src/lib.rs'); edits = $gcMultiLib } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "guard-comment: MultiEdit 뒤쪽 쌍의 doc 이 앞쪽 쌍 적용 뒤 pub 항목이면 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt $gcOld "/// 옛 설명`nfn o() {}" "/// 새로 고친 설명`nfn o() {}"
Assert-Case -Name "guard-comment: 기존 doc 주석 문구만 고친 Edit 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'

$gcRwBase = "fn c() {`n    /// 아틀라스에서 그림을 내리지 않는다.`n    let x = 1;`n}`n"
$gcRwFixed = "fn c() {`n    /// 아틀라스에서 그림을 직접 내리지 않는다.`n    let x = 1;`n}`n"
foreach ($n in @('rw_a.rs', 'rw_b.rs', 'rw_c.rs')) { [System.IO.File]::WriteAllText((Join-Path $gcLib "src/$n"), $gcRwBase, [System.Text.UTF8Encoding]::new($false)) }
$r = Invoke-GcWrite (Join-Path $gcLib 'src/rw_a.rs') ("/// 썸네일을 칠하는 설정 창.`npub fn bind() {}`n" + $gcRwFixed)
Assert-Case -Name "guard-comment: Write 의 새 pub doc(앞) + 다른 자리 doc 문구 수정(뒤)은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcWrite (Join-Path $gcLib 'src/rw_b.rs') ("/// 내부 도우미 설명.`nfn helper() {}`n" + $gcRwFixed)
Assert-Case -Name "guard-comment: Write 의 새 비공개 doc(앞) + 문구 수정(뒤)은 새 doc 을 막는다" -R $r -ExpectExit 2 -ExpectContains '내부 도우미 설명' -ExpectNotContains '직접 내리지'
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/rw_c.rs') "fn c() {`n    /// 아틀라스에서 그림을 내리지 않는다." "/// 썸네일을 칠하는 설정 창.`npub fn bind() {}`nfn c() {`n    /// 아틀라스에서 그림을 직접 내리지 않는다."
Assert-Case -Name "guard-comment: Edit 한 쌍의 새 pub doc(앞)은 새 주석으로 막지 않고, 코드와 함께 고친 문구 수정(뒤)만 막는다" -R $r -ExpectExit 2 -ExpectContains '기존 주석의 문구만 고쳤습니다' -ExpectNotContains '썸네일을 칠하는'
[System.IO.File]::WriteAllText((Join-Path $gcLib 'src/rw_f.rs'), "/// 공개 진입점을 연다.`npub fn open() {}`n", [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcWrite (Join-Path $gcLib 'src/rw_f.rs') "/// 내부 도우미 설명.`nfn helper() {}`n/// 공개 진입점을 바로 연다.`npub fn open() {}`n"
Assert-Case -Name "guard-comment: Write 의 새 비공개 doc(앞) + pub 위 doc 문구 수정(뒤)은 새 doc 을 막는다" -R $r -ExpectExit 2 -ExpectContains '내부 도우미 설명' -ExpectNotContains '바로 연다'
[System.IO.File]::WriteAllText((Join-Path $gc 'rw_e.rs'), $gcRwBase, [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcEdit 'rw_e.rs' '    /// 아틀라스에서 그림을 내리지 않는다.' '    /// cache refill on miss'
Assert-Case -Name "guard-comment: 주석 1줄을 닮지 않은 주석 1줄로 바꾼 Edit 은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gc 'rw_g.rs'), $gcRwBase, [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcEdit 'rw_g.rs' "    /// 아틀라스에서 그림을 내리지 않는다.`n    let x = 1;" "    // qqq zzz`n    // www vvv`n    let x = 1;"
Assert-Case -Name "guard-comment: 닮은 줄이 없으면 문구 수정 몫은 앞 줄에 쓰여 뒷 줄을 막는다" -R $r -ExpectExit 2 -ExpectContains 'www vvv' -ExpectNotContains 'qqq zzz'
$gcBigOld = (1..45 | ForEach-Object { "// 원래 설명 #$_ 렌더러 아틀라스`nint a$_;" }) -join "`n"
$gcBigNew = "// qqq xxx zzz`n" + ((1..45 | ForEach-Object { "// 고친 설명 #$_ 렌더러 아틀라스`nint a$_;" }) -join "`n")
[System.IO.File]::WriteAllText((Join-Path $gc 'rw_h.cs'), $gcBigOld, [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcWrite (Join-Path $gc 'rw_h.cs') $gcBigNew
Assert-Case -Name "guard-comment: 유사도 예산을 넘는 전면 재작성은 순서대로 봐주고 마지막 줄을 막는다" -R $r -ExpectExit 2 -ExpectContains '#45 렌더러' -ExpectNotContains 'qqq xxx'
$r = Invoke-GcEditAt (Join-Path $gcKeep 'scripts/head.ps1') '$h = 1' "# 정본 머리 표`n`$h = 1"
Assert-Case -Name "guard-comment: AGENTS.md Comment (보존) 경로·정규식에 맞는 주석 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$gcKeepDir = New-GcRepo 'keep-dir' @{ 'AGENTS.md' = "# K`n`n- **Comment (보존)**: ``.`` · 경로: ``mobile/```n"; 'mobile/src/a.ps1' = "`$a = 1`n"; 'other/b.ps1' = "`$b = 1`n" }
$r = Invoke-GcEditAt (Join-Path $gcKeepDir 'mobile/src/a.ps1') '$a = 1' "# 상류 머리 주석`n`$a = 1"
Assert-Case -Name "guard-comment: Comment (보존) 폴더 pathspec(끝 /) 아래 파일의 주석 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcKeepDir 'other/b.ps1') '$b = 1' "# 상류 머리 주석`n`$b = 1"
Assert-Case -Name "guard-comment: Comment (보존) 폴더 pathspec 밖 파일의 주석은 차단" -R $r -ExpectExit 2 -ExpectContains 'BLOCKED'
$gcKeepBare = New-GcRepo 'keep-bare' @{ 'AGENTS.md' = "# K`n`n- **Comment (보존)**: ``.`` · 경로: ``mobile```n"; 'mobile/src/a.ps1' = "`$a = 1`n" }
$r = Invoke-GcEditAt (Join-Path $gcKeepBare 'mobile/src/a.ps1') '$a = 1' "# 상류 머리 주석`n`$a = 1"
Assert-Case -Name "guard-comment: Comment (보존) 폴더 pathspec(끝 / 없음) 아래 파일의 주석 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$gcAuditAll = New-GcRepo 'audit-all' @{ 'Cargo.toml' = "[package]`nname = `"d`"`npublish = false`n"; 'src/lib.rs' = ''; 'src/q.rs' = "pub enum FollowUp {}`n"; 'AGENTS.md' = "# A`n`n- **Test (감사)**: ``cargo test --lib -- doc_audit`` · 증가: ``^\s*pub\s+(fn|struct|enum)\b```n" }
$r = Invoke-GcEditAt (Join-Path $gcAuditAll 'src/q.rs') 'pub enum FollowUp {}' "/// 작업 중 보낸 메시지가 가는 곳.`npub enum FollowUp {}"
Assert-Case -Name "guard-comment: Test (감사) 경로 생략(.)은 하위 파일 pub 항목 doc 을 통과시킨다" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'

$gcRw = '기존 주석의 문구만 고쳤습니다'
$r = Invoke-GcEdit 'rw1.cs' "// 합계를 센다`nint s = 0;" "// 합계를 다시 센다`nint s = 1;"
Assert-Case -Name "guard-comment: 코드와 같은 Edit 에서 예외 밖 주석 문구만 고치면 차단" -R $r -ExpectExit 2 -ExpectContains $gcRw
Assert-Case -Name "guard-comment: 문구 수정 차단 메시지의 규칙 줄이 주석만 고치는 편집을 말한다" -R $r -ExpectExit 2 -ExpectContains '주석만 고치는 편집의 기존 주석 문구 수정'
$rwEdits = @(@{ old_string = 'int b = 2;'; new_string = 'int b = 3;' }, @{ old_string = "// 값 초기화`nint a = 0;"; new_string = "// 값을 새로 초기화`nint a = 1;" })
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'gc-rw-multi'; tool_name = 'MultiEdit'; cwd = $gc; tool_input = @{ file_path = (Join-Path $gc 'rw2.cs'); edits = $rwEdits } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "guard-comment: MultiEdit 짝 안에서 코드와 주석 문구를 함께 고치면 차단" -R $r -ExpectExit 2 -ExpectContains $gcRw
$r = Invoke-GcEdit 'rw3.cs' "// 합계를 센다`nint t = 0;" "// 합계를 다시 센다`nint t = 0;"
Assert-Case -Name "guard-comment: 주석 문구만 고친 Edit 는 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gc 'gcrule.md'), '규칙', [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcEdit 'rw4.cs' "// 근거는 gcrule.md 1절`nint u = 0;" "// 근거는 gcrule.md 2절`nint u = 1;"
Assert-Case -Name "guard-comment: 문구를 고친 주석이 실재 .md 경로를 담으면 코드와 함께여도 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt (Join-Path $gcKeep 'scripts/head.ps1') "# 정본 머리 표`n`$h = 1" "# 정본 머리 표 둘째 판`n`$h = 2"
Assert-Case -Name "guard-comment: Comment (보존) 에 맞는 주석 문구 수정은 코드와 함께여도 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEdit 'rw5.cs' 'int v = 0;' 'int v = 1;'
Assert-Case -Name "guard-comment: 코드만 고친 Edit 는 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gc 'rw6.cs'), "// 합계`nint w = 0;`n", [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcWrite (Join-Path $gc 'rw6.cs') "// 합계를 새로`nint w = 1;`n"
Assert-Case -Name "guard-comment: Write 의 주석 문구 수정은 코드와 함께여도 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'

$r = Invoke-GcEdit 'src.ts' 'h();' "// 출처 https://example.com/blog/post`nh();"
Assert-Case -Name "guard-comment: 출처 URL 만 든 줄 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'utf.cs' 'int u;' "// UTF-8 로 읽는다`nint u;"
Assert-Case -Name "guard-comment: // UTF-8 로 읽는다 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'step.ts' 'k();' "// T1-2 단계`nk();"
Assert-Case -Name "guard-comment: // T1-2 단계 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'color.ts' 'm();' "// #000 색`nm();"
Assert-Case -Name "guard-comment: // #000 색 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/lib.rs') 'fn inner() {}' "// 근거는 ``docs/none.md```nfn inner() {}"
Assert-Case -Name "guard-comment: 없는 .md 경로 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'todo.ts' 'n();' "// TODO(#12) https://github.com/o/r/issues/12`nn();"
Assert-Case -Name "guard-comment: 링크가 든 TODO 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'next.ts' 'p();' "// https://github.com/o/r/issues/3`n// 그래서 이렇게 한다`np();"
Assert-Case -Name "guard-comment: 링크 줄 다음의 링크 없는 줄 차단" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
$r = Invoke-GcEditAt (Join-Path $gcLib 'src/lib.rs') 'pub(crate) fn mid() {}' "/// 크레이트 안 공개.`npub(crate) fn mid() {}"
Assert-Case -Name "guard-comment: pub(crate) fn 위 /// 차단(라이브러리·감사 없음)" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'cnt.ts' 'q();' "// 이슈 2개면 나눈다`nq();"
Assert-Case -Name "guard-comment: // 이슈 2개면 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEdit 'pr.ts' 's();' "// PR 2건 이상이면 묶는다`ns();"
Assert-Case -Name "guard-comment: // PR 2건 이상 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$gcNoRoot = Join-Path $gc 'noroot'; New-Item -ItemType Directory -Force -Path $gcNoRoot | Out-Null
[System.IO.File]::WriteAllText((Join-Path $gcNoRoot 'Cargo.toml'), "[package]`nname = `"n`"`n[lib]`n")
$r = Invoke-GcEditAt (Join-Path (Join-Path $gcNoRoot 'src') 'm.rs') 'pub fn z() {}' "/// 루트 없음.`npub fn z() {}"
Assert-Case -Name "guard-comment: 레포 루트(.git) 없는 폴더의 pub fn 위 /// 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt $gcOld "/// 옛 설명`nfn o() {}" "/// 옛 설명`n/// 늘어난 설명`nfn o() {}"
Assert-Case -Name "guard-comment: 기존 주석 1줄을 2줄로 늘린 Edit 은 늘어난 1줄 차단" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
$r = Invoke-GcEditAt (Join-Path $gcKeep 'scripts/other.ps1') '$o = 1' "# 정본 머리 표`n`$o = 1"
Assert-Case -Name "guard-comment: Comment (보존) 경로 밖 파일의 같은 주석 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock

$r = Invoke-Hook 'guard-harness.ps1' 'not json'
Assert-Case -Name "guard-comment: 깨진 stdin 은 exit 0 무출력" -R $r -ExpectExit 0 -ExpectSilent $true

$gcHooks = Get-Content -LiteralPath (Join-Path $pluginRoot 'hooks/hooks.json') -Raw | ConvertFrom-Json
$gcOwn = @($gcHooks.hooks.PreToolUse | Where-Object { @($_.hooks | Where-Object { $_.command -match 'guard-comment\.ps1' }).Count -gt 0 }).Count
$gcHost = @($gcHooks.hooks.PreToolUse | Where-Object { @($_.hooks | Where-Object { $_.command -match 'guard-harness\.ps1' }).Count -gt 0 } | ForEach-Object { $_.matcher })
Assert-Case -Name "guard-comment: 별도 hook 없이 guard-harness(Write·Edit·MultiEdit) 안에서 돈다" -R @{ code = 0; out = "own=$gcOwn host=$($gcHost -join ',')" } -ExpectExit 0 -ExpectContains 'own=0 host=Write|Edit|MultiEdit|NotebookEdit'
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'gc-nb'; tool_name = 'NotebookEdit'; cwd = $gc; tool_input = @{ notebook_path = (Join-Path $gc 'nb.py'); new_source = "# 셀 설명`nx = 1" } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "guard-comment: NotebookEdit 는 검사하지 않는다" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'

if ($gitOk) {
$gb = Join-Path $gc 'basegit'; New-Item -ItemType Directory -Force -Path (Join-Path $gb 'src') | Out-Null
$gbFile = Join-Path $gb 'src/e.rs'
[System.IO.File]::WriteAllText($gbFile, "/// 화면에 보이는 줄 범위를 센다.`nfn rows() {}`n`n/// 보이는 칸 수를 센다.`n/// 접힌 칸은 빼지 않는다.`nfn span() {}`n", [System.Text.UTF8Encoding]::new($false))
git -C $gb init -q; git -C $gb config user.email t@t; git -C $gb config user.name t; git -C $gb config core.autocrlf false
git -C $gb add .; git -C $gb commit -qm base
$gbBase = (git -C $gb rev-parse --short HEAD).Trim()
[System.IO.File]::WriteAllText($gbFile, "fn rows() {}`n`nfn span() {}`n", [System.Text.UTF8Encoding]::new($false))
git -C $gb commit -qam drop
$gbPlan = Join-Path $gb 'plan.md'
function Set-GbPlan([string]$Head) { [System.IO.File]::WriteAllText($gbPlan, "# plan`n`n## Goal`n`n$Head`n", [System.Text.UTF8Encoding]::new($false)) }
$gbRestore = "/// 화면에 보이는 줄 범위를 센다.`nfn rows() {}"

Set-GbPlan "> BASE: $gbBase`n> 승인: 2026-11-05 · 화면 Y"
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' $gbRestore
Assert-Case -Name "guard-comment: plan BASE 에 있던 비공개 fn doc 을 되살리는 Edit 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
Set-GbPlan "> BASE: $gbBase`n> 승인: 2026-11-05 · 화면 Y`n> 완료: 2026-11-05 10:00 · 소요 1시간"
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' $gbRestore
Assert-Case -Name "guard-comment: 완료 기록이 있는 plan 의 BASE doc 복원도 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' "fn rows() {}`n`n/// BASE 에 없던 새 설명.`nfn cols() {}"
Assert-Case -Name "guard-comment: plan BASE 에 doc 이 없던 항목의 doc 은 같은 레포에서도 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' "/// 보이는 줄의 범위를 센다.`nfn rows() {}"
Assert-Case -Name "guard-comment: plan BASE 때 같은 항목에 있던 doc 을 줄 수 그대로 문구만 고쳐 되살리는 Edit 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' "/// 보이는 줄의 범위를 센다.`n/// 스크롤 위치는 보지 않는다.`nfn rows() {}"
Assert-Case -Name "guard-comment: plan BASE 때보다 줄이 많은 문구 수정 복원은 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt $gbFile 'fn span() {}' "/// 보이는 칸의 수를 센다.`n/// 접힌 칸은 세지 않는다.`nfn span() {}"
Assert-Case -Name "guard-comment: plan BASE 때 2줄이던 doc 을 2줄로 문구만 고쳐 되살리는 Edit 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' "/// 보이는 줄의 범위를 센다.`nfn rows(n: usize) {}"
Assert-Case -Name "guard-comment: 시그니처를 바꾼 항목(다음 코드 줄이 BASE 와 다름)의 문구 수정 복원은 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
Set-GbPlan '> BASE: <승인 시점 HEAD 의 SHA>'
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' $gbRestore
Assert-Case -Name "guard-comment: BASE 가 자리표시인 plan 이면 복원 Edit 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
Set-GbPlan '> BASE: 0123456789abcdef0123'
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' $gbRestore
Assert-Case -Name "guard-comment: 레포에 없는 BASE 면 복원 Edit 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
Set-GbPlan "> BASE: $gbBase`n> 승인: 2026-11-05 · 화면 Y"
$gbBudgetLine = 'BASE 확인 git 이 예산('
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' "fn rows() {}`n`n/// BASE 에 없던 새 설명.`nfn cols() {}"
Assert-Case -Name "guard-comment: 예산이 남은 차단에는 BASE 확인 예산 원인 줄이 없다" -R $r -ExpectExit 2 -ExpectNotContains $gbBudgetLine
$gbSlowDir = Join-Path $gc 'slow-show-git'; New-Item -ItemType Directory $gbSlowDir -Force | Out-Null
$gbRealGit = @(Get-Command git -CommandType Application | ForEach-Object { $_.Source })[0]
[System.IO.File]::WriteAllText((Join-Path $gbSlowDir 'git.cmd'), "@echo %*| findstr /c:show >nul && ping -n 12 127.0.0.1 >nul`r`n@`"$gbRealGit`" %*`r`n")
$gbSavedPath = $env:PATH
try {
    $env:PATH = $gbSlowDir + [System.IO.Path]::PathSeparator + $env:PATH
    $r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'gc-budget-slow'; tool_name = 'Edit'; cwd = $gb; tool_input = @{ file_path = $gbFile; old_string = 'fn rows() {}'; new_string = $gbRestore } } | ConvertTo-Json -Compress -Depth 5) -Process
} finally { $env:PATH = $gbSavedPath }
Assert-Case -Name "guard-comment: BASE 복원 git 이 예산을 넘겨 막으면 원인 줄과 재시도 안내를 낸다" -R $r -ExpectExit 2 -ExpectContains $gbBudgetLine
Assert-Case -Name "guard-comment: 예산 소진 차단은 '다시 내도 통과하지 않는다' 대신 재시도 안내를 낸다" -R $r -ExpectExit 2 -ExpectContains 'git 이 한가할 때 같은 편집을 다시 내면 통과할 수 있습니다' -ExpectNotContains '같은 편집을 다시 내도 통과하지 않습니다'
$gbBudgetScript = Join-Path $gc 'base-budget.ps1'
[System.IO.File]::WriteAllText($gbBudgetScript, @'
param([string]$Lib, [string]$File, [int]$Ms, [int]$SleepMs, [int]$FakeDelayMs = 0, [string]$Body = '/// 화면에 보이는 줄 범위를 센다.')
. $Lib
$pidFile = "$File.fake-pid"
$ranFile = "$File.fake-ran"
if ($FakeDelayMs -gt 0) {
    [System.IO.File]::Delete($pidFile)
    [System.IO.File]::Delete($ranFile)
    $fakeDir = Join-Path ([System.IO.Path]::GetDirectoryName($File)) 'fake-git-bin'
    New-Item -ItemType Directory $fakeDir -Force | Out-Null
    $pwExe = (Get-Process -Id $PID).Path
    [System.IO.File]::WriteAllText((Join-Path $fakeDir 'git.cmd'), "@echo.>`"$ranFile`"`r`n@`"$pwExe`" -NoProfile -Command `"Set-Content -LiteralPath '$pidFile' `$PID; Start-Sleep -Milliseconds $FakeDelayMs`"`r`n")
    $env:PATH = $fakeDir + [System.IO.Path]::PathSeparator + $env:PATH
}
$script:CommentBaseBudgetMs = $Ms
$budget = New-CommentBaseBudget
Start-Sleep -Milliseconds $SleepMs
$body = $Body
$added = New-Object System.Collections.Generic.List[object]
$added.Add(@{ Body = $body; Pair = 0; Line = 0; Indexes = @(0) })
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$blocked = Get-BlockedCommentBodies $File $added @($body, 'fn rows() {}') $budget
$ms = $sw.ElapsedMilliseconds
$waited = ($FakeDelayMs -gt 0) -and (Test-Path -LiteralPath $pidFile) -and (([DateTime]::UtcNow - [System.IO.File]::GetLastWriteTimeUtc($pidFile)).TotalMilliseconds -ge $FakeDelayMs)
$alive = 0
if ($FakeDelayMs -gt 0) {
    $until = [DateTime]::UtcNow.AddMilliseconds(3000)
    while ([DateTime]::UtcNow -lt $until) {
        if (Test-Path -LiteralPath $pidFile) {
            $fake = [int](Get-Content -LiteralPath $pidFile -Raw).Trim()
            if (Get-Process -Id $fake -ErrorAction SilentlyContinue) { $alive = 1; break }
        }
        Start-Sleep -Milliseconds 200
    }
    if ($alive) { Stop-Process -Id $fake -Force -ErrorAction SilentlyContinue }
}
"ran=$(Test-Path -LiteralPath $ranFile) blocked=$($blocked.Count) alive=$alive waited=$waited ms=$ms"
'@, [System.Text.UTF8Encoding]::new($true))
$gbLib = Join-Path $pluginRoot 'scripts/comment-lines.ps1'
$out = & pwsh -NoProfile -ExecutionPolicy Bypass -File $gbBudgetScript $gbLib $gbFile 3000 3300 2>&1
Assert-Case -Name "guard-comment: BASE 예산 — 판정 처리 시간이 예산을 넘어도 BASE 복원 doc 은 통과" -R @{ code = $LASTEXITCODE; out = ($out -join "`n") } -ExpectExit 0 -ExpectContains 'blocked=0'
$out = & pwsh -NoProfile -ExecutionPolicy Bypass -File $gbBudgetScript $gbLib $gbFile 0 0 2>&1
Assert-Case -Name "guard-comment: BASE 예산 — 예산이 바닥났으면 복원 doc 도 차단" -R @{ code = $LASTEXITCODE; out = ($out -join "`n") } -ExpectExit 0 -ExpectContains 'blocked=1'
$out = & pwsh -NoProfile -ExecutionPolicy Bypass -File $gbBudgetScript $gbLib $gbFile 0 0 0 '/// 보이는 줄의 범위를 센다.' 2>&1
Assert-Case -Name "guard-comment: BASE 예산 — 예산이 바닥났으면 문구 수정 복원 doc 도 차단" -R @{ code = $LASTEXITCODE; out = ($out -join "`n") } -ExpectExit 0 -ExpectContains 'blocked=1'
$out = & pwsh -NoProfile -ExecutionPolicy Bypass -File $gbBudgetScript $gbLib $gbFile 1500 0 59000 2>&1
$gbSlow = @{ code = $LASTEXITCODE; out = ($out -join "`n") }
Assert-Case -Name "guard-comment: BASE 예산 — PATH 앞 git.cmd 를 & git 과 같이 집고, 대기가 예산을 넘으면 손자까지 끝내고 복원 doc 도 차단" -R $gbSlow -ExpectExit 0 -ExpectContains 'ran=True blocked=1 alive=0'
Assert-Case -Name "guard-comment: BASE 예산 — 시간 초과 때 가짜 git 이 끝나기를 기다리지 않는다" -R $gbSlow -ExpectExit 0 -ExpectContains 'waited=False'
$tgOrphanScript = Join-Path $gc 'timed-git-orphan.ps1'
[System.IO.File]::WriteAllText($tgOrphanScript, @'
param([string]$Lib, [string]$Dir)
. $Lib
$pidFile = Join-Path $Dir 'gc.pid'
[System.IO.File]::Delete($pidFile)
$pw = (Get-Process -Id $PID).Path
$fake = Join-Path $Dir 'git.cmd'
[System.IO.File]::WriteAllText($fake, "@start `"`" /b `"$pw`" -NoProfile -Command `"Set-Content -LiteralPath '$pidFile' `$PID; Start-Sleep 60`"`r`n:w`r`n@if not exist `"$pidFile`" (ping -n 2 127.0.0.1 >nul & goto w)`r`n@exit /b 0`r`n")
$script:TimedGitExe = $fake
$null = Import-TimedGitTree
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$run = Invoke-TimedGit -GitArgs @('status') -WorkDir $Dir -TimeoutMs 8000
$ms = $sw.ElapsedMilliseconds
$waited = (Test-Path -LiteralPath $pidFile) -and (([DateTime]::UtcNow - [System.IO.File]::GetLastWriteTimeUtc($pidFile)).TotalSeconds -ge 60)
$gcPid = 0
$until = [DateTime]::UtcNow.AddMilliseconds(5000)
while (-not $gcPid -and [DateTime]::UtcNow -lt $until) {
    if (Test-Path -LiteralPath $pidFile) { $gcPid = [int]((Get-Content -LiteralPath $pidFile -Raw) -as [string]).Trim() } else { Start-Sleep -Milliseconds 100 }
}
$alive = $false
if ($gcPid) {
    $until = [DateTime]::UtcNow.AddMilliseconds(3000)
    do { $alive = [bool](Get-Process -Id $gcPid -ErrorAction SilentlyContinue); if ($alive) { Start-Sleep -Milliseconds 200 } } while ($alive -and [DateTime]::UtcNow -lt $until)
    if ($alive) { Stop-Process -Id $gcPid -Force -ErrorAction SilentlyContinue }
}
"code=$($run.Code) pid=$([bool]$gcPid) alive=$alive waited=$waited ms=$ms"
'@, [System.Text.UTF8Encoding]::new($true))
$tgDir = Join-Path $gc 'timed-git-orphan'; New-Item -ItemType Directory $tgDir -Force | Out-Null
$tgSavedTmp = $env:TMPDIR
try {
    $env:TMPDIR = $tgDir
    $out = & pwsh -NoProfile -ExecutionPolicy Bypass -File $tgOrphanScript (Join-Path $pluginRoot 'scripts/timed-git.ps1') $tgDir 2>&1
} finally { $env:TMPDIR = $tgSavedTmp }
Assert-Case -Name "guard-comment: timed-git — 직계가 먼저 끝나고 손자가 출력을 쥔 채 시간 초과면 손자까지 끝내고 손자가 끝나기를 기다리지 않는다" -R @{ code = $LASTEXITCODE; out = ($out -join "`n") } -ExpectExit 0 -ExpectContains 'code=-1 pid=True alive=False waited=False'
$tgCacheScript = Join-Path $gc 'timed-git-cache.ps1'
[System.IO.File]::WriteAllText($tgCacheScript, @'
param([string]$Lib, [string]$Dir)
. $Lib
New-Item -ItemType Directory $Dir -Force | Out-Null
$pidFile = Join-Path $Dir 'gc.pid'
[System.IO.File]::Delete($pidFile)
$pw = (Get-Process -Id $PID).Path
$fake = Join-Path $Dir 'git.cmd'
[System.IO.File]::WriteAllText($fake, "@start `"`" /b `"$pw`" -NoProfile -Command `"Set-Content -LiteralPath '$pidFile' `$PID; Start-Sleep 30`"`r`n@exit /b 0`r`n")
$script:TimedGitExe = $fake
$run = Invoke-TimedGit -GitArgs @('status') -WorkDir $Dir -TimeoutMs 2000
$gcPid = 0
$until = [DateTime]::UtcNow.AddMilliseconds(5000)
while (-not $gcPid -and [DateTime]::UtcNow -lt $until) {
    if (Test-Path -LiteralPath $pidFile) { $gcPid = [int]((Get-Content -LiteralPath $pidFile -Raw) -as [string]).Trim() } else { Start-Sleep -Milliseconds 100 }
}
$alive = $false
if ($gcPid) {
    $until = [DateTime]::UtcNow.AddMilliseconds(3000)
    do { $alive = [bool](Get-Process -Id $gcPid -ErrorAction SilentlyContinue); if ($alive) { Start-Sleep -Milliseconds 200 } } while ($alive -and [DateTime]::UtcNow -lt $until)
    if ($alive) { Stop-Process -Id $gcPid -Force -ErrorAction SilentlyContinue }
}
$loc = if ('KarinaTimedGitTree' -as [type]) { [string]([type]'KarinaTimedGitTree').Assembly.Location } else { '' }
$asm = if (-not $loc) { 'memory' } elseif ($loc -like '*.tmp.dll') { 'tmp' } else { 'final' }
"code=$($run.Code) pid=$([bool]$gcPid) alive=$alive asm=$asm"
'@, [System.Text.UTF8Encoding]::new($true))
function Invoke-TgCache([string]$Root, [string]$Exe = 'pwsh') {
    $saved = $env:TMPDIR
    try {
        $env:TMPDIR = $Root
        $o = & $Exe -NoProfile -ExecutionPolicy Bypass -File $tgCacheScript (Join-Path $pluginRoot 'scripts/timed-git.ps1') (Join-Path $Root 'work') 2>&1
    } finally { $env:TMPDIR = $saved }
    $dlls = @(Get-ChildItem -LiteralPath (Join-Path $Root 'karina-plugin/cache') -Filter 'timed-git-tree-*.dll' -ErrorAction SilentlyContinue)
    $core = @($dlls | Where-Object { $_.Name -like 'timed-git-tree-Core-*' })
    $desk = @($dlls | Where-Object { $_.Name -like 'timed-git-tree-Desktop-*' })
    $tmps = @($dlls | Where-Object { $_.Name -like '*.tmp.dll' })
    $coreInfo = if ($core.Count -eq 1) { "core=1 size=$([bool]($core[0].Length -gt 0)) ticks=$($core[0].LastWriteTimeUtc.Ticks)" } else { "core=$($core.Count)" }
    return @{ code = $LASTEXITCODE; out = (($o -join "`n") + " tmpdll=$($tmps.Count) $coreInfo desktop=$($desk.Count)") }
}
$tgRoot = Join-Path $gc 'tg-cache-root'; New-Item -ItemType Directory $tgRoot -Force | Out-Null
$r = Invoke-TgCache $tgRoot
Assert-Case -Name "guard-comment: timed-git 캐시 — 캐시가 없으면 첫 손자 정리가 판별 이름 DLL 을 만들고 손자를 끝낸다" -R $r -ExpectExit 0 -ExpectContains 'alive=False asm=tmp tmpdll=0 core=1 size=True'
$tgTicks = [regex]::Match($r.out, 'ticks=(\d+)').Groups[1].Value
$r = Invoke-TgCache $tgRoot
Assert-Case -Name "guard-comment: timed-git 캐시 — 두 번째 프로세스는 같은 DLL 을 다시 만들지 않고 써서 손자를 끝낸다" -R $r -ExpectExit 0 -ExpectContains "alive=False asm=final tmpdll=0 core=1 size=True ticks=$tgTicks"
if ($gbWinPs = Get-Command powershell.exe -ErrorAction SilentlyContinue) {
    $r = Invoke-TgCache $tgRoot $gbWinPs.Source
    Assert-Case -Name "guard-comment: timed-git 캐시 — PS 5.1 은 다른 판별 이름의 DLL 을 만들어 쓴다" -R $r -ExpectExit 0 -ExpectContains 'alive=False asm=tmp tmpdll=0 core=1 size=True'
    Assert-Case -Name "guard-comment: timed-git 캐시 — PS 5.1 판별 DLL 이 따로 생긴다" -R $r -ExpectExit 0 -ExpectContains 'desktop=1'
} else {
    Assert-Case -Name "guard-comment: timed-git 캐시 — PS 5.1 은 다른 판별 이름의 DLL 을 만들어 쓴다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectContains 'alive=False asm=tmp tmpdll=0 core=1 size=True'
    Assert-Case -Name "guard-comment: timed-git 캐시 — PS 5.1 판별 DLL 이 따로 생긴다" -R @{ code = 99; out = 'powershell.exe not found' } -ExpectExit 0 -ExpectContains 'desktop=1'
}
$tgBroken = Join-Path $gc 'tg-cache-broken'; New-Item -ItemType Directory $tgBroken -Force | Out-Null
$null = Invoke-TgCache $tgBroken
foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $tgBroken 'karina-plugin/cache') -Filter 'timed-git-tree-Core-*.dll' -ErrorAction SilentlyContinue)) { [System.IO.File]::WriteAllBytes($f.FullName, [byte[]]@()) }
$r = Invoke-TgCache $tgBroken
Assert-Case -Name "guard-comment: timed-git 캐시 — 0바이트로 깨진 캐시면 다시 만들고 손자를 끝낸다" -R $r -ExpectExit 0 -ExpectContains 'alive=False asm=tmp tmpdll=0 core=1 size=True'
$tgCacheDir = Join-Path $tgBroken 'karina-plugin/cache'
$tgOld = Join-Path $tgCacheDir 'timed-git-tree-old.tmp.dll'; [System.IO.File]::WriteAllBytes($tgOld, [byte[]]@(0))
[System.IO.File]::SetLastWriteTimeUtc($tgOld, [DateTime]::UtcNow.AddHours(-2))
[System.IO.File]::WriteAllBytes((Join-Path $tgCacheDir 'timed-git-tree-new.tmp.dll'), [byte[]]@(0))
$r = Invoke-TgCache $tgBroken
Assert-Case -Name "guard-comment: timed-git 캐시 — 한 시간 넘은 임시 DLL 은 지우고 최근 것은 남긴다" -R $r -ExpectExit 0 -ExpectContains 'alive=False asm=final tmpdll=1 core=1'
[System.IO.File]::Delete($gbPlan)
$r = Invoke-GcEditAt $gbFile 'fn rows() {}' $gbRestore
Assert-Case -Name "guard-comment: plan.md 가 없으면 복원 Edit 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
}

$doDir = Join-Path $work 'doc-owner'; New-Item -ItemType Directory $doDir -Force | Out-Null
$doRs = Join-Path $doDir 'view.rs'
$doBody = "fn prev() {`n    run();`n}`n`n/// a 설명 첫 줄`n/// a 설명 둘째 줄`npub fn a() {}`n`n#[cfg(test)]`nmod tests {`n    /// 시험 설명`n    #[test]`n    fn t_one() {}`n}`n`n/// 상한`nconst LIMIT: u32 = 3;`n"
[System.IO.File]::WriteAllText($doRs, $doBody)
$doBlock = '[HARNESS] BLOCKED: doc 블록과 그 주인 항목 사이에 새 항목을 끼웁니다'
$r = Invoke-GcEditAt $doRs 'pub fn a() {}' "fn b() {}`n`npub fn a() {}"
Assert-Case -Name "doc-owner: pub fn 줄을 앵커로 그 앞에 새 fn 을 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
Assert-Case -Name "doc-owner: 차단 사유가 doc 을 잃는 항목과 처방을 낸다" -R $r -ExpectExit 2 -ExpectContains '앵커를 doc 블록의 첫 줄'
$r = Invoke-GcEditAt $doRs "    #[test]`n    fn t_one() {}" "    #[test]`n    fn t_zero() {}`n`n    #[test]`n    fn t_one() {}"
Assert-Case -Name "doc-owner: #[test] 앵커 앞에 새 시험을 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$r = Invoke-GcEditAt $doRs 'const LIMIT: u32 = 3;' "const FLOOR: u32 = 1;`nconst LIMIT: u32 = 3;"
Assert-Case -Name "doc-owner: const 앵커 앞에 새 const 를 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$doMulti = @(@{ old_string = 'run();'; new_string = 'run2();' }, @{ old_string = 'pub fn a() {}'; new_string = "fn c() {}`npub fn a() {}" })
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'do-multi'; tool_name = 'MultiEdit'; cwd = $doDir; tool_input = @{ file_path = $doRs; edits = $doMulti } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "doc-owner: MultiEdit 두 쌍 중 하나만 끼워도 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$r = Invoke-GcEditAt $doRs "/// a 설명 첫 줄`n/// a 설명 둘째 줄`npub fn a() {}" "fn b() {}`n`n/// a 설명 첫 줄`n/// a 설명 둘째 줄`npub fn a() {}"
Assert-Case -Name "doc-owner (음성): doc 블록 첫 줄부터 앵커로 잡아 그 위에 넣으면 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$r = Invoke-GcEditAt $doRs "    run();`n}" "    run();`n}`n`nfn b() {}"
Assert-Case -Name "doc-owner (음성): 앞 항목 닫는 } 뒤에 넣으면 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$r = Invoke-GcEditAt $doRs "/// 상한`nconst LIMIT: u32 = 3;" 'const LIMIT: u32 = 3;'
Assert-Case -Name "doc-owner (음성): doc 블록 자체를 지우는 Edit 는 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$doMd = Join-Path $doDir 'notes.md'; [System.IO.File]::WriteAllText($doMd, "/// 설명`nfn a() {}`n")
$r = Invoke-GcEditAt $doMd 'fn a() {}' "fn b() {}`nfn a() {}"
Assert-Case -Name "doc-owner (음성): 대상이 .md 면 보지 않는다" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$r = Invoke-Hook 'guard-harness.ps1' (@{ session_id = 'do-write'; tool_name = 'Write'; cwd = $doDir; tool_input = @{ file_path = $doRs; content = $doBody.Replace('pub fn a() {}', "fn b() {}`npub fn a() {}") } } | ConvertTo-Json -Compress -Depth 5)
Assert-Case -Name "doc-owner (음성): Write 는 대상 밖" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$doTwin = Join-Path $doDir 'twin.rs'
[System.IO.File]::WriteAllText($doTwin, "impl A {`n    /// A 를 만든다`n    pub fn from_params(params: &Value) -> Self {`n        A`n    }`n}`n`nimpl B {`n    /// B 를 만든다`n    pub fn from_params(params: &Value) -> Self {`n        B`n    }`n}`n")
$r = Invoke-GcEditAt $doTwin "    pub fn from_params(params: &Value) -> Self {`n        B" "    pub fn from_params(_params: &Value) -> Self {`n        B"
Assert-Case -Name "doc-owner (음성): 같은 시그니처가 둘인 파일에서 하나의 이름만 바꾸면 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$r = Invoke-GcEditAt $doTwin "    pub fn from_params(params: &Value) -> Self {`n        B" "    fn helper() {}`n`n    pub fn from_params(params: &Value) -> Self {`n        B"
Assert-Case -Name "doc-owner: 같은 시그니처가 둘인 파일에서도 앞에 새 fn 을 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$doFn = Join-Path $doDir 'relaunch.rs'
[System.IO.File]::WriteAllText($doFn, "fn prev() {}`n`n/// relaunch 설명`n/// 둘째 줄`npub fn relaunch() {}`n")
$r = Invoke-GcEditAt $doFn '/// 둘째 줄' "/// 둘째 줄`nfn helper() {}`n"
Assert-Case -Name "doc-owner: doc 마지막 줄을 앵커로 그 뒤에 새 fn 을 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$r = Invoke-GcEditAt $doFn "/// relaunch 설명`n/// 둘째 줄`npub fn relaunch() {}" "/// relaunch 설명`n/// 둘째 줄`nfn helper() {}`n`npub fn relaunch() {}"
Assert-Case -Name "doc-owner: doc 과 주인을 앵커로 잡아 그 사이에 새 fn 을 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$r = Invoke-GcEditAt $doFn '/// 둘째 줄' '/// 둘째 줄 고침'
Assert-Case -Name "doc-owner (음성): doc 문구만 고치면 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$r = Invoke-GcEditAt $doFn "/// 둘째 줄`npub fn relaunch() {}" "/// 둘째 줄`npub fn relaunch(x: u8) {}"
Assert-Case -Name "doc-owner (음성): doc 줄을 앵커에 넣고 주인 시그니처를 고치면 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$doVis = Join-Path $doDir 'vis.rs'
[System.IO.File]::WriteAllText($doVis, "fn prev() {}`n`n/// tick 설명`nfn tick() {}`n")
$r = Invoke-GcEditAt $doVis 'fn tick() {}' 'pub fn tick() {}'
Assert-Case -Name "doc-owner (음성): 주인 줄 앞에 pub 를 붙이는 가시성 변경은 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$r = Invoke-GcEditAt $doVis "/// tick 설명`nfn tick() {}" "/// tick 설명`npub fn tick() {}"
Assert-Case -Name "doc-owner (음성): doc 줄을 앵커에 넣은 가시성 변경도 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$r = Invoke-GcEditAt $doVis 'fn tick() {}' "fn helper() {}`n`npub fn tick() {}"
Assert-Case -Name "doc-owner: 새 fn 을 끼우면서 주인에 pub 를 붙여도 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$doFix = Join-Path $doDir 'fix.rs'
[System.IO.File]::WriteAllText($doFix, "/// x 설명`nfn helper() {}`n`nfn x() {}`n")
$r = Invoke-GcEditAt $doFix "/// x 설명`nfn helper() {}`n`nfn x() {}" "fn helper() {}`n`n/// x 설명`nfn x() {}"
Assert-Case -Name "doc-owner (음성): 잘못 붙은 doc 을 기존 항목으로 되돌리면 통과" -R $r -ExpectExit 0 -ExpectNotContains $doBlock
$doMod = Join-Path $doDir 'lib.rs'
[System.IO.File]::WriteAllText($doMod, "//! crate`n`n/// a 모듈`npub mod a;`n/// b 모듈`npub mod b;`n")
$r = Invoke-GcEditAt $doMod "/// b 모듈`npub mod b;" "/// b 모듈`npub mod n;`npub mod b;"
Assert-Case -Name "doc-owner: doc 과 pub mod 를 앵커로 잡아 그 사이에 pub mod 를 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock
$r = Invoke-GcEditAt $doMod 'pub mod b;' "pub mod n;`npub mod b;"
Assert-Case -Name "doc-owner: pub mod 줄을 앵커로 그 앞에 pub mod 를 끼우면 차단" -R $r -ExpectExit 2 -ExpectContains $doBlock

if ($gitOk) {
$mv = Join-Path $gc 'movegit'; New-Item -ItemType Directory -Force -Path (Join-Path $mv 'src') | Out-Null
$mvA = Join-Path $mv 'src/a.rs'; $mvB = Join-Path $mv 'src/b.rs'
$mvAText = "/// 옮겨 갈 시험 설명.`nfn t_moved() {}`n`nfn keep() {}`n"
[System.IO.File]::WriteAllText($mvA, $mvAText, [System.Text.UTF8Encoding]::new($false))
[System.IO.File]::WriteAllText($mvB, "fn other() {}`n", [System.Text.UTF8Encoding]::new($false))
git -C $mv init -q; git -C $mv config user.email t@t; git -C $mv config user.name t; git -C $mv config core.autocrlf false
git -C $mv add .; git -C $mv commit -qm base
[System.IO.File]::WriteAllText((Join-Path $mv 'plan.md'), "# plan`n`n## Goal`n`n> BASE: $((git -C $mv rev-parse --short HEAD).Trim())`n> 승인: 2026-11-13 · 화면 Y`n", [System.Text.UTF8Encoding]::new($false))
$mvAdd = "fn other() {}`n`n/// 옮겨 갈 시험 설명.`nfn t_moved() {}"
[System.IO.File]::WriteAllText($mvA, "fn keep() {}`n", [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcEditAt $mvB 'fn other() {}' $mvAdd
Assert-Case -Name "guard-comment: 다른 파일 BASE 에 있던 doc 을 그 파일에서 지우고 옮겨 오면 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText($mvA, $mvAText, [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcEditAt $mvB 'fn other() {}' $mvAdd
Assert-Case -Name "guard-comment: 원래 파일에 그대로 남은 doc 의 복사는 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcEditAt $mvB 'fn other() {}' "fn other() {}`n`n/// BASE 어디에도 없던 설명.`nfn t_new() {}"
Assert-Case -Name "guard-comment: BASE 어디에도 없던 doc 은 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock
}

$gcQ = '"""'
$r = Invoke-GcWrite (Join-Path $gc 'fx_dq.py') "Y = $gcQ`n# yaml 주석 줄`njobs:`n$gcQ`nx = 1"
Assert-Case -Name "guard-comment: .py 삼중 큰따옴표 문자열 안의 # 줄은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcWrite (Join-Path $gc 'fx_sq.py') "Y = '''`n# yaml 주석 줄`njobs:`n'''`nx = 1"
Assert-Case -Name "guard-comment: .py 삼중 작은따옴표 문자열 안의 # 줄은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
[System.IO.File]::WriteAllText((Join-Path $gc 'fx_edit.py'), "Y = $gcQ`njobs:`n$gcQ`nx = 1`n", [System.Text.UTF8Encoding]::new($false))
$r = Invoke-GcEdit 'fx_edit.py' 'jobs:' "# 안쪽 줄`njobs:"
Assert-Case -Name "guard-comment: 기존 .py 문자열 안에 # 줄을 더하는 Edit 는 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcWrite (Join-Path $gc 'fx_here.ps1') "`$t = @'`n# 안쪽 줄`n'@`n`$a = 1"
Assert-Case -Name "guard-comment: .ps1 작은따옴표 here-string 안의 # 줄은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcWrite (Join-Path $gc 'fx_here2.ps1') "`$t = @`"`n# 안쪽 줄`n`"@`n`$a = 1"
Assert-Case -Name "guard-comment: .ps1 큰따옴표 here-string 안의 # 줄은 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
$r = Invoke-GcWrite (Join-Path $gc 'fx_closed.py') "Y = $gcQ`njobs:`n$gcQ`n# 닫힌 뒤 주석`nx = 1"
Assert-Case -Name "guard-comment: .py 문자열이 닫힌 뒤의 # 주석은 경고" -R $r -ExpectExit 2 -ExpectContains '주석 1줄'
$r = Invoke-GcWrite (Join-Path $gc 'fx_one.py') "Y = ${gcQ}x$gcQ`n# 다음 줄 주석`nx = 1"
Assert-Case -Name "guard-comment: .py 한 줄에서 열고 닫은 삼중 따옴표 다음 줄의 # 주석은 경고" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcWrite (Join-Path $gc 'fx_cmt.py') "# 예: $gcQ`n# 다음 줄 주석`nx = 1"
Assert-Case -Name "guard-comment: .py 주석 안의 삼중 따옴표는 문자열을 열지 않는다" -R $r -ExpectExit 2 -ExpectContains '주석 2줄'
$r = Invoke-GcWrite (Join-Path $gc 'fx_sl.py') "Y = '$gcQ'`n# 다음 줄 주석`nx = 1"
Assert-Case -Name "guard-comment: .py 한 줄 문자열 안의 삼중 따옴표는 문자열을 열지 않는다" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcWrite (Join-Path $gc 'fx_split.ps1') "`$p = `$s -split `"@`"`n# 다음 줄 주석`n`$a = 1"
Assert-Case -Name "guard-comment: .ps1 의 -split `"@`" 는 here-string 을 열지 않는다" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcWrite (Join-Path $gc 'fx_user.ps1') "`$u = 'user@'`n# 다음 줄 주석`n`$a = 1"
Assert-Case -Name "guard-comment: .ps1 의 'user@' 는 here-string 을 열지 않는다" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcWrite (Join-Path $gc 'fx_esc.py') "s = $gcQ`nsay \$gcQ hi`n$gcQ`n# 닫힌 뒤 주석`nx = 1"
Assert-Case -Name "guard-comment: .py 삼중 따옴표 안의 이스케이프한 삼중 따옴표가 있으면 판정을 멈추고 경고" -R $r -ExpectExit 2 -ExpectContains $gcBlock
$r = Invoke-GcWrite (Join-Path $gc 'fx_help.ps1') "<#`n.EXAMPLE`n    `$x = @'`n    본문`n    '@`n#>`nfunction F {}`n# 다음 줄 주석"
Assert-Case -Name "guard-comment: .ps1 블록 주석 안의 @' 는 here-string 을 열지 않는다" -R $r -ExpectExit 2 -ExpectContains '주석 5줄'
$r = Invoke-GcWrite (Join-Path $gc 'fx_open.ps1') "`$s = `"여러 줄`n@'`n`"`n# 다음 줄 주석`n`$a = 1"
Assert-Case -Name "guard-comment: .ps1 닫히지 않은 한 줄 문자열 뒤로는 문자열 판정을 멈추고 경고" -R $r -ExpectExit 2 -ExpectContains '다음 줄 주석'
$r = Invoke-GcEdit 'fx_missing.py' 'jobs:' "Y = $gcQ`n# 안쪽 줄`njobs:"
Assert-Case -Name "guard-comment: 전체 텍스트를 못 얻은 Edit 조각의 # 줄은 문자열 안으로 보지 않고 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock

function Get-GcRepoLine([string]$Rel, [string]$Rx) {
    return [string]([System.IO.File]::ReadAllLines((Join-Path $pluginRoot $Rel)) | Where-Object { $_ -match $Rx } | Select-Object -First 1)
}
$gcRepoKeep = @(
    @{ Rel = 'evals/check-stale-refs.py'; Rx = '^REQUIRED_DIRS = '; Add = '# 대상을 늘리는 조건을 적는 상수 설명'; What = '상수 주석' },
    @{ Rel = 'skills/llm-wiki/scripts/lint.py'; Rx = '^import '; Add = '# §7-99 새 신호의 임계값 설명'; What = '§ 주석' },
    @{ Rel = 'skills/implement/scripts/work-clock.ps1'; Rx = '^# 출력은 늘'; Add = '#   새 인자 꼴의 출력 설명 한 줄'; What = '머리 주석 줄' },
    @{ Rel = 'scripts/harness-root.ps1'; Rx = '^# 하니스는 모노레포'; Add = '#   덧붙인 머리 설명 한 줄'; What = '머리 주석 줄' }
)
foreach ($k in $gcRepoKeep) {
    $gcLine = Get-GcRepoLine $k.Rel $k.Rx
    $r = Invoke-GcEditAt (Join-Path $pluginRoot $k.Rel) $gcLine ($k.Add + "`n" + $gcLine)
    Assert-Case -Name "guard-comment: 보존 선언(하니스 레포) — $($k.Rel) $($k.What) 통과" -R $r -ExpectExit 0 -ExpectNotContains 'BLOCKED'
}
$gcLine = Get-GcRepoLine 'scripts/hook-event-log.ps1' '^function Write-HookSlowEvent'
$r = Invoke-GcEditAt (Join-Path $pluginRoot 'scripts/hook-event-log.ps1') $gcLine ("# 느린 실행을 적는 함수 설명`n" + $gcLine)
Assert-Case -Name "guard-comment: 보존 선언(하니스 레포) — 목록 밖 scripts/hook-event-log.ps1 새 주석 차단" -R $r -ExpectExit 2 -ExpectContains $gcBlock

}

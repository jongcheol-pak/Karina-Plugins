# write-gate-exempt.ps1 — PLAN-EXEMPT 면제 판정 — 근거는 `rules/plan-exempt-rationale.md` §23

function Get-PlanExemptApproval {
    param([string]$TranscriptPath)
    if ([string]::IsNullOrWhiteSpace($TranscriptPath) -or -not (Test-Path -LiteralPath $TranscriptPath)) { return }
    foreach ($hit in (Select-String -LiteralPath $TranscriptPath -Pattern '[PLAN-EXEMPT]' -SimpleMatch -Encoding UTF8)) {
        try { $entry = $hit.Line | ConvertFrom-Json -ErrorAction Stop } catch { continue }
        if ($entry.isSidechain) { continue }
        if ($entry.type -eq 'assistant') {
            foreach ($block in @($entry.message.content)) {
                if ($block.type -eq 'text') { [pscustomobject]@{ Source = '모델 표식'; Text = [string]$block.text } }
            }
        }
    }
}

function Test-PlanExemptPath {
    param([string]$Text, [string]$TargetPath, [string]$ProjectRoot)
    $ignoreCase = [System.StringComparison]::OrdinalIgnoreCase
    $targetFile = [System.IO.Path]::GetFileName($TargetPath)
    $targetDir = [System.IO.Path]::GetDirectoryName($TargetPath)
    $targetParent = [System.IO.Path]::GetFileName($targetDir)
    $isRootFile = $targetDir -and $ProjectRoot -and ($targetDir.TrimEnd('\', '/') -ieq $ProjectRoot.TrimEnd('\', '/'))
    foreach ($m in [regex]::Matches($Text, '(?im)^[ \t]*(?:[-*>+|`]+[ \t]*|\d+[.)][ \t]*)?\[PLAN-EXEMPT\](.*)$')) {
        foreach ($token in ($m.Groups[1].Value -split '[\s·,;"''()`*<>「」]+')) {
            try {
                $file = [System.IO.Path]::GetFileName($token)
                $parent = [System.IO.Path]::GetFileName([System.IO.Path]::GetDirectoryName($token))
            } catch { continue }
            if ([string]::IsNullOrEmpty($file) -or -not $file.Equals($targetFile, $ignoreCase)) { continue }
            if ([string]::IsNullOrEmpty($parent)) {
                if ($isRootFile) { return $true }
            } elseif ($parent.Equals($targetParent, $ignoreCase)) {
                return $true
            }
        }
    }
    return $false
}

function Invoke-PlanExemptGate {
    param($data, [string]$targetPath, [string]$projectRoot, [scriptblock]$OnAllow)
    $approval = $null
    try {
        $approval = Get-PlanExemptApproval ([string]$data.transcript_path) |
            Where-Object { Test-PlanExemptPath $_.Text $targetPath $projectRoot } |
            Select-Object -First 1
    } catch { $approval = $null }
    if ($approval) {
        [Console]::Error.WriteLine("[HARNESS] PLAN-EXEMPT: 사용자 승인 면제($([System.IO.Path]::GetFileName($targetPath)) · $($approval.Source)). plan 검사 우회.")
        if ($OnAllow) { & $OnAllow }
        exit 0
    }
}

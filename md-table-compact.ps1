# md-table-compact.ps1
# 지정한 디렉터리(기본: 현재 디렉터리)와 하위 모든 .md 파일의 표 셀 padding 공백을 압축 스타일로 정리한다.
# 사용법: pwsh ./md-table-compact.ps1 [경로]
# 예시:   pwsh ./md-table-compact.ps1 ./docs
# 주의: 코드블록(```/~~~) 안의 표는 건드리지 않음. 셀 안의 이스케이프된 \| 는 지원하지 않음.

param(
    [string]$Path = "."
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    Write-Error "경로를 찾을 수 없거나 디렉터리가 아닙니다: $Path"
    exit 1
}

function Test-TableRow {
    param([string]$line)
    $t = $line.Trim()
    return ($t.Length -ge 2) -and $t.StartsWith('|') -and $t.EndsWith('|')
}

function Test-TableSeparator {
    param([string]$line)
    if (-not (Test-TableRow $line)) { return $false }
    $parts = $line.Trim() -split '\|'
    for ($i = 1; $i -lt $parts.Count - 1; $i++) {
        $cell = $parts[$i].Trim()
        if ($cell -eq '' -or $cell -notmatch '^:?-+:?$') { return $false }
    }
    return $true
}

function Format-SeparatorCell {
    param([string]$cell)
    $left = $cell.StartsWith(':')
    $right = $cell.EndsWith(':')
    if ($left -and $right) { return ':---:' }
    if ($left)             { return ':---' }
    if ($right)            { return '---:' }
    return '---'
}

function Format-TableRow {
    param([string]$line, [bool]$isSeparator)
    $parts = $line.Trim() -split '\|'
    $cells = @()
    for ($i = 1; $i -lt $parts.Count - 1; $i++) {
        $cell = $parts[$i].Trim()
        if ($isSeparator) { $cell = Format-SeparatorCell $cell }
        $cells += $cell
    }
    return '| ' + ($cells -join ' | ') + ' |'
}

$files = Get-ChildItem -LiteralPath $Path -Filter *.md -Recurse -File
$changedCount = 0

foreach ($file in $files) {
    $raw = [System.IO.File]::ReadAllText($file.FullName)
    if ([string]::IsNullOrEmpty($raw)) { continue }

    $lineEnding = if ($raw -match "`r`n") { "`r`n" } else { "`n" }
    $lines = $raw -split "`r?`n"

    $newLines = New-Object System.Collections.Generic.List[string]
    $inCodeBlock = $false
    $changed = $false

    foreach ($line in $lines) {
        if ($line -match '^\s*(```|~~~)') {
            $inCodeBlock = -not $inCodeBlock
            $newLines.Add($line)
            continue
        }

        if (-not $inCodeBlock -and (Test-TableRow $line)) {
            $isSep = Test-TableSeparator $line
            $formatted = Format-TableRow -line $line -isSeparator $isSep
            if ($formatted -ne $line) { $changed = $true }
            $newLines.Add($formatted)
        } else {
            $newLines.Add($line)
        }
    }

    if ($changed) {
        $output = $newLines -join $lineEnding
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($file.FullName, $output, $utf8NoBom)
        Write-Host "Formatted: $($file.FullName)"
        $changedCount++
    }
}

Write-Host ""
Write-Host "Done. $changedCount file(s) modified."

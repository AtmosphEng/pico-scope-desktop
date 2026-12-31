param(
    [ValidateNotNullOrEmpty()][string]$DestinationPath,
    [ValidateNotNullOrEmpty()][string]$LibsigrokDllPath
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$toolBin = 'C:\msys64\ucrt64\bin'
$objdump = Join-Path $toolBin 'objdump.exe'
$deployQt = Join-Path $toolBin 'windeployqt-qt5.exe'
$source = Join-Path $root 'build\windows-pulseview\pulseview.exe'
$destination = Join-Path $root 'build\windows-gui'
if ($DestinationPath) {
    $destination = [System.IO.Path]::GetFullPath($DestinationPath)
    if (Test-Path -LiteralPath $destination) {
        if (-not (Test-Path -LiteralPath $destination -PathType Container) -or
            @(Get-ChildItem -LiteralPath $destination -Force).Count -gt 0) {
            throw 'DestinationPath must be a new or empty directory for reproducible staging.'
        }
    }
}

$requiredFiles = @($source, $objdump, $deployQt)
if ($LibsigrokDllPath) {
    $LibsigrokDllPath = [System.IO.Path]::GetFullPath($LibsigrokDllPath)
    if ([System.IO.Path]::GetFileName($LibsigrokDllPath) -ine 'libsigrok-4.dll') {
        throw 'LibsigrokDllPath must name libsigrok-4.dll.'
    }
    $requiredFiles += $LibsigrokDllPath
}
foreach ($file in $requiredFiles) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Required existing file missing: $file"
    }
}
$env:PATH = "$toolBin;$env:PATH"
New-Item -ItemType Directory -Path $destination -Force | Out-Null
$executable = Join-Path $destination 'pulseview.exe'
Copy-Item -LiteralPath $source -Destination $executable
& $deployQt --release --no-translations --no-patchqt --no-compiler-runtime --no-opengl-sw --no-angle $executable
if ($LASTEXITCODE -ne 0) { throw "Qt deployment failed with exit $LASTEXITCODE" }
Copy-Item -LiteralPath 'C:\msys64\ucrt64\share\qt5\plugins\platforms\qoffscreen.dll' `
    -Destination (Join-Path $destination 'platforms\qoffscreen.dll')
$pythonDirectory = Join-Path $destination 'lib\python3.14'
$decoderDirectory = Join-Path $destination 'share\libsigrokdecode'
New-Item -ItemType Directory -Path $pythonDirectory, $decoderDirectory -Force | Out-Null
Get-ChildItem -LiteralPath 'C:\msys64\ucrt64\lib\python3.14' |
    Where-Object { $_.Name -notin @('site-packages', 'test', '__pycache__') } |
    Copy-Item -Destination $pythonDirectory -Recurse -Force
Copy-Item -LiteralPath 'C:\msys64\ucrt64\share\libsigrokdecode\decoders' `
    -Destination $decoderDirectory -Recurse -Force

$queue = New-Object 'System.Collections.Generic.Queue[string]'
$seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
$queue.Enqueue($executable)
Get-ChildItem -LiteralPath $destination -Recurse -File |
    Where-Object { $_.Extension -in @('.dll', '.pyd') } | ForEach-Object {
    $queue.Enqueue($_.FullName)
}
while ($queue.Count -gt 0) {
    $file = $queue.Dequeue()
    if (-not $seen.Add($file)) { continue }
    $imports = & $objdump -p $file
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect imports: $file" }
    foreach ($line in $imports) {
        if ($line -notmatch 'DLL Name:\s*(.+)$') { continue }
        $name = $Matches[1].Trim()
        $runtime = Join-Path $toolBin $name
        if ($LibsigrokDllPath -and $name -ieq 'libsigrok-4.dll') {
            $runtime = $LibsigrokDllPath
        }
        if (Test-Path -LiteralPath $runtime -PathType Leaf) {
            $target = Join-Path $destination $name
            if (-not $seen.Contains($target)) {
                Copy-Item -LiteralPath $runtime -Destination $target -Force
                $queue.Enqueue($target)
            }
        } elseif ($name -notmatch '^(api-ms-|ext-ms-)' -and
                  -not (Test-Path -LiteralPath (Join-Path "$env:WINDIR\System32" $name) -PathType Leaf)) {
            throw "Unresolved import $name in $file"
        }
    }
}

$manifest = [ordered]@{
    stagedAt = (Get-Date).ToString('o')
    sourceExecutableSha256 = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    runtimeRoot = 'C:\msys64\ucrt64'
    files = @(Get-ChildItem -LiteralPath $destination -Recurse -File |
        Where-Object { $_.Name -ne 'runtime-manifest.json' } |
        Sort-Object FullName | ForEach-Object {
        [pscustomobject]@{
            path = $_.FullName.Substring($destination.Length + 1)
            sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        }
    })
}
if ($LibsigrokDllPath) {
    $manifest.sourceLibsigrokDllPath = $LibsigrokDllPath
    $manifest.sourceLibsigrokDllSha256 = (Get-FileHash -LiteralPath $LibsigrokDllPath -Algorithm SHA256).Hash
}
$manifest | ConvertTo-Json -Depth 5 |
    Set-Content -LiteralPath (Join-Path $destination 'runtime-manifest.json') -Encoding UTF8
Write-Output "Staged development runtime: $executable"
Write-Output 'This is a local GUI-test staging directory, not a standalone distribution.'

param(
    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 15)]
    [int]$Step
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $root
$started = Get-Date
$resultRoot = Join-Path $root "build\test-results\test$Step"
$runDirectory = Join-Path $resultRoot ($started.ToString('yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $runDirectory -Force | Out-Null
$checks = New-Object 'System.Collections.Generic.List[object]'

function Add-Result {
    param([string]$Name, [bool]$Passed, [string]$Reason, [string]$Scope = 'Setup')
    $result = 'NO-GO'
    if ($Passed) { $result = 'GO' }
    $checks.Add([pscustomobject]@{
        name = $Name; result = $result; reason = $Reason; scope = $Scope
    })
}

function Add-UpstreamSummaryResults {
    param([string]$Summary)
    foreach ($kind in @('test cases', 'assertions')) {
        $counts = [regex]::Match($Summary, "(\d+) $kind out of (\d+) passed")
        Add-Result "Upstream $kind passed" `
            ($counts.Success -and [long]$counts.Groups[1].Value -gt 0 -and
                $counts.Groups[1].Value -eq $counts.Groups[2].Value) `
            "$($counts.Value). Available Windows suite only, not hardware acquisition tests." 'Windows software'
    }
}

function Add-AcceptanceResults {
    param($Acceptance, [string[]]$RequiredIds, [string]$GuiExecutableHash)
    foreach ($id in $RequiredIds) {
        $entries = @($Acceptance.checks | Where-Object id -eq $id)
        Add-Result "Required acceptance record: $id" ($entries.Count -eq 1) `
            'Exactly one required record must exist; missing or duplicate records prevent GO.' 'Acceptance'
        foreach ($check in $entries) {
            $acceptedAt = [datetimeoffset]::MinValue
            $validDate = $check.acceptedAt -match '^\d{4}-\d{2}-\d{2}T' -and
                [datetimeoffset]::TryParse($check.acceptedAt, [ref]$acceptedAt)
            $passed = $check.status -eq 'accepted' -and
                -not [string]::IsNullOrWhiteSpace($check.evidence) -and
                $validDate -and $acceptedAt -le [datetimeoffset]::Now
            $reason = "$($check.description) Status: $($check.status); accepted: $($check.acceptedAt); evidence: $($check.evidence)"
            if ($check.id -eq 'windows-gui-demo') {
                $passed = $passed -and -not [string]::IsNullOrWhiteSpace($GuiExecutableHash) -and
                    $check.executableSha256 -eq $GuiExecutableHash
                $reason += "; accepted executable SHA256: $($check.executableSha256); staged: $GuiExecutableHash"
            }
            Add-Result $check.id $passed $reason $check.scope
        }
    }
}

function Add-GeneratorBuildResults {
    param([string]$Project)
    $path = Join-Path $Project 'build\latest-build.json'
    Add-Result 'Generator build evidence exists' (Test-Path -LiteralPath $path -PathType Leaf) `
        $path 'Generator software'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return }
    $build = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    $completedAt = [datetimeoffset]::MinValue
    $validDate = $build.completedAt -match '^\d{4}-\d{2}-\d{2}T' -and
        [datetimeoffset]::TryParse($build.completedAt, [ref]$completedAt)
    Add-Result 'Generator successful dated build' `
        ($build.result -eq 'GO' -and $validDate -and $completedAt -le [datetimeoffset]::Now) `
        "Result: $($build.result); completed: $($build.completedAt)" 'Generator software'
    Add-Result 'Generator target' `
        ($build.environment -eq 'xiao_samd21' -and $build.board -eq 'seeed_xiao') `
        "Environment: $($build.environment); board: $($build.board)" 'Generator software'
    $inputs = @('platformio.ini', 'scripts\build.ps1')
    foreach ($folder in @('src', 'include', 'lib')) {
        $directory = Join-Path $Project $folder
        if (Test-Path -LiteralPath $directory -PathType Container) {
            $inputs += @(Get-ChildItem -LiteralPath $directory -File -Recurse |
                ForEach-Object { $_.FullName.Substring($Project.TrimEnd('\').Length + 1) })
        }
    }
    $records = @($build.inputs) + @($build.artifacts)
    $expected = $inputs + @('.pio\build\xiao_samd21\firmware.bin', '.pio\build\xiao_samd21\firmware.elf')
    Add-Result 'Generator file inventory' `
        ($records.Count -eq $expected.Count -and
            @($records | Where-Object { $_.path -notin $expected }).Count -eq 0) `
        'Every current input and both build artifacts must have exactly one hash record.' 'Generator software'
    foreach ($relative in $expected) {
        $entries = @($records | Where-Object path -eq $relative)
        $file = Join-Path $Project $relative
        $passed = $entries.Count -eq 1 -and (Test-Path -LiteralPath $file -PathType Leaf)
        if ($passed) {
            $passed = $entries[0].sha256 -eq (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
        }
        Add-Result "Generator current file: $relative" $passed `
            'Missing, duplicated or changed files invalidate the recorded build.' 'Generator software'
    }
}

function Get-PublicRepository {
    param([string]$Name)
    $response = & curl.exe --fail --silent --show-error --max-time 20 `
        -H 'Accept: application/vnd.github+json' "https://api.github.com/repos/AtmosphEng/$Name"
    if ($LASTEXITCODE -ne 0) {
        Add-Result "GitHub metadata: $Name" $false 'Public GitHub API request failed; see stderr.'
        return $null
    }
    return ($response -join "`n" | ConvertFrom-Json)
}

function Invoke-TestProgram {
    param([string]$Executable, [string]$Arguments, [string]$Name)
    if (-not (Test-Path -LiteralPath $Executable -PathType Leaf)) {
        Add-Result $Name $false "Missing executable: $Executable" 'Windows software'
        return $false
    }
    $stdout = Join-Path $runDirectory "$Name.stdout.txt"
    $stderr = Join-Path $runDirectory "$Name.stderr.txt"
    $process = Start-Process -FilePath $Executable -ArgumentList $Arguments -PassThru `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $null = $process.Handle
    if (-not $process.WaitForExit(120000)) {
        Stop-Process -Id $process.Id
        Add-Result $Name $false "Timed out after 120 seconds; logs: $stdout, $stderr" 'Windows software'
        return $false
    }
    $process.Refresh()
    $passed = $process.ExitCode -eq 0
    Add-Result $Name $passed "Exit $($process.ExitCode); logs: $stdout, $stderr" 'Windows software'
    return $passed
}

$repositories = @('pico-scope-desktop', 'sigrok-pico', 'pulseview')
$scopeVersion = 'windows-30-minute-milestones-v2'
$milestones = @{
    5 = 'Windows foundation: software/runtime, GUI/demo, Pico identification and D10 generator build'
    6 = 'Identify the XIAO and approve/upload its D10 generator firmware'
    7 = 'Safe wiring and first real A0 analog capture'
    8 = 'Simultaneous A0/A1 capture and basic independent-channel checks'
    9 = 'Known digital capture and basic host-side triggering'
    10 = 'Short repeat-capture/reconnect/memory-observation smoke test'
    11 = 'Corrected-driver dual-analog and logic acquisition-setting regression'
    12 = 'Saved-capture save/reopen, zoom, scrolling and analog/logic switching usability'
    13 = 'Bounded 15-minute repeat-acquisition exercise and process-memory observations'
    14 = 'Reproducible development-runtime staging, dependency hashes and licensing/source gap inventory'
    15 = 'Tested bench setup/recovery documentation and remaining acceptance review'
}
$requiredAcceptance = @{
    5 = @('windows-gui-demo', 'windows-pico-identification')
    6 = @('xiao-generator-upload')
    7 = @('windows-first-analog-capture')
    8 = @('windows-dual-analog-capture')
    9 = @('windows-logic-trigger')
    10 = @('windows-repeat-recovery-smoke')
    11 = @('windows-acquisition-regression')
    12 = @('windows-capture-usability')
    13 = @('windows-bounded-repeat-exercise')
    14 = @('windows-runtime-staging-audit')
    15 = @('windows-documentation-acceptance-review')
}
if ($Step -ge 5) {
    $acceptance = Get-Content -LiteralPath (Join-Path $root 'tests\acceptance.json') -Raw | ConvertFrom-Json
    Add-Result 'Acceptance scope version' ($acceptance.scopeVersion -eq $scopeVersion) `
        "Expected $scopeVersion; observed $($acceptance.scopeVersion)" 'Acceptance'
}
if ($Step -eq 1 -or $Step -eq 2) {
    foreach ($name in $repositories) {
        $repository = Get-PublicRepository $name
        if ($null -eq $repository) { continue }
        if ($Step -eq 1) {
            Add-Result "Repository name: $name" ($repository.full_name -ieq "AtmosphEng/$name") `
                "Observed: $($repository.full_name)"
        } else {
            Add-Result "Public visibility: $name" ($repository.private -eq $false) `
                "private=$($repository.private)"
            if ($name -ne 'pico-scope-desktop') {
                $parent = 'pico-coder/sigrok-pico'
                if ($name -eq 'pulseview') { $parent = 'sigrokproject/pulseview' }
                Add-Result "Fork origin: $name" `
                    ($repository.fork -eq $true -and $repository.parent.full_name -eq $parent) `
                    "Expected $parent; observed $($repository.parent.full_name)"
            } else {
                Add-Result 'Independent integration repository' ($repository.fork -eq $false) `
                    "fork=$($repository.fork)"
            }
        }
    }
}

if ($Step -eq 3) {
    $expected = 'D:\SBOX\WORK\aaaPROJ\projects\pico-scope-desktop'
    Add-Result 'Approved project location' ($root -ieq $expected) "Expected $expected; observed $root"
    foreach ($path in @('.git', 'firmware', 'pulseview', '.gitmodules', 'README.md')) {
        Add-Result "Local layout: $path" (Test-Path -LiteralPath (Join-Path $root $path)) $path
    }
}

if ($Step -eq 4) {
    foreach ($component in @(
        @{ path = '.'; origin = 'https://github.com/AtmosphEng/pico-scope-desktop.git' },
        @{ path = 'firmware'; origin = 'https://github.com/AtmosphEng/sigrok-pico.git';
           upstream = 'https://github.com/pico-coder/sigrok-pico.git' },
        @{ path = 'pulseview'; origin = 'https://github.com/AtmosphEng/pulseview.git';
           upstream = 'https://github.com/sigrokproject/pulseview.git' }
    )) {
        foreach ($remote in @('origin', 'upstream')) {
            if (-not $component.ContainsKey($remote)) { continue }
            $url = & git -C $component.path remote get-url $remote
            $passed = $LASTEXITCODE -eq 0 -and $url -eq $component[$remote]
            Add-Result "$($component.path) remote $remote" $passed "Observed: $url"
        }
        if ($component.path -eq '.') { continue }
        $pin = & git rev-parse "HEAD:$($component.path)"
        $pinExit = $LASTEXITCODE
        $actual = & git -C $component.path rev-parse HEAD
        Add-Result "$($component.path) committed pin" `
            ($pinExit -eq 0 -and $LASTEXITCODE -eq 0 -and $pin -eq $actual) `
            "Committed $pin; checked out $actual"
        & git -C $component.path diff --quiet HEAD
        Add-Result "$($component.path) unchanged tracked source" ($LASTEXITCODE -eq 0) `
            'Tracked upstream-source changes are not part of the approved setup.'
    }
    $head = & git rev-parse HEAD
    $remoteHead = & git ls-remote origin refs/heads/main
    $remoteExit = $LASTEXITCODE
    Add-Result 'Published main matches local commit' `
        ($remoteExit -eq 0 -and ($remoteHead -split '\s+')[0] -eq $head) `
        "Local HEAD: $head; remote: $remoteHead. Uncommitted step5 work is not assessed by test4."
}

if ($Step -eq 5) {
    $stagedHash = ''
    $bin = Join-Path $root 'build\windows-pulseview'
    $toolBin = 'C:\msys64\ucrt64\bin'
    $env:PATH = "$toolBin;$env:PATH"
    $env:QT_QPA_PLATFORM = 'offscreen'
    $executable = Join-Path $bin 'pulseview.exe'
    $objdump = Join-Path $toolBin 'objdump.exe'
    if ((Test-Path -LiteralPath $executable) -and (Test-Path -LiteralPath $objdump)) {
        $architecture = & $objdump -f $executable
        Add-Result 'Native Windows x64 executable' `
            ($LASTEXITCODE -eq 0 -and ($architecture -join "`n") -match 'file format pei-x86-64') `
            "SHA256: $((Get-FileHash -LiteralPath $executable -Algorithm SHA256).Hash)" 'Windows software'
    } else {
        Add-Result 'Native Windows x64 executable' $false 'Executable or objdump is missing.' 'Windows software'
    }
    $manifest = Get-Content -LiteralPath (Join-Path $root 'dependencies.json') -Raw | ConvertFrom-Json
    foreach ($name in @('firmware', 'pulseview', 'libsigrok', 'libsigrokdecode')) {
        $source = Join-Path $root "build\sources\$name"
        $expected = $manifest.$name.commit
        if ($name -eq 'firmware' -or $name -eq 'pulseview') {
            $source = Join-Path $root $name
            $expected = & git rev-parse "HEAD:$name"
        }
        if (Test-Path -LiteralPath $source -PathType Container) {
            $actual = & git -C $source rev-parse HEAD
            Add-Result "$name source pin" `
                ($LASTEXITCODE -eq 0 -and $actual -eq $expected -and -not [string]::IsNullOrWhiteSpace($expected)) `
                "Expected $expected; observed $actual" 'Windows software'
            if ($name -eq 'libsigrok') {
                $python = Join-Path $toolBin 'python.exe'
                if (Test-Path -LiteralPath $python -PathType Leaf) {
                    $fixOutput = & $python (Join-Path $PSScriptRoot 'apply-libsigrok-fixes.py') --check
                    Add-Result "$name managed source correction" ($LASTEXITCODE -eq 0) `
                        ($fixOutput -join "`n") 'Windows software'
                } else {
                    Add-Result "$name managed source correction" $false `
                        'Verified UCRT64 Python is missing; source was not changed.' 'Windows software'
                }
            } else {
                & git -c core.autocrlf=true -C $source diff --quiet HEAD
                Add-Result "$name unchanged tracked source" ($LASTEXITCODE -eq 0) `
                    'A source change requires revalidation before accepting the existing binaries.' 'Windows software'
            }
        } else {
            Add-Result "$name source pin" $false 'Source checkout missing.' 'Windows software'
        }
    }
    if (Invoke-TestProgram $executable '--version' 'runtime') {
        $runtime = Get-Content -LiteralPath (Join-Path $runDirectory 'runtime.stdout.txt') -Raw
        foreach ($pattern in @('raspberrypi-pico', 'i2c', 'spi')) {
            Add-Result "Runtime capability: $pattern" `
                ($runtime -match "(?m)^\s+$pattern\s") `
                'Capability discovery only; not a capture/decoding test.' 'Windows software'
        }
        $sourceVersion = & git -C pulseview rev-parse --short=7 HEAD
        Add-Result 'Runtime matches pinned frontend' `
            ($LASTEXITCODE -eq 0 -and $runtime -match "PulseView .*git-$([regex]::Escape($sourceVersion))\b") `
            "Expected frontend revision $sourceVersion" 'Windows software'
    }
    $stagedExecutable = Join-Path $root 'build\windows-gui\pulseview.exe'
    if (Test-Path -LiteralPath $stagedExecutable -PathType Leaf) {
        $stagedHash = (Get-FileHash -LiteralPath $stagedExecutable -Algorithm SHA256).Hash
        $sourceHash = ''
        if (Test-Path -LiteralPath $executable -PathType Leaf) {
            $sourceHash = (Get-FileHash -LiteralPath $executable -Algorithm SHA256).Hash
        }
        Add-Result 'Staged runtime matches built executable' ($stagedHash -eq $sourceHash) `
            "Staged SHA256: $stagedHash; built SHA256: $sourceHash" 'Windows software'
    }
    $runtimePath = $env:PATH
    $env:PATH = ($env:PATH -split ';' | Where-Object { $_.TrimEnd('\') -ine $toolBin }) -join ';'
    $env:QT_FORCE_STDERR_LOGGING = '1'
    if (Invoke-TestProgram $stagedExecutable '--version' 'staged-runtime') {
        $stagedRuntime = Get-Content -LiteralPath (Join-Path $runDirectory 'staged-runtime.stdout.txt') -Raw
        foreach ($pattern in @('raspberrypi-pico', 'i2c', 'spi')) {
            Add-Result "Staged runtime capability: $pattern" `
                ($stagedRuntime -match "(?m)^\s+$pattern\s") `
                'Runtime test without UCRT64 bin on PATH; not a standalone-distribution certification.' 'Windows software'
        }
    }
    $env:PATH = $runtimePath
    if (Invoke-TestProgram (Join-Path $bin 'test\pulseview-test.exe') '--report_level=short' 'upstream-tests') {
        $summary = (Get-Content -LiteralPath (Join-Path $runDirectory 'upstream-tests.stdout.txt') -Raw) +
            (Get-Content -LiteralPath (Join-Path $runDirectory 'upstream-tests.stderr.txt') -Raw)
        Add-UpstreamSummaryResults $summary
    }
    Add-GeneratorBuildResults (Join-Path (Split-Path $root -Parent) 'xiao_samd21_waveform_generator')
    Add-AcceptanceResults $acceptance $requiredAcceptance[$Step] $stagedHash
}
if ($Step -ge 6) {
    Add-AcceptanceResults $acceptance $requiredAcceptance[$Step]
}

$overall = 'GO'
if ($checks.Count -eq 0 -or @($checks | Where-Object result -eq 'NO-GO').Count -gt 0) {
    $overall = 'NO-GO'
}
$report = [ordered]@{
    test = "test$Step"; step = "step$Step"; startedAt = $started.ToString('o')
    completedAt = (Get-Date).ToString('o'); result = $overall
    sourceCommit = (& git rev-parse HEAD); checks = @($checks.ToArray())
}
if ($Step -eq 5) {
    $software = @($checks | Where-Object scope -eq 'Windows software')
    $report.windowsSoftwareResult = 'NO-GO'
    if ($software.Count -gt 0 -and @($software | Where-Object result -eq 'NO-GO').Count -eq 0) {
        $report.windowsSoftwareResult = 'GO'
    }
}
if ($Step -ge 5) {
    $report.scopeVersion = $scopeVersion
    $report.milestone = $milestones[$Step]
    $report.timeboxMinutes = 30
    $report.deferredChecks = @($acceptance.checks |
        Where-Object { $_.id -notin $requiredAcceptance[$Step] } |
        Select-Object id, status, scope)
    $report.limitations = 'Only this numbered milestone is assessed. Deferred checks are not passed or certified; tests never upload or access hardware.'
    if ($Step -eq 5) {
        $report.outOfScope = @('XIAO upload', 'Physical acquisition', 'Recovery/memory testing', 'Debian/Eee PC validation')
    }
}
$json = $report | ConvertTo-Json -Depth 6
$json | Set-Content -LiteralPath (Join-Path $runDirectory 'result.json') -Encoding UTF8
$json | Set-Content -LiteralPath (Join-Path $resultRoot 'latest.json') -Encoding UTF8
$checks | Format-Table name, result, scope, reason -Wrap
Write-Output "test$Step => $overall; saved: $resultRoot\latest.json"
if ($overall -eq 'NO-GO') { exit 1 }

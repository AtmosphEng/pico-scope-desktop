$ErrorActionPreference = 'Stop'
$runner = Join-Path (Split-Path $PSScriptRoot -Parent) 'scripts\test.ps1'
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($runner, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -gt 0) { throw ($parseErrors | Out-String) }
foreach ($name in @('Add-Result', 'Add-AcceptanceResults', 'Add-GeneratorBuildResults')) {
    $definitions = @($ast.FindAll({
        param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name
    }, $true))
    if ($definitions.Count -ne 1) { throw "Expected one runner function: $name" }
    Invoke-Expression $definitions[0].Extent.Text
}
$failures = 0

function Test-Outcome {
    param([string]$Name, [bool]$ExpectedGo, [scriptblock]$Action)
    $script:checks = New-Object 'System.Collections.Generic.List[object]'
    & $Action
    $actual = $checks.Count -gt 0 -and @($checks | Where-Object result -eq 'NO-GO').Count -eq 0
    if ($actual -ne $ExpectedGo) {
        $script:failures++
        Write-Output "FAIL: $Name"
        $checks | Format-Table -Wrap
    } else {
        Write-Output "PASS: $Name"
    }
}

function New-AcceptedRecord {
    [pscustomobject]@{
        id = 'windows-gui-demo'; status = 'accepted'; evidence = 'Verified fixture evidence'
        acceptedAt = [datetimeoffset]::Now.AddMinutes(-1).ToString('o')
        executableSha256 = ('A' * 64); scope = 'Windows GUI'; description = 'Fixture'
    }
}

Test-Outcome 'Missing required acceptance cannot pass' $false {
    Add-AcceptanceResults ([pscustomobject]@{ checks = @() }) @('windows-gui-demo') ('A' * 64)
}
Test-Outcome 'Duplicate accepted records cannot pass' $false {
    Add-AcceptanceResults ([pscustomobject]@{ checks = @((New-AcceptedRecord), (New-AcceptedRecord)) }) `
        @('windows-gui-demo') ('A' * 64)
}
Test-Outcome 'Pending record cannot pass' $false {
    $record = New-AcceptedRecord
    $record.status = 'pending'
    Add-AcceptanceResults ([pscustomobject]@{ checks = @($record) }) @('windows-gui-demo') ('A' * 64)
}
Test-Outcome 'Missing evidence cannot pass' $false {
    $record = New-AcceptedRecord
    $record.evidence = ''
    Add-AcceptanceResults ([pscustomobject]@{ checks = @($record) }) @('windows-gui-demo') ('A' * 64)
}
Test-Outcome 'Undated acceptance cannot pass' $false {
    $record = New-AcceptedRecord
    $record.acceptedAt = ''
    Add-AcceptanceResults ([pscustomobject]@{ checks = @($record) }) @('windows-gui-demo') ('A' * 64)
}
Test-Outcome 'Future acceptance cannot pass' $false {
    $record = New-AcceptedRecord
    $record.acceptedAt = [datetimeoffset]::Now.AddDays(1).ToString('o')
    Add-AcceptanceResults ([pscustomobject]@{ checks = @($record) }) @('windows-gui-demo') ('A' * 64)
}
Test-Outcome 'Changed GUI binary invalidates acceptance' $false {
    Add-AcceptanceResults ([pscustomobject]@{ checks = @((New-AcceptedRecord)) }) @('windows-gui-demo') ('B' * 64)
}
Test-Outcome 'Unrequired pending work does not gate selected milestone' $true {
    $pending = New-AcceptedRecord
    $pending.id = 'xiao-generator-upload'
    $pending.status = 'pending'
    Add-AcceptanceResults ([pscustomobject]@{ checks = @((New-AcceptedRecord), $pending) }) `
        @('windows-gui-demo') ('A' * 64)
}

$fixture = Join-Path ([System.IO.Path]::GetTempPath()) ('pico-runner-tests-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixture | Out-Null
try {
    $inputs = @('platformio.ini', 'scripts\build.ps1', 'src\main.cpp')
    $artifacts = @('.pio\build\xiao_samd21\firmware.bin', '.pio\build\xiao_samd21\firmware.elf')
    foreach ($relative in ($inputs + $artifacts)) {
        $file = Join-Path $fixture $relative
        New-Item -ItemType Directory -Path (Split-Path $file -Parent) -Force | Out-Null
        'fixture' | Set-Content -LiteralPath $file
    }
    New-Item -ItemType Directory -Path (Join-Path $fixture 'build') | Out-Null
    $build = @{
        result = 'GO'; completedAt = [datetimeoffset]::Now.AddMinutes(-1).ToString('o')
        environment = 'xiao_samd21'; board = 'seeed_xiao'
        inputs = @($inputs | ForEach-Object {
            @{ path = $_; sha256 = (Get-FileHash -LiteralPath (Join-Path $fixture $_)).Hash }
        })
        artifacts = @($artifacts | ForEach-Object {
            @{ path = $_; sha256 = (Get-FileHash -LiteralPath (Join-Path $fixture $_)).Hash }
        })
    }
    $evidence = Join-Path $fixture 'build\latest-build.json'
    $build | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $evidence
    Test-Outcome 'Current successful generator evidence passes' $true {
        Add-GeneratorBuildResults $fixture
    }
    'changed' | Set-Content -LiteralPath (Join-Path $fixture 'src\main.cpp')
    Test-Outcome 'Changed generator source invalidates build' $false {
        Add-GeneratorBuildResults $fixture
    }
    'fixture' | Set-Content -LiteralPath (Join-Path $fixture 'src\main.cpp')
    'new source' | Set-Content -LiteralPath (Join-Path $fixture 'src\added.cpp')
    Test-Outcome 'Added generator input invalidates inventory' $false {
        Add-GeneratorBuildResults $fixture
    }
    Remove-Item -LiteralPath (Join-Path $fixture 'src\added.cpp')
    'changed binary' | Set-Content -LiteralPath (Join-Path $fixture $artifacts[0])
    Test-Outcome 'Changed generator binary invalidates build' $false {
        Add-GeneratorBuildResults $fixture
    }
    'fixture' | Set-Content -LiteralPath (Join-Path $fixture $artifacts[0])
    $build.result = 'NO-GO'
    $build | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $evidence
    Test-Outcome 'Failed generator build cannot pass' $false {
        Add-GeneratorBuildResults $fixture
    }
}
finally {
    $resolved = (Get-Item -LiteralPath $fixture).FullName
    Remove-Item -LiteralPath $resolved -Recurse
}
if ($failures -gt 0) { throw "$failures runner regression cases failed." }
Write-Output 'Runner regression tests => GO'

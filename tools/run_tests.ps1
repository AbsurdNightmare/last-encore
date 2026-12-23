[CmdletBinding()]
param([switch]$Quick)

$ErrorActionPreference = "Stop"
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$godot = Join-Path $projectRoot "..\tools\godot\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path -LiteralPath $godot)) {
    throw "Godot 4.8 console binary not found: $godot"
}

$scratch = Join-Path $PSScriptRoot ".testdata"
if (Test-Path -LiteralPath $scratch) {
    Remove-Item -LiteralPath $scratch -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $scratch | Out-Null
$oldAppData = $env:APPDATA
$oldUtf8 = $env:PYTHONUTF8

try {
    $env:PYTHONUTF8 = "1"
    & python (Join-Path $PSScriptRoot "check_i18n.py")
    if ($LASTEXITCODE -ne 0) {
        throw "i18n check failed"
    }

    $tests = @(
        @{ Name = "controls"; Script = "res://tests/controls.gd" },
        @{ Name = "smoke"; Script = "res://tests/smoke.gd" },
        @{ Name = "relics"; Script = "res://tests/relics.gd" },
        @{ Name = "special_rooms"; Script = "res://tests/special_rooms.gd" }
        @{ Name = "combo"; Script = "res://tests/combo.gd" }
        @{ Name = "stats_panel"; Script = "res://tests/stats_panel.gd" }
        @{ Name = "molten_opera"; Script = "res://tests/molten_opera.gd" }
        @{ Name = "combat_load"; Script = "res://tests/combat_load.gd" }
        @{ Name = "boss_ultimates"; Script = "res://tests/boss_ultimates.gd" }
        @{ Name = "boss_redesigns"; Script = "res://tests/boss_redesigns.gd" }
        @{ Name = "choir_split"; Script = "res://tests/choir_split.gd" }
        @{ Name = "bell_temple_slam"; Script = "res://tests/bell_temple_slam.gd" }
        @{ Name = "diva_current"; Script = "res://tests/diva_current.gd" }
        @{ Name = "queen_masks"; Script = "res://tests/queen_masks.gd" }
        @{ Name = "moon_cocoon"; Script = "res://tests/moon_cocoon.gd" }
        @{ Name = "forge_embers"; Script = "res://tests/forge_embers.gd" }
    )
    if (-not $Quick) {
        $tests += @{ Name = "deep"; Script = "res://tests/deep_smoke.gd" }
    }

    foreach ($test in $tests) {
        $env:APPDATA = Join-Path $scratch $test.Name
        New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
        $oldEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        $output = & $godot --headless --path $projectRoot --quit-after 12000 --script $test.Script 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = $oldEap
	        $output | Where-Object { "$_" -match "^(ok |FAIL |PERF |SMOKE DONE|CONTROLS DONE|RELICS DONE|SPECIAL ROOMS DONE|COMBO DONE|STATS DONE|MOLTEN OPERA DONE|COMBAT LOAD DONE|BOSS ULTIMATES DONE|BOSS REDESIGNS DONE|CHOIR SPLIT DONE|BELL TEMPLE SLAM DONE|DIVA CURRENT DONE|QUEEN MASKS DONE|MOON COCOON DONE|FORGE EMBERS DONE|DEEP DONE|SCRIPT ERROR|Parse Error)" } | ForEach-Object { Write-Host $_ }
        $scriptErrors = @($output | Where-Object { "$_" -match 'SCRIPT ERROR|Parse Error|^FAIL ' })
        $finished = @($output | Where-Object { "$_" -match '^[A-Z ]+ DONE fails=0' }).Count -gt 0
        if ($code -ne 0 -or $scriptErrors.Count -gt 0 -or -not $finished) {
            $output | ForEach-Object { Write-Host $_ }
            throw "Test failed: $($test.Name)"
        }
    }
    Write-Host "All tests passed."
}
finally {
    $env:APPDATA = $oldAppData
    $env:PYTHONUTF8 = $oldUtf8
    if (Test-Path -LiteralPath $scratch) {
        $resolved = (Resolve-Path -LiteralPath $scratch).Path
        if ($resolved.StartsWith((Resolve-Path -LiteralPath $PSScriptRoot).Path, [System.StringComparison]::OrdinalIgnoreCase)) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}

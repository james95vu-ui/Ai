[CmdletBinding()]
param([string] $GodotExe)
$ErrorActionPreference = 'Stop'
if (!$GodotExe) { $GodotExe = $env:VOZ_GODOT_EXE }
if (!$GodotExe -or !(Test-Path -LiteralPath $GodotExe -PathType Leaf)) {
    throw 'Pass -GodotExe or set VOZ_GODOT_EXE.'
}
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\godot')).Path
$qa = Join-Path $env:TEMP ('voz-smoke-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $qa | Out-Null
$previousAppData = $env:APPDATA
$env:APPDATA = $qa
try {
    $cases = @(
        'google_start_gate_test','fast_start_test','settings_signout_test',
        'profile_construction_test','admin_console_test','more_menu_test','city_coin_exchange_ui_test','supercoin_gift_ui_test',
        'personal_coin_cosmetics_test:visual','shop_catalog_purchase_test:visual',
        'personal_daily_tasks_test:visual','attained_rank_test:visual','tap_chest_page_test:visual','supercoin_boost_test','tap_combo_meter_test',
        'construction_ui_test:visual','personal_development_test:visual','personal_income_upgrade_test:visual','workshop_quote_ui_test'
    )
    foreach ($case in $cases) {
        $name = ($case -split ':')[0]
        $log = Join-Path $qa "$name.log"
        $argsForTest = @('--headless','--path',('"' + $project + '"'),'--script',"res://tools/$name.gd",'--log-file',('"' + $log + '"'),'--quit-after','2400')
        if ($case.EndsWith(':visual')) { $argsForTest += @('--','--visual-preview') }
        $test = Start-Process -FilePath $GodotExe -WorkingDirectory $project -ArgumentList $argsForTest -WindowStyle Hidden -Wait -PassThru
        if ($test.ExitCode -ne 0 -or !(Test-Path -LiteralPath $log) -or
                (Select-String -Quiet -LiteralPath $log -Pattern 'SCRIPT ERROR|^ERROR:') -or
                !(Select-String -Quiet -LiteralPath $log -Pattern 'PASS|smoke checks passed')) {
            throw "$name failed. See $log"
        }
        Write-Output "PASS $name"
    }
}
finally { $env:APPDATA = $previousAppData }

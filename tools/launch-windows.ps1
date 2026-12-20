[CmdletBinding()]
param(
    [string] $GodotExe,
    [switch] $Check
)
$ErrorActionPreference = 'Stop'
$repository = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$project = Join-Path $repository 'godot'
if (!$GodotExe) { $GodotExe = $env:VOZ_GODOT_EXE }
if (!$GodotExe) {
    $bundled = Join-Path (Split-Path -Parent $repository) 'Godot\Godot_v4.7.2-stable_win64.exe'
    if (Test-Path -LiteralPath $bundled -PathType Leaf) { $GodotExe = $bundled }
}
if (!$GodotExe) {
    $found = Get-Command 'godot.exe' -ErrorAction SilentlyContinue
    if ($found) { $GodotExe = $found.Source }
}
if (!$GodotExe -or !(Test-Path -LiteralPath $GodotExe -PathType Leaf)) {
    throw 'Godot executable not found. Set VOZ_GODOT_EXE or pass -GodotExe.'
}
$head = (git -c "safe.directory=$repository" -C $repository rev-parse --short HEAD)
if ($LASTEXITCODE -ne 0 -or $head -notmatch '^[0-9a-f]{7,16}$') { throw 'Unable to identify checkout.' }
$changed = @(git -c "safe.directory=$repository" -c core.safecrlf=false -C $repository diff HEAD --ignore-space-at-eol --name-only -- godot supabase)
if ($LASTEXITCODE -ne 0) { throw 'Unable to check local changes.' }
$untracked = @(git -c "safe.directory=$repository" -C $repository ls-files --others --exclude-standard -- godot supabase)
if ($LASTEXITCODE -ne 0) { throw 'Unable to check untracked sources.' }
if ($changed.Count -gt 0 -or $untracked.Count -gt 0) { $head += '+local' }
if ($Check) { Write-Output "Windows checkout: $head"; return }
if (!(Test-Path -LiteralPath (Join-Path $project '.godot\global_script_class_cache.cfg'))) {
    $import = Start-Process -FilePath $GodotExe -WorkingDirectory $project -ArgumentList @('--headless','--editor','--import','--path',('"' + $project + '"')) -WindowStyle Hidden -Wait -PassThru
    if ($import.ExitCode -ne 0) { throw 'Godot could not import project assets.' }
}
Start-Process -FilePath $GodotExe -WorkingDirectory $project -ArgumentList @('--path',('"' + $project + '"'),'--resolution','430x932','--',("--desktop-checkpoint=" + $head)) -WindowStyle Normal

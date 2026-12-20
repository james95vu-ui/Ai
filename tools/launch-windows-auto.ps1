[CmdletBinding()]
param([switch] $Check)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$project = Join-Path $repo 'godot'

function Get-GameSnapshot([string] $Repository) {
    $revision = git -C $Repository rev-parse --verify HEAD
    if ($LASTEXITCODE -ne 0) { return }
    $tree = git -C $Repository rev-parse --verify "$($revision):godot"
    if ($LASTEXITCODE -ne 0) { return }
    [pscustomobject]@{ Revision = $revision; Tree = $tree }
}

function Test-GameSourceClean([string] $Repository, [string] $Revision) {
    git -c core.safecrlf=false -C $Repository diff --quiet --ignore-space-at-eol $Revision -- godot
    if ($LASTEXITCODE -ne 0) { return $false }
    $new = @(git -C $Repository ls-files --others --exclude-standard -- godot)
    return ($LASTEXITCODE -eq 0 -and $new.Count -eq 0)
}

function Get-GameUpdate([string] $Repository, [string] $RunningTree) {
    $candidate = Get-GameSnapshot $Repository
    if ($candidate -and $candidate.Tree -ne $RunningTree -and
        (Test-GameSourceClean $Repository $candidate.Revision)) { return $candidate }
}

$engine = $env:VOZ_GODOT_EXE
if (!$engine) { $engine = Join-Path $repo '..\Godot\Godot_v4.7.2-stable_win64.exe' }
if (!(Test-Path -LiteralPath $engine -PathType Leaf)) { throw 'Godot executable not found.' }
$gameVersion = Get-GameSnapshot $repo
if (!$gameVersion) { throw 'Cannot identify the Windows game checkout.' }
if ($Check) {
    Write-Output ("Auto-update checkout: " + $gameVersion.Revision.Substring(0,7))
    return
}

function Start-Game($Version) {
    $short = $Version.Revision.Substring(0,7)
    if (!(Test-GameSourceClean $repo $Version.Revision)) { $short += '+local' }
    # This is the interactive window the shortcut was clicked to open.
    Start-Process -FilePath $engine -WorkingDirectory $project -PassThru -ArgumentList @(
        '--path', ('"' + $project + '"'), '--resolution', '430x932',
        '--', "--desktop-checkpoint=$short", '--desktop-auto-update')
}

function Import-GameSource {
    $log = Join-Path ([System.IO.Path]::GetTempPath()) "voz-auto-update-$PID.log"
    $import = Start-Process -FilePath $engine -WorkingDirectory $project -PassThru -Wait -WindowStyle Hidden -ArgumentList @(
        '--headless','--editor','--import','--path',('"' + $project + '"'),'--log-file',('"' + $log + '"'))
    return ($import.ExitCode -eq 0 -and (Test-Path -LiteralPath $log) -and
        !(Select-String -Quiet -LiteralPath $log -Pattern 'SCRIPT ERROR|^ERROR:'))
}

$lock = [System.Threading.Mutex]::new($false,'Local\VozrozhdenieCHRWindowsAutoUpdate')
$ownsLock = $false
try {
    try { $ownsLock = $lock.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $ownsLock = $true }
    if (!$ownsLock) { return }
    if (!(Test-Path -LiteralPath (Join-Path $project '.godot\global_script_class_cache.cfg')) -and !(Import-GameSource)) {
        throw 'Godot import failed.'
    }
    $game = Start-Game $gameVersion
    $failedTree = ''
    while (!$game.HasExited) {
        Start-Sleep -Seconds 5
        if ($game.HasExited) { break }
        $candidate = Get-GameUpdate $repo $gameVersion.Tree
        if (!$candidate -or $candidate.Tree -eq $failedTree) { continue }
        if (!(Import-GameSource)) { $failedTree = $candidate.Tree; continue }
        $ready = Get-GameUpdate $repo $gameVersion.Tree
        if ($game.HasExited) { break }
        if (!$ready -or $ready.Tree -ne $candidate.Tree) { continue }
        if (!$game.CloseMainWindow()) { continue }
        if (!$game.WaitForExit(15000)) { break }
        $gameVersion = $ready
        $game = Start-Game $gameVersion
    }
} finally {
    if ($ownsLock) { $lock.ReleaseMutex() }
    $lock.Dispose()
}

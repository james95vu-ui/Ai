$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'launch-windows-auto.ps1') -Check
$fixture = Join-Path ([System.IO.Path]::GetTempPath()) ('voz-auto-test-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $fixture 'godot') -Force | Out-Null
git -C $fixture init -q
Set-Content -LiteralPath (Join-Path $fixture 'godot\screen.gd') -Value 'first'
function Save-Fixture([string] $Message) {
    git -C $fixture add .
    git -C $fixture -c user.email=fixture@example.invalid -c user.name=Fixture -c commit.gpgsign=false commit -qm $Message
    if ($LASTEXITCODE -ne 0) { throw 'Test commit failed.' }
}
Save-Fixture 'initial'
$running = Get-GameSnapshot $fixture
if (Get-GameUpdate $fixture $running.Tree) { throw 'Restarted without a change.' }
Set-Content -LiteralPath (Join-Path $fixture 'readme.txt') -Value 'notes'
Save-Fixture 'docs-only'
if (Get-GameUpdate $fixture $running.Tree) { throw 'Docs-only changes restarted the game.' }
Set-Content -LiteralPath (Join-Path $fixture 'godot\screen.gd') -Value 'second'
if (Get-GameUpdate $fixture $running.Tree) { throw 'Uncommitted edits restarted the game.' }
Save-Fixture 'game update'
$newAsset = Join-Path $fixture 'godot\new-asset.svg'
Set-Content -LiteralPath $newAsset -Value '<svg />'
if (Get-GameUpdate $fixture $running.Tree) { throw 'Untracked game files restarted the game.' }
Save-Fixture 'game asset'
$update = Get-GameUpdate $fixture $running.Tree
if (!$update -or $update.Tree -eq $running.Tree) { throw 'Missing committed game update.' }
if (Get-GameUpdate $fixture $update.Tree) { throw 'The same update would restart repeatedly.' }
Write-Output 'PASS Windows auto-update: unchanged, docs, dirty, untracked, committed, no repeat.'

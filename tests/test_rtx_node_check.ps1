# SPDX-License-Identifier: GPL-2.0-only
# Exercise the operator's read-only Check command with synthetic inventory.
#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent $PSScriptRoot
. (Join-Path $kit 'RTX.ps1')

$cards = @(
    [pscustomobject]@{ Label = 'GeForce RTX 3090'; Bdf = '0000:01:00.0' },
    [pscustomobject]@{ Label = 'GeForce RTX 4070 SUPER'; Bdf = '0000:02:00.0' }
)
$messages = [System.Collections.Generic.List[string]]::new()
function Write-Host([string]$Object) { $messages.Add($Object) }
function Out-Host { process { } }
function Get-RtxInventory { $cards | Select-Object -First $cardCount }
function Get-RtxBootProblems { $bootProblem }
function Get-RtxUsbTargetInfo([string]$Letter) {
    if ($Letter -ne 'E') { throw 'Unexpected target requested by Check.' }
    if ($usbProblem) { throw $usbProblem }
    [pscustomobject]@{ Letter = 'E'; DiskNumber = 7; FileSystem = 'FAT32'; SizeBytes = 16GB }
}
function Get-RtxEngineManifest { throw 'A read-only check must not start a build or write.' }
function Invoke-Check([string]$Letter) {
    $messages.Clear()
    Invoke-RtxKit $kit 'Check' $Letter $kit 'unused' '' $false
    return ($messages -join [Environment]::NewLine)
}

$cardCount = 1
$bootProblem = @()
$usbProblem = $null
$text = Invoke-Check ''
if ($text -notmatch 'cards detected on this node: 1' -or $text -notmatch 'none selected' -or
    $text -notmatch 'Windows prerequisites passed') { throw "Unexpected single-card check: $text" }

$cardCount = 2
$text = Invoke-Check 'E'
if ($text -notmatch 'cards detected on this node: 2' -or $text -notmatch 'Selected USB: E:' -or
    $text -notmatch 'Disk 7' -or $text -notmatch '16([.,]0+)? GiB' -or $text -notmatch 'FAT32') {
    throw "Missing node or target identification: $text"
}

$bootProblem = 'Synthetic Windows prerequisite unavailable.'
$usbProblem = 'Synthetic protected source disk.'
$text = Invoke-Check 'E'
if ($text -notmatch 'Node check blocked' -or $text -notmatch [regex]::Escape($bootProblem) -or
    $text -notmatch [regex]::Escape($usbProblem) -or $text -match 'Windows prerequisites passed') {
    throw "Missing or contradictory refusal: $text"
}
# Dot-sourcing sets PSScriptRoot earlier than powershell.exe -File. Exercise the
# latter in a separate process with the real entry point and a read-only fixture.
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('rtx-node-check-' + [guid]::NewGuid().ToString('N'))
$fixtureModules = Join-Path $fixture 'rtx'
$fixtureScript = Join-Path $fixture 'RTX.ps1'
$inventoryFixture = @'
if ($WorkDirectory -ne (Join-Path (Split-Path -Parent $PSScriptRoot) '.local/rtx')) {
    throw 'Default work folder did not resolve relative to the script.'
}
function Get-RtxInventory { [pscustomobject]@{Label='Fixture GPU';Bdf='0000:01:00.0'} }
function Get-Partition { [pscustomobject]@{IsSystem=$true;Guid=[guid]::Empty;DiskNumber=0} }
function Get-Disk { [pscustomobject]@{PartitionStyle='GPT'} }
function Confirm-SecureBootUEFI { $false }
function Get-BitLockerVolume { [pscustomobject]@{VolumeStatus='FullyDecrypted';ProtectionStatus='Off';EncryptionPercentage=0} }
function Get-ItemProperty { [pscustomobject]@{HiberbootEnabled=0} }
'@
$fixtureFiles = @($fixtureScript) + @('Inventory.ps1', 'Build.ps1', 'Media.ps1' | ForEach-Object { Join-Path $fixtureModules $_ })
try {
    $null = [IO.Directory]::CreateDirectory($fixtureModules)
    [IO.File]::Copy((Join-Path $kit 'RTX.ps1'), $fixtureScript)
    [IO.File]::WriteAllText($fixtureFiles[1], $inventoryFixture)
    [IO.File]::WriteAllText($fixtureFiles[2], '')
    [IO.File]::WriteAllText($fixtureFiles[3], '')
    $console = & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -File $fixtureScript -Action Check
    if ($LASTEXITCODE -ne 0 -or ($console -join ' ') -notmatch 'cards detected on this node: 1') {
        throw 'The normal Windows PowerShell -File entry point did not complete the node check.'
    }
} finally {
    foreach ($file in $fixtureFiles) { [IO.File]::Delete($file) }
    if ([IO.Directory]::Exists($fixtureModules)) { [IO.Directory]::Delete($fixtureModules) }
    if ([IO.Directory]::Exists($fixture)) { [IO.Directory]::Delete($fixture) }
}
'PASS read-only node checks: single card, mixed pair, selected disk, blocked reasons and Windows PowerShell -File startup.'

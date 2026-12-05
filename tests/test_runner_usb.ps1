# SPDX-License-Identifier: GPL-2.0-only
# Storage queries and the source-disk guard are fixtures. No physical storage access.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../Start.ps1')

function Assert-True($Condition, [string]$Reason) { if (!$Condition) { throw $Reason } }
function Part($Letter, $Number) {
    [pscustomobject]@{DriveLetter=$Letter; DiskNumber=$Number; IsSystem=$false; IsBoot=$false}
}
function Get-Partition($Volume) {
    if ($Volume) { return $rows | Where-Object DriveLetter -eq $Volume.DriveLetter }
    $rows
}
function Get-Disk($Number,$Partition) {
    if ($Partition) { $Number = $Partition.DiskNumber }
    $script:fixtureDisks[$Number]
}
function Get-Volume($DriveLetter) {
    $volume = $script:fixtureVolumes[[string]$DriveLetter]
    if ($script:swapLetter -eq $DriveLetter -and $script:letterReads++ -gt 0) {
        $volume = $volume.PSObject.Copy()
        $volume.UniqueId = 'replacement-private'
    }
    $volume
}
function Assert-RtxSeparateSetupDisk($TargetDisk) {
    if ($TargetDisk.Number -eq $protectedDisk) { throw 'The selected USB contains Setup. Select a different physical disk.' }
    if ($TargetDisk.Number -eq $unresolvedDisk) { throw 'Windows could not verify that Setup and the selected USB are on separate physical disks.' }
}
function Get-Refusal([string]$Letter) {
    try { $null = Get-UGUsbSelection $Letter } catch { return $_.Exception.Message }
    throw 'Unexpected USB selection.'
}

$protectedDisk = 2
$unresolvedDisk = 4
$script:fixtureDisks = @{}
foreach ($n in 2,3,4,5,6) {
    $script:fixtureDisks[$n] = [pscustomobject]@{Number=$n; BusType='USB'; IsBoot=$false; IsSystem=$false; SerialNumber='private-serial'; UniqueId="private-$n"}
}
$script:fixtureDisks[6].BusType = 'NVMe'
$script:fixtureVolumes = @{}
foreach ($letter in 'R','S','T','U','V') {
    $script:fixtureVolumes[$letter] = [pscustomobject]@{DriveLetter=$letter; FileSystem='FAT32'; Size=8GB; UniqueId="private-volume-$letter"}
}
$rows = @((Part R 2),(Part S 3),(Part T 4),(Part V 6))
$selected = Get-UGUsbSelection
$summary = Format-RtxUsbTargetInfo $selected
Assert-True ($summary -match 'S:' -and $summary -match 'Disk 3' -and $summary -match '8 GiB' -and
    $summary -notmatch 'private') 'Wrong drive, disk, capacity or private metadata in summary.'
$script:fixtureVolumes['S'].Size = $null
Assert-True ((Format-RtxUsbTargetInfo (Get-UGUsbSelection S)) -notmatch 'GiB') 'Missing size printed as zero.'
$script:fixtureVolumes['S'].Size = 0
Assert-True ((Format-RtxUsbTargetInfo (Get-UGUsbSelection S)) -notmatch 'GiB') 'Unknown zero size was printed.'
$script:swapLetter = 'S'
$script:letterReads = 0
Assert-True ((Get-Refusal S) -match 'volume changed during inspection') 'Shared target check lost the swapped-letter refusal.'
$script:swapLetter = $null

Assert-True ((Get-Refusal V) -match 'V:.*does not identify.*USB') 'Wrong bus refusal unclear.'
Assert-True ((Get-Refusal R) -match 'R:.*containing Setup is protected') 'Setup disk refusal unclear.'
Assert-True ((Get-Refusal T) -match 'T:.*could not verify separation') 'Unknown physical identity accepted.'
Assert-True ((Get-Refusal Z) -match 'Z:.*did not report') 'Missing letter refusal unclear.'
$script:fixtureDisks[3].IsBoot = $true
Assert-True ((Get-Refusal S) -match 'system or boot storage is protected') 'Boot disk refusal unclear.'
$script:fixtureDisks[3].IsBoot = $false
$script:fixtureVolumes['S'].FileSystem = 'NTFS'
Assert-True ((Get-Refusal S) -match 'requires an existing FAT32') 'Wrong file system refusal unclear.'
$noCandidates = Get-Refusal
Assert-True ($noCandidates -match 'No eligible' -and $noCandidates -match 'Setup is protected' -and
    $noCandidates -notmatch 'private') 'Automatic selection lost its refusal reasons.'
$script:fixtureVolumes['S'].FileSystem = 'FAT32'
$rows += Part U 5
$multiple = Get-Refusal
Assert-True ($multiple -match 'Multiple eligible' -and $multiple -match 'S:.*Disk 3' -and
    $multiple -match 'U:.*Disk 5' -and $multiple -notmatch 'private') 'Ambiguous candidates not identified.'
'Legacy USB selection and refusal diagnostics passed with fixture storage.'

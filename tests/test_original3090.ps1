# SPDX-License-Identifier: GPL-2.0-only
# Offline tests. Use synthetic checkouts, hardware rows, assets and a recording entry point.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../Start.ps1')
$script:passed=0
function Assert-Original($Condition,[string]$Message) {
    if(!$Condition){throw $Message}
    $script:passed++
}
function Write-Fixture([string]$Path,[string]$Text) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path,$Text)
}
function New-VideoRow([string]$Device,[string]$Instance='A') {
    [pscustomobject]@{Name='NVIDIA fixture';PNPDeviceID="PCI\VEN_10DE&DEV_$Device&SUBSYS_123410DE\$Instance"}
}
function Get-CimInstance {
    [CmdletBinding()]param([string]$ClassName,[string[]]$Property)
    if($ClassName -ne 'Win32_VideoController'){throw 'Unexpected inventory lookup.'}
    $script:videoRows
}
function Get-Command {
    [CmdletBinding()]param([string]$Name,[string]$CommandType)
    if($Name -ne 'git.exe'){throw 'Unexpected tool lookup.'}
    [pscustomobject]@{Source='git'}
}
function git {
    if($args[0] -ne '-C' -or $args[1] -ne $legacy){throw 'Unexpected Git operation.'}
    if($args[2] -eq 'rev-parse'){return $pin}
    if($args[2] -ne 'diff' -or $args -notcontains '--quiet'){throw 'Expected only a clean-tree check.'}
}

$root=Join-Path ([IO.Path]::GetTempPath()) ('original3090-tests-'+[guid]::NewGuid().ToString('N'))
$pin='75071aa134616c3d65ad315e0cf2810bf34b191b'
$legacy=Join-Path $root 'Windows-GPU-UNLOCK'
$paired=Join-Path $root 'Windows-GPU-UNLOCK-dual-dev'
$sourceScript=Join-Path $root 'Get-Source.ps1'
$entry=Join-Path $legacy 'research/profile/new-machine.ps1'
$envelope=Join-Path $legacy 'research/profile/proven.json'
$assets=Join-Path $legacy 'assets'
$calls=New-Object 'System.Collections.Generic.List[string]'
$LASTEXITCODE=0
$null=New-Item -ItemType Directory -Path $root
try {
    Copy-Item -LiteralPath (Join-Path $script:UGKitRoot 'Get-Source.ps1') -Destination $sourceScript
    $script:UGKitRoot=$root
    Write-Fixture (Join-Path $root 'experimental/dual-gpu/source.json') '{"CanBuildGenericDualUnlock":true}'
    Write-Fixture (Join-Path $root 'experimental/dual-gpu/Get-Source.ps1') "throw 'Unexpected pair dispatch.'"
    $preview=(& $sourceScript -Original3090) -join ' '
    Assert-Original ($preview.Contains($pin) -and $preview.Contains('0ebdb1c6308b6a2072be5bf04513472942541956')) 'Preview lost the original source pins.'
    Assert-Original ($preview.Contains($legacy) -and !(Test-Path -LiteralPath $legacy)) 'Preview must target the original folder without creating it.'
    $conflict=''
    try {& $sourceScript -Original3090 -DualGpu | Out-Null} catch {$conflict=$_.Exception.Message}
    Assert-Original ($conflict -match 'Original3090' -and $conflict -match 'DualGpu') 'Conflicting source routes were not rejected.'

    Write-Fixture $entry @'
[CmdletBinding()]
param($Drive,$WindowsEspGuid,$Assets,$Python,$Clang,$LldLink,[switch]$StageUnlock)
$calls.Add("$Drive/$([bool]$StageUnlock)")
'@
    Write-Fixture (Join-Path $legacy 'deps/edk2/MdePkg/Include/Uefi.h') 'fixture'
    Write-Fixture (Join-Path $paired 'research/dual/new-machine.ps1') "throw 'Unexpected paired entry.'"
    Assert-Original ((Get-UGDefaultRepository) -eq $paired) 'Regular paired selection changed.'
    Assert-Original ((Get-UGDefaultRepository -Original3090) -eq $legacy) 'A paired checkout shadowed the original.'
    $redirect=Get-UGRepositoryCheck $paired -Original3090
    Assert-Original ($redirect.Status -eq 'BLOCKED' -and $redirect.Detail -match 'single-card') 'Explicit paired checkout accepted for original mode.'
    $source=Get-UGRepositoryCheck $legacy -Original3090
    Assert-Original ($source.Status -eq 'PASS' -and $source.Workflow -eq 'legacy' -and $source.Revision -eq $pin) 'Original pinned source was not recognized.'

    Write-Fixture $envelope '{"probe_device_ids":["220410DE","220310de","248410de"]}'
    $card=New-VideoRow '2204'
    $script:videoRows=@($card,[pscustomobject]@{Name='Intel fixture';PNPDeviceID='PCI\VEN_8086&DEV_1234\B'})
    $gpu=Get-UGGpuCheck $legacy -Original3090
    Assert-Original ($gpu.Status -eq 'CANDIDATE' -and $gpu.TargetCount -eq 1) 'An integrated display blocked the single RTX 3090.'
    foreach($other in '2203','2484','2684') {
        $script:videoRows=@(New-VideoRow $other)
        Assert-Original ((Get-UGGpuCheck $legacy -Original3090).Status -eq 'BLOCKED') "Original mode accepted $other."
    }
    foreach($second in '2204','2484','2684') {
        $script:videoRows=@($card,(New-VideoRow $second 'B'))
        Assert-Original ((Get-UGGpuCheck $legacy -Original3090).Status -eq 'BLOCKED') "Original mode ignored the additional $second."
    }
    $script:videoRows=@($card)

    # A top-level JSON array is emitted differently by Windows PowerShell 5.1 and PowerShell 7.
    $items=foreach($i in 1..5) {
        $path=Join-Path $assets "asset-$i.bin"
        Write-Fixture $path "sample $i"
        [pscustomobject]@{Name="asset-$i.bin";Bytes=8;Sha256=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash}
    }
    Write-Fixture (Join-Path $legacy 'unlock/assets.json') (ConvertTo-Json -InputObject $items)
    $assetCheck=Get-UGAssetCheck $legacy $assets
    Assert-Original ($assetCheck.Status -eq 'PASS') 'A valid five-entry JSON manifest failed validation.'

    $config=@{Repo=$legacy;Workflow=$source.Workflow;TargetCount=$gpu.TargetCount;Drive='Z';Assets=$assets;WindowsEspGuid=[guid]::NewGuid()}
    $ready=@{Config=$config;Checks=@($source,$gpu,$assetCheck);CaptureCount=1}
    Assert-Original ((Get-UGPipelineEntry $config) -eq $entry) 'Original mode selected the wrong entry point.'
    foreach($step in 'Build','StageUnlock') {
        Assert-Original (!(Invoke-UGExecution $ready $step $true).WillExecute) "$step allowed with only one capture."
    }
    $null=Invoke-UGExecution $ready Probe $true
    $ready.CaptureCount=2
    Assert-Original (!(Invoke-UGExecution $ready Probe $true).WillExecute) 'Probe allowed over two complete captures.'
    $null=Invoke-UGExecution $ready Build $false
    $null=Invoke-UGExecution $ready Build $true
    $null=Invoke-UGExecution $ready StageUnlock $true
    Assert-Original (($calls -join ',') -ceq 'Z/False,Z/False,Z/True') 'Unexpected legacy dispatch count or staging flag.'
    Write-Fixture $path 'modified'
    Assert-Original ((Get-UGAssetCheck $legacy $assets).Status -eq 'BLOCKED') 'Same-length asset corruption went undetected.'
    Write-Fixture $envelope '{"probe_device_ids":["220310de"]}'
    Assert-Original ((Get-UGGpuCheck $legacy -Original3090).Status -eq 'BLOCKED') 'The local ID list overrode the upstream envelope.'
    Write-Output "PASS $script:passed offline original RTX 3090 assertions."
} finally {
    $resolved=[IO.Path]::GetFullPath($root)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')
    if([IO.Path]::GetDirectoryName($resolved) -ne $temp -or [IO.Path]::GetFileName($resolved) -notmatch '^original3090-tests-[a-f0-9]{32}$'){throw 'Unexpected test directory.'}
    Remove-Item -LiteralPath $resolved -Recurse -Force
}

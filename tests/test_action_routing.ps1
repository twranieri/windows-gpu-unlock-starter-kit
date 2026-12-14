# SPDX-License-Identifier: GPL-2.0-only
# Exercise action dispatch without inspecting this computer or writing any files.
$ErrorActionPreference='Stop'
$kit=Split-Path -Parent $PSScriptRoot
. (Join-Path $kit 'RTX.ps1')
$script:checks=0
function Assert-Route($Condition,[string]$Message) {
    if(!$Condition){throw $Message}
    $script:checks++
}
Assert-Route ($WorkDirectory -eq (Join-Path $kit '.local/rtx')) 'Default work folder should be local to the kit.'
& {
    $custom=Join-Path $kit 'fixture-work'
    . (Join-Path $kit 'RTX.ps1') -WorkDirectory $custom
    Assert-Route ($WorkDirectory -ceq $custom) 'Explicit work folder was replaced.'
}

function Get-RtxInventory {[pscustomobject]@{Label='Fixture RTX 3090';Device='2204';Family='ga102'}}
function Get-RtxBootProblems {$script:steps+='Readiness'}
function Get-RtxEngineManifest {$script:steps+='Manifest'}
function Get-RtxVerifiedPackage {$script:steps+='Verify'}
function Get-RtxUsbRoot {$script:steps+='USB';return 'fixture'}
function Publish-RtxProbe {$script:steps+='Probe'}
function Publish-RtxUnlock {$script:steps+='StageUnlock'}
function New-RtxPackage {
    $script:steps+='Build'
    throw 'Fixture stopped before build'
}

function Test-RtxAction([string]$Name,[bool]$ExecuteAction,[string]$Expected) {
    function Out-Host {process {}} # Suppress the repeated fixture inventory table.
    $script:steps=@()
    try {
        Invoke-RtxKit $kit $Name 'E' $work 'cargo' '' $ExecuteAction *> $null
    } catch {
        if($_.Exception.Message -ne 'Fixture stopped before build'){throw}
    }
    $actual=$script:steps -join ','
    Assert-Route ($actual -ceq $Expected) "Action '$Name' expected '$Expected', got '$actual'."
}

$work=Join-Path $kit ([guid]::NewGuid().ToString('N'))
foreach($name in 'Check','check','CHECK'){Test-RtxAction $name $true 'Readiness'}
foreach($name in 'Build','build','bUiLd'){Test-RtxAction $name $true 'Manifest,Build'}
foreach($name in 'Probe','probe','pRoBe'){Test-RtxAction $name $true 'Manifest,Readiness,Verify,USB,Probe'}
foreach($name in 'StageUnlock','stageunlock','STAGEUNLOCK'){Test-RtxAction $name $true 'Manifest,Readiness,Verify,USB,StageUnlock'}
foreach($name in 'build','probe','stageunlock'){Test-RtxAction $name $false ''}
$script:steps=@()
$refused=$false
try {Invoke-RtxKit $kit 'Unknown' 'E' $work 'cargo' '' $true *> $null} catch {$refused=$true}
Assert-Route ($refused -and !$script:steps.Count) 'Unknown action reached the engine.'

function Test-SetupRoute([string]$Launcher,[string]$Name) {
    # Replace only the child script lookup, so the real guide never runs.
    function Join-Path($Path,$ChildPath) {
        if($ChildPath -cne 'rtx/Setup.ps1'){throw "Unexpected launcher path $ChildPath"}
        return {param($Node,$Cargo,[switch]$Plan) if($Plan){'Setup plan'}}
    }
    $options=@{Plan=$true;Node='fixture'}
    if($Name){$options.Action=$Name}
    $result=& $Launcher @options
    Assert-Route ($result -ceq 'Setup plan') "Launcher did not route '$Name' to guided setup."
}
foreach($name in '','Setup','setup','sEtUp'){Test-SetupRoute (Join-Path $kit 'Unlock.ps1') $name}
"PASS $script:checks offline action routing assertions."

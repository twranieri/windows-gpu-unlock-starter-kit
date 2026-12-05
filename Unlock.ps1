# SPDX-License-Identifier: GPL-2.0-only
#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Setup','Check','Build','Probe','StageUnlock','Inventory','Stock','Unlocked','Compare')]
    [string]$Action='Setup',
    [ValidatePattern('^[D-Zd-z]$')][string]$Drive,
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$')][string]$Node=$env:COMPUTERNAME,
    [string]$WorkDirectory,
    [string]$Python='python',
    [string]$Cargo='cargo',
    [string]$Inputs,
    [string]$Output,
    [string]$Before,
    [string]$After,
    [switch]$Execute,
    [switch]$Plan
)
$ErrorActionPreference='Stop'
if(!$Node){$Node='local-node'}
if($Action -ceq 'Setup') {
    $parameters=@{Node=$Node;Cargo=$Cargo;Plan=$Plan}
    if($WorkDirectory){$parameters.WorkDirectory=$WorkDirectory}
    if($Drive){$parameters.Drive=$Drive}
    if($Inputs){$parameters.Inputs=$Inputs}
    & (Join-Path $PSScriptRoot 'rtx/Setup.ps1') @parameters
    return
}
if($Plan){throw '-Plan is supported by guided Setup only; other actions retain their existing -Execute behavior.'}
if(!$WorkDirectory){$WorkDirectory=Join-Path $PSScriptRoot ('.local/nodes/'+$Node)}
if($Action -in @('Check','Build','Probe','StageUnlock')) {
    $parameters=@{Action=$Action;WorkDirectory=$WorkDirectory;Cargo=$Cargo;Execute=$Execute}
    if($Drive){$parameters.Drive=$Drive}
    if($Inputs){$parameters.Inputs=$Inputs}
    & (Join-Path $PSScriptRoot 'RTX.ps1') @parameters
    return
}
if(!$Output){$Output=Join-Path $WorkDirectory ('reports/'+$Action.ToLowerInvariant()+'-'+[DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfff')+'.json')}
$arguments=@((Join-Path $PSScriptRoot 'gpu-nodes.py'))
switch($Action) {
    'Inventory' {$arguments+=@('inventory','--node',$Node)}
    'Stock' {$arguments+=@('benchmark','--node',$Node,'--label','stock')}
    'Unlocked' {$arguments+=@('benchmark','--node',$Node,'--label','unlocked')}
    'Compare' {
        if(!$Before -or !$After){throw 'Compare needs -Before and -After node/fleet benchmark files.'}
        $arguments+=@('compare','--before',$Before,'--after',$After)
    }
}
$arguments+=@('--output',$Output)
if($Execute -and $Action -in @('Stock','Unlocked')){$arguments+='--execute'}
& $Python @arguments
if($LASTEXITCODE -ne 0){throw 'Node command failed; inspect the result file and terminal output.'}
Write-Host ('Result: '+[IO.Path]::GetFullPath($Output))

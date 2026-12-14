# SPDX-License-Identifier: GPL-2.0-only
# Test the interactive launcher without running Git, Python or hardware checks.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../Start-3090.ps1')
$script:checks=0
function Assert-Menu($Ok,$Why) {if(!$Ok){throw $Why};$script:checks++}
function Read-Host($Prompt) {return $script:answers.Dequeue()}
function Write-Host {}
function Join-Path($Path,$ChildPath) {
    switch($ChildPath) {
        'Get-Source.ps1' {return {
            param([switch]$Original3090,[switch]$Execute)
            Assert-Menu $Original3090 'Source selection lost the 3090 switch.'
            $script:calls+="Source/$([bool]$Execute)"
        }}
        'Start.ps1' {return {
            param([switch]$Original3090,[string]$Action,[string]$Drive,[switch]$Execute,[switch]$PassThru)
            Assert-Menu $Original3090 'Action lost the 3090 switch.'
            $script:calls+="$Action/$Drive/$([bool]$Execute)"
            if($PassThru){return [pscustomobject]@{PlanOnly=$true;Blockers=$script:blocked}}
        }}
        default {return Microsoft.PowerShell.Management\Join-Path $Path $ChildPath}
    }
}
function py.exe {
    $script:calls+='Assets/'+($args -contains '--execute')
    Assert-Menu (($args -contains '--download') -eq ($args -contains '--execute')) 'Download consent was lost.'
    $repo=$args[([array]::IndexOf($args,'--windows-repo')+1)]
    Assert-Menu ((Split-Path -Leaf $repo) -ceq 'Windows-GPU-UNLOCK') 'Wrong asset destination.'
    $script:LASTEXITCODE=0
}
function Test-Menu([string[]]$Replies,[string]$Expected,[switch]$Blocked) {
    $script:answers=[Collections.Generic.Queue[string]]::new($Replies)
    $script:calls=@()
    $script:blocked=@()
    if($Blocked){$script:blocked+= 'missing check'}
    Invoke-Original3090Menu
    Assert-Menu ($script:answers.Count -eq 0 -and ($script:calls -join ',') -ceq $Expected) "Unexpected menu path for $Replies ($script:calls)."
}
Test-Menu @('q') ''
Test-Menu @('') ''
Test-Menu @('1','') 'Source/False'
Test-Menu @('1','GET') 'Source/False,Source/True'
Test-Menu @('2') 'Check//False'
Test-Menu @('3','') 'Assets/False'
Test-Menu @('3','PREPARE') 'Assets/False,Assets/True'
foreach($item in @{'4'='Probe';'5'='Build';'6'='StageUnlock'}.GetEnumerator()) {
    $step=$item.Value
    Test-Menu @($item.Key,'E') "$step/E/False" -Blocked
    Test-Menu @($item.Key,'E',"$step F") "$step/E/False"
    Test-Menu @($item.Key,'E',"$step E") "$step/E/False,$step/E/True"
}
"PASS $script:checks offline original menu checks."

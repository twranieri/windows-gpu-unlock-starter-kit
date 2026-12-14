# SPDX-License-Identifier: GPL-2.0-only
#Requires -Version 5.1
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'

function Invoke-Original3090Menu {
    Write-Host @'

  RTX 3090  |  Original single-card workflow (v0.1.1)
  Use Start-Unlock.cmd for other RTX 30/40 cards and multiple GPUs.
  Read docs\RTX3090.md first. Run as administrator for full checks.

  1   Get the original source files
  2   Check this PC and count captures (read-only)
  3   Prepare local assets
  4   Probe USB for two separate cold captures
  5   Build and test this PC's profile
  6   Stage the verified build on the USB
  Q   Quit

'@
    $choice=Read-Host 'Choose one step, or press Enter to quit'
    $source=Join-Path $PSScriptRoot 'Get-Source.ps1'
    $runner=Join-Path $PSScriptRoot 'Start.ps1'
    switch($choice) {
        '' {return}
        'Q' {return}
        '1' {
            & $source -Original3090
            if((Read-Host 'Type GET to download the pinned sources') -ceq 'GET'){
                & $source -Original3090 -Execute
            }
            return
        }
        '2' {& $runner -Original3090 -Action Check;return}
        '3' {
            $arguments=@('-3.14',(Join-Path $PSScriptRoot 'prepare-assets.py'),
                '--firmware-repo',(Join-Path $PSScriptRoot 'gpu-unlock-firmware-source'),
                '--windows-repo',(Join-Path $PSScriptRoot 'Windows-GPU-UNLOCK'),
                '--work-dir',(Join-Path $PSScriptRoot 'asset-work'))
            & py.exe @arguments
            if($LASTEXITCODE -ne 0){throw 'Asset check failed. Review the source and tool requirements.'}
            if((Read-Host 'Type PREPARE to download inputs and prepare local assets') -ceq 'PREPARE'){
                & py.exe @arguments --download --execute
                if($LASTEXITCODE -ne 0){throw 'Asset preparation failed.'}
            }
            return
        }
        '4' {$step='Probe'}
        '5' {$step='Build'}
        '6' {$step='StageUnlock'}
        default {throw 'Choose a listed step.'}
    }
    $letter=Read-Host 'Dedicated FAT32 USB drive letter (D through Z, no colon)'
    if($letter -notmatch '^[D-Z]$'){throw 'No valid drive letter selected.'}
    $plan=@{Original3090=$true;Action=$step;Drive=$letter}
    $preview=& $runner @plan -PassThru
    if(!$preview.PlanOnly -or $preview.Blockers.Count){return}
    $confirmation="$step $($letter.ToUpperInvariant())"
    if((Read-Host "Type $confirmation to run this step, or press Enter to cancel") -ceq $confirmation){
        & $runner @plan -Execute
    }
}

if($MyInvocation.InvocationName -ne '.'){Invoke-Original3090Menu}

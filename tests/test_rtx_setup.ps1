# SPDX-License-Identifier: GPL-2.0-only
# Complete wizard journeys against temporary placeholder packages/USB folders.
# Hardware, elevation, registry access and shutdown are forbidden in this test.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../rtx/Setup.ps1')
$script:checks=0
$script:root=Join-Path ([IO.Path]::GetTempPath()) ('rtx-setup-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($script:root)
function Assert-Setup($value,[string]$message){if(!$value){throw $message};$script:checks++}
function Assert-Refused([scriptblock]$action,[string]$message){$bad=$false;try{& $action | Out-Null}catch{$bad=$true};Assert-Setup $bad $message}
function Test-RtxSetupAdmin {return $true}
function Get-RtxSetupMachine {return ('a'*64)}
function Get-RtxSetupBoot {return $script:boot}
function Get-RtxInventory {if($script:inventoryError){throw 'fixture: unknown GPU'};return $script:targets}
function Get-RtxBootProblems {return $script:problems}
function Get-RtxEngineManifest {return [pscustomobject]@{SourceCommit=('1'*40);PatchSha256=('2'*64)}}
function Get-RtxSetupUsbCandidates {return $script:usb}
function Get-CimInstance {throw 'Real hardware query forbidden.'}
function Get-Partition {throw 'Real disk enumeration forbidden.'}
function Start-Process {throw 'Real elevation forbidden.'}
function Stop-Computer {throw 'Real shutdown forbidden.'}
function Read-Host([string]$Prompt) {
    if(!$script:answers.Count){throw "Unexpected question: $Prompt"}
    return $script:answers.Dequeue()
}
function Show-RtxSetupBoot([string]$Kind,[string]$Letter){$script:guidance.Add($Kind)}
function Invoke-RtxKit($KitRoot,$Action,$Drive,$Work,$Cargo,$Inputs,$Execute) {
    if($Action -cne 'Build' -or !$Execute){throw 'Unexpected engine action.'}
    $script:builds++
    $package=Join-Path $Work 'package'
    [void][IO.Directory]::CreateDirectory((Join-Path $package 'assets'))
    foreach($name in @(Get-RtxPackagePaths $script:targets)) {
        [IO.File]::WriteAllText((Join-Path $package $name),('SYNTHETIC-'+$name))
    }
    New-RtxPackageReceipt $package $script:targets (Get-RtxEngineManifest)
}
function New-Case([int]$Count,[string]$Name) {
    $script:work=Join-Path $script:root ($Name+'-work')
    $usbRoot=Join-Path $script:root ($Name+'-usb')
    [void][IO.Directory]::CreateDirectory($usbRoot)
    $script:targets=@(foreach($i in 1..$Count){
        [pscustomobject]@{Bdf=('0000:{0:x2}:00.0' -f $i);Device=$(if($i%2){'2204'}else{'2684'});
          Subsystem='123410de';Family=$(if($i%2){'ga102'}else{'ad102'});MemoryMiB=24576;Label="Synthetic card $i"}
    })
    $script:usb=@([pscustomobject]@{Letter='E';Root=$usbRoot;Label='SYNTHETIC';GiB=8;Identity=('b'*64)})
    $script:answers=[Collections.Generic.Queue[string]]::new()
    $script:guidance=[Collections.Generic.List[string]]::new()
    $script:builds=0;$script:boot='2026-12-01T08:15:30.1234560Z';$script:problems=@();$script:inventoryError=$false
}
function Run-Setup {
    Invoke-RtxSetup -KitRoot (Split-Path -Parent $PSScriptRoot) -NodeName 'test-node' -RequestedWork $script:work -CargoExe 'cargo' -PlanOnly $false
}
function State {Get-Content -LiteralPath (Join-Path $script:work 'setup-state.json') -Raw | ConvertFrom-Json}
function Receipt {Get-RtxVerifiedPackage (Join-Path $script:work 'package') $script:targets (Get-RtxEngineManifest)}
function Write-Probe {
    $receipt=Receipt
    [IO.File]::WriteAllText((Join-Path $script:usb[0].Root 'loader.log'),"KIT-PROBE: $($receipt.Nonce) matched $($script:targets.Count)`nCHAIN: StartImage -> handing control to the OS loader`n")
}
function Unlock-Log($receipt) {
    $lines=@("KIT: $($receipt.Nonce) matched $(@($receipt.Targets).Count) target(s)")
    $i=0
    foreach($target in $receipt.Targets){
        $i++
        $lines+="TX: ===== target $i/$(@($receipt.Targets).Count): 10de:$($target.Device) @ $($target.Bdf) ====="
        $lines+='PTIMER-SEED: RTC unavailable - skipped' # A harmless skipped diagnostic is not a transaction skip.
        $lines+='POST-FLR: verified (selectors survive AON)'
        $lines+='SELECTOR RESULT: transaction complete'
        $lines+='HANDOFF-OUT: ss0=0x88888888 ss1=0x8 ga/ada:ss0_unlock=true ss1_unlock=true plm_open=true'
    }
    $lines+='CHAIN: StartImage -> handing control to the OS loader'
    return ($lines -join "`n")+"`n"
}
try {
    New-Case 1 'timestamp'
    $reviewed='2026-12-01T09:15:30.0000000Z'
    Save-RtxSetupState $script:work ([pscustomobject]@{Format=1;Machine='fixture';TargetKey='targets';
        UsbIdentity='usb';Phase='Reviewed';Boot=$script:boot;ReviewedBoot=$reviewed})
    $saved=Read-RtxSetupState $script:work 'fixture' 'targets'
    Assert-Setup ($saved.Boot -is [string] -and $saved.Boot -ceq $script:boot) 'Boot timestamp changed after JSON round trip.'
    Assert-Setup ($saved.ReviewedBoot -is [string] -and $saved.ReviewedBoot -ceq $reviewed) 'Review timestamp changed after JSON round trip.'

    foreach($count in @(1,2,16)) {
        New-Case $count "array-$count"
        $script:answers.Enqueue('Y');Run-Setup
        Assert-Setup ($script:builds -eq 1 -and (State).Phase -ceq 'ProbeStaged') 'Initial setup did not build and stage only the probe.'
        Assert-Setup ($script:guidance[-1] -ceq 'Probe') 'Initial setup did not explain the probe boot.'
        $receipt=Receipt
        Write-Probe
        Run-Setup
        Assert-Setup ((State).Phase -ceq 'ProbeStaged' -and $script:builds -eq 1) 'Same-boot launch advanced or rebuilt.'
        $script:boot='boot-1';$script:answers.Enqueue('Y');Run-Setup
        Assert-Setup ((State).Phase -ceq 'UnlockStaged') 'Matching new-boot probe did not stage unlock.'
        Assert-Setup ((Get-RtxSetupUsbPhase $script:usb[0].Root $receipt) -ceq 'Unlock') 'Unlock or matching probe backup missing.'
        Run-Setup
        Assert-Setup ((State).Phase -ceq 'UnlockStaged') 'Same boot was presented as completed.'
        $script:boot='boot-2';Run-Setup
        Assert-Setup ((State).Phase -ceq 'UnlockStaged') 'Unchanged probe log was accepted as a new unlock boot.'
        [IO.File]::WriteAllText((Join-Path $script:usb[0].Root 'loader.log'),(Unlock-Log $receipt))
        Run-Setup
        Assert-Setup ((State).Phase -ceq 'Reviewed') 'Complete per-card EFI results did not finish the journey.'
        $script:boot='boot-3';Run-Setup
        Assert-Setup ((State).ReviewedBoot -ceq 'boot-2' -and $script:guidance[-1] -ceq 'Unlock') 'A historic log was treated as verification of a later Windows boot.'
        $bad=(Unlock-Log $receipt).Replace('target 1/','target 2/')
        if($count -gt 1){Assert-Setup (@(Get-RtxSetupVerdicts $bad $receipt | Where-Object Status -CEQ 'EFI checks passed').Count -eq 0) 'Duplicate transaction indexes were accepted.'}
        $bad=(Unlock-Log $receipt).Replace($receipt.Nonce,('f'*32))
        Assert-Setup (@(Get-RtxSetupVerdicts $bad $receipt | Where-Object Status -CEQ 'EFI checks passed').Count -eq 0) 'Wrong-package boot log was accepted.'
        $bad=(Unlock-Log $receipt).Replace('SELECTOR RESULT: transaction complete','TX: already unlocked / not cold (EALREADY) - skipped, nothing to unwind')
        Assert-Setup (@(Get-RtxSetupVerdicts $bad $receipt | Where-Object Status -CEQ 'EFI checks passed').Count -eq 0) 'Skipped transactions were labelled successful.'
    }
    New-Case 2 'bad-probe'
    $script:answers.Enqueue('Y');Run-Setup
    $script:boot='boot-1'
    [IO.File]::WriteAllText((Join-Path $script:usb[0].Root 'loader.log'),'wrong nonce')
    Assert-Refused {Run-Setup} 'A new boot alone bypassed the real probe gate.'
    Assert-Setup ((State).Phase -ceq 'ProbeStaged' -and $script:answers.Count -eq 0) 'Bad probe advanced setup or prompted for unlock.'
    $state=State
    Assert-Refused {Select-RtxSetupUsb @([pscustomobject]@{Letter='E';Identity=('c'*64)}) $state ''} 'Same drive letter on a different disk bypassed USB binding.'
    $moved=[pscustomobject]@{Letter='F';Identity=$state.UsbIdentity}
    Assert-Setup ((Select-RtxSetupUsb @($moved) $state '').Letter -ceq 'F') 'The original USB could not resume after a drive-letter change.'
    $state.Machine='foreign'
    Save-RtxSetupState $script:work $state
    Assert-Refused {Run-Setup} 'Foreign-machine state was accepted.'

    New-Case 1 'blocked';$script:problems=@('Secure Boot not ready')
    Assert-Refused {Run-Setup} 'Blocked readiness did not stop setup.'
    Assert-Setup ($script:builds -eq 0 -and !(Test-Path -LiteralPath $script:work)) 'Blocked setup wrote state or built a package.'
    New-Case 1 'unknown';$script:inventoryError=$true
    Assert-Refused {Run-Setup} 'Unknown cards did not stop setup.'
    Assert-Setup ($script:builds -eq 0) 'Unknown-card setup started a build.'
    New-Case 1 'cancel';$script:answers.Enqueue('N')
    Assert-Refused {Run-Setup} 'USB cancellation was ignored.'
    Assert-Setup (!(Test-Path -LiteralPath (Join-Path $script:usb[0].Root 'EFI')) -and !(Test-Path -LiteralPath (Join-Path $script:work 'setup-state.json'))) 'USB cancellation staged files or bound state.'
    New-Case 2 'plan'
    $result=Invoke-RtxSetup -KitRoot (Split-Path -Parent $PSScriptRoot) -NodeName 'test-node' -RequestedWork $script:work -PlanOnly $true
    Assert-Setup ($result.PlanOnly -and $result.Cards -eq 2 -and $script:builds -eq 0 -and !(Test-Path -LiteralPath $script:work)) 'Plan performed writes or a build.'
    New-Case 1 'tamper';$script:answers.Enqueue('Y');Run-Setup
    [IO.File]::AppendAllText((Join-Path $script:work 'package/Unlock.EFI'),'tamper')
    Assert-Refused {Run-Setup} 'A changed package was reused.'
    Assert-Setup ((State).Phase -ceq 'ProbeStaged') 'Tampering advanced the recorded step.'
    New-Case 1 'corrupt';[void][IO.Directory]::CreateDirectory($script:work)
    [IO.File]::WriteAllText((Join-Path $script:work 'setup-state.json'),'{not JSON')
    Assert-Refused {Run-Setup} 'Corrupt saved state was silently reset.'
    Assert-Setup ($script:builds -eq 0) 'Corrupt state allowed a build.'

    $entryKit=Join-Path $script:root 'entry-kit'
    [void][IO.Directory]::CreateDirectory((Join-Path $entryKit 'rtx'))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../Unlock.ps1') -Destination (Join-Path $entryKit 'Unlock.ps1')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../rtx/Setup.ps1') -Destination (Join-Path $entryKit 'rtx/Setup.ps1')
    $fakeEngine=@'
param($Action='Check',$WorkDirectory='SHOULD_NOT_USE',$Drive,$Cargo,$Inputs,[switch]$Execute)
function Get-RtxInventory {[pscustomobject]@{Label='Fixture';Bdf='0000:01:00.0';MemoryMiB=24576;Family='ga102'}}
function Get-RtxBootProblems {}
function Get-RtxEngineManifest {[pscustomobject]@{SourceCommit=('1'*40);PatchSha256=('2'*64)}}
function Get-RtxTargetRows {'0000:01:00.0 2204 123410de'}
function Get-ItemProperty {[pscustomobject]@{MachineGuid='fixture-machine'}}
'@
    [IO.File]::WriteAllText((Join-Path $entryKit 'RTX.ps1'),$fakeEngine)
    $entryWork=Join-Path $script:root 'entry-work'
    $entryResult=& (Join-Path $entryKit 'Unlock.ps1') -Action Setup -Node 'entry-node' -WorkDirectory $entryWork -Plan
    Assert-Setup ($entryResult.PlanOnly -and $entryResult.Node -ceq 'entry-node' -and $entryResult.Work -ceq $entryWork) 'Launcher entry lost its explicit node, work directory or plan flag during engine import.'
    Assert-Setup (!(Test-Path -LiteralPath $entryWork)) 'Launcher plan wrote its work directory.'
    'PASS '+$script:checks+' guided-setup assertions; all hardware, shutdown, elevation and disk queries were mocked or forbidden.'
} finally {
    $resolved=[IO.Path]::GetFullPath($script:root)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(!$resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -cnotmatch '^rtx-setup-[0-9a-f]{32}$'){throw 'Unexpected test cleanup path.'}
    Remove-Item -LiteralPath $resolved -Recurse -Force
}

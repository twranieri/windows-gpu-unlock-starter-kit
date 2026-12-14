# SPDX-License-Identifier: GPL-2.0-only
#Requires -Version 5.1
[CmdletBinding()]
param([string]$Node=$env:COMPUTERNAME,[string]$WorkDirectory,[string]$Drive,
      [string]$Cargo='cargo',[string]$Inputs,[switch]$Plan)
$setupInvocation=@{NodeName=$Node;RequestedWork=$WorkDirectory;RequestedDrive=$Drive;
                   CargoExe=$Cargo;InputCache=$Inputs;PlanOnly=[bool]$Plan}
. (Join-Path $PSScriptRoot '../RTX.ps1')

function Get-RtxSetupHash([string]$Text) {
    $hash=[Security.Cryptography.SHA256]::Create()
    try {return ([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)))).Replace('-','').ToLowerInvariant()}
    finally {$hash.Dispose()}
}
function Get-RtxSetupMachine {
    $id=(Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid -ErrorAction Stop).MachineGuid
    if(!$id){throw 'Cannot identify this Windows installation for resumable setup.'}
    Get-RtxSetupHash ([string]$id)
}
function Get-RtxSetupBoot {
    $boot=(Get-CimInstance Win32_OperatingSystem -Property LastBootUpTime -ErrorAction Stop).LastBootUpTime
    if(!$boot){throw 'Cannot identify the current Windows boot.'}
    $boot.ToUniversalTime().ToString('o')
}
function Test-RtxSetupAdmin {
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Assert-RtxSetupDirectory([string]$Path) {
    $current=[IO.Path]::GetFullPath($Path)
    if($current.StartsWith('\\') -or $current.TrimEnd('\','/') -eq [IO.Path]::GetPathRoot($current).TrimEnd('\','/')) {throw 'Choose a local work folder, not a volume root or network share.'}
    if(([IO.DriveInfo]::new([IO.Path]::GetPathRoot($current))).DriveType -ne 'Fixed'){throw 'Setup state must stay on a local fixed drive.'}
    while($current) {
        if(Test-Path -LiteralPath $current) {
            $item=Get-Item -LiteralPath $current -Force -ErrorAction Stop
            if(!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Setup work directories must be ordinary folders, without links or junctions.'}
        }
        $current=[IO.Path]::GetDirectoryName($current)
    }
}
function Read-RtxSetupState([string]$Work,[string]$Machine,[string]$TargetKey) {
    Assert-RtxSetupDirectory $Work
    $path=Join-Path $Work 'setup-state.json'
    if(!(Test-Path -LiteralPath $path)){return $null}
    $item=Get-RtxMediaFile $path
    if($item.Length -gt 64KB){throw 'Setup state is too large.'}
    $state=Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
    # PowerShell 7 can deserialize ISO boot timestamps as DateTime. Match Get-RtxSetupBoot exactly.
    foreach($field in 'Boot','ReviewedBoot') {
        if($state.$field -is [datetime]){$state.$field=$state.$field.ToUniversalTime().ToString('o')}
    }
    if($state.Format -ne 1 -or $state.Machine -cne $Machine -or $state.TargetKey -cne $TargetKey -or
       $state.Phase -cnotin @('Ready','ProbeStaged','UnlockStaged','Reviewed') -or
       $state.Boot -isnot [string] -or [string]::IsNullOrEmpty($state.Boot) -or
       $state.UsbIdentity -isnot [string] -or [string]::IsNullOrEmpty($state.UsbIdentity)) {
        throw 'Setup state does not match this PC/card set. Keep it for review and use a new work folder.'
    }
    return $state
}
function Save-RtxSetupState([string]$Work,$State) {
    Assert-RtxSetupDirectory $Work
    [void][IO.Directory]::CreateDirectory($Work)
    $path=Join-Path $Work 'setup-state.json'
    if(Test-Path -LiteralPath $path){$null=Get-RtxMediaFile $path}
    $temp=Join-Path $Work ('setup-state-'+[guid]::NewGuid().ToString('N')+'.tmp')
    $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try {
        $bytes=[Text.UTF8Encoding]::new($false).GetBytes(($State | ConvertTo-Json -Depth 6))
        $stream.Write($bytes,0,$bytes.Length);$stream.Flush()
    } finally {$stream.Dispose()}
    if(Test-Path -LiteralPath $path) {
        $backup=Join-Path $Work 'setup-state.previous.json'
        if(Test-Path -LiteralPath $backup){$null=Get-RtxMediaFile $backup}
        [IO.File]::Replace($temp,$path,$backup)
    } else {[IO.File]::Move($temp,$path)}
}
function Get-RtxSetupUsbCandidates {
    foreach($partition in @(Get-Partition -ErrorAction Stop | Where-Object DriveLetter)) {
        $letter=([string]$partition.DriveLetter).ToUpperInvariant()
        try {
            $root=Get-RtxUsbRoot $letter
            $volume=Get-Volume -DriveLetter $letter -ErrorAction Stop
            $disk=Get-Disk -Number $partition.DiskNumber -ErrorAction Stop
            if(!$volume.UniqueId -or !$disk.UniqueId){continue}
            [pscustomobject]@{Letter=$letter;Root=$root;Label=[string]$volume.FileSystemLabel;
                GiB=[math]::Round($volume.Size/1GB,1);Identity=(Get-RtxSetupHash ($disk.UniqueId+'|'+$volume.UniqueId))}
        } catch {continue}
    }
}
function Select-RtxSetupUsb($Candidates,$State,[string]$RequestedDrive) {
    $items=@($Candidates)
    if($State) {
        $matches=@($items | Where-Object Identity -CEQ $State.UsbIdentity)
        if($matches.Count -ne 1){throw 'Reconnect the same setup USB. No replacement USB will be selected automatically.'}
        if($RequestedDrive -and $matches[0].Letter -cne $RequestedDrive.ToUpperInvariant()){throw 'The requested drive is not the USB bound to this setup.'}
        return $matches[0]
    }
    if($RequestedDrive){$items=@($items | Where-Object Letter -CEQ $RequestedDrive.ToUpperInvariant())}
    if(!$items.Count){throw 'Insert a dedicated, backed-up FAT32 USB data volume and run this launcher again. Your built package is retained.'}
    $items | Select-Object Letter,Label,GiB | Format-Table -AutoSize | Out-Host
    if($items.Count -eq 1) {
        $answer=Read-Host ("Use $($items[0].Letter): ($($items[0].GiB) GiB) for this PC? [Y/N]")
        if($answer -notmatch '^(?i)y(?:es)?$'){throw 'USB selection cancelled; nothing was staged.'}
        return $items[0]
    }
    $answer=(Read-Host 'Enter the letter of the dedicated USB to use, or Q to cancel').Trim().ToUpperInvariant()
    $matches=@($items | Where-Object Letter -CEQ $answer)
    if($matches.Count -ne 1){throw 'No unique USB selected; nothing was staged.'}
    return $matches[0]
}
function Get-RtxSetupUsbPhase([string]$Usb,$Receipt) {
    $path=Join-Path $Usb 'kit-targets.txt'
    $loader=Join-Path $Usb 'EFI/BOOT/BOOTX64.EFI'
    if(!(Test-Path -LiteralPath $path) -and !(Test-Path -LiteralPath $loader)){return 'Empty'}
    $target=Get-RtxMediaFile $path
    if($target.Length -gt 489 -or [IO.File]::ReadAllText($target.FullName) -cne (Get-RtxTargetFile $Receipt)){throw 'This USB belongs to another package. Reconnect the original setup USB.'}
    $hash=Get-RtxMediaHash $loader
    if($hash -ceq ($Receipt.Files | Where-Object Path -CEQ 'Probe.EFI').Sha256){return 'Probe'}
    if($hash -ceq ($Receipt.Files | Where-Object Path -CEQ 'Unlock.EFI').Sha256) {
        if((Get-RtxMediaHash (Join-Path $Usb 'EFI/BOOT/RTX-PROBE.backup')) -cne ($Receipt.Files | Where-Object Path -CEQ 'Probe.EFI').Sha256){throw 'The staged unlock is missing its matching probe backup.'}
        return 'Unlock'
    }
    throw 'USB loader differs from this verified package; setup stopped.'
}
function Get-RtxSetupVerdicts([string]$Text,$Receipt) {
    $text=$Text.Replace("`r`n","`n")
    $nonce='KIT: '+$Receipt.Nonce+' matched '+@($Receipt.Targets).Count+' target(s)'
    $bound=([regex]::Matches($text,[regex]::Escape($nonce)).Count -eq 1)
    $handoff=$text -match '(?m)CHAIN: StartImage -> handing control to the OS loader|CHAIN-PRE: start-time PE header probe ok - StartImage'
    if($text -match 'CHAIN: failed:|CHAIN: bootmgfw returned unexpectedly'){$handoff=$false}
    $headers=[regex]::Matches($text,'(?m)^.*TX: ===== target (?<index>\d+)/(?<count>\d+): 10de:(?<device>[0-9a-fA-F]{4}) @ (?<bdf>[0-9a-fA-F]{4}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}\.[0-7]) =====.*$')
    $count=@($Receipt.Targets).Count
    $shape=($headers.Count -eq $count -and @($headers | ForEach-Object {$_.Groups['index'].Value} | Select-Object -Unique).Count -eq $count -and
            @($headers | Where-Object {[int]$_.Groups['count'].Value -ne $count -or [int]$_.Groups['index'].Value -lt 1 -or [int]$_.Groups['index'].Value -gt $count}).Count -eq 0)
    foreach($target in @($Receipt.Targets)) {
        $matches=@($headers | Where-Object {$_.Groups['bdf'].Value -ieq $target.Bdf -and $_.Groups['device'].Value -ieq $target.Device})
        $status='Needs review'
        if($bound -and $handoff -and $shape -and $matches.Count -eq 1) {
            $header=$matches[0]
            $next=@($headers | Where-Object Index -GT $header.Index | Select-Object -First 1)
            $end=if($next.Count){$next[0].Index}else{$text.Length}
            $block=$text.Substring($header.Index,$end-$header.Index)
            if($block -match 'SELECTOR RESULT: transaction complete' -and $block -match 'POST-FLR: verified' -and
               $block -match 'HANDOFF-OUT:.*ga/ada:ss0_unlock=true ss1_unlock=true plm_open=true' -and
               $block -notmatch 'TX: transaction failed:|TX: already unlocked|TX: claim PLM transport read failed|TX: refused|TX: aborted|SELECTOR RESULT: SS writes SKIPPED') {$status='EFI checks passed'}
        }
        [pscustomobject]@{Card=$target.Label;Bdf=$target.Bdf;Status=$status}
    }
}
function Show-RtxSetupBoot([string]$Kind,[string]$Letter) {
    Write-Host ''
    Write-Host ("NEXT: fully shut down, then select the UEFI USB ($Letter`:).")
    if($Kind -ceq 'Probe'){Write-Host 'Let the read-only probe return to Windows.'}
    else {Write-Host 'Press Space or Enter at the unlock prompt, then wait for Windows.'}
    Write-Host 'When Windows returns, open Start-Unlock.cmd again from this same folder.'
    Write-Host 'Recovery: power off, remove the USB, and boot Windows Boot Manager directly.'
    $answer=Read-Host 'Save all work. Type SHUTDOWN for a full shutdown now, or press Enter to exit'
    if($answer -ceq 'SHUTDOWN'){Stop-Computer -ErrorAction Stop}
}
function Invoke-RtxSetup([string]$KitRoot,[string]$NodeName,[string]$RequestedWork,[string]$RequestedDrive,
                         [string]$CargoExe,[string]$InputCache,[bool]$PlanOnly) {
    $ErrorActionPreference='Stop'
    if(!$NodeName){$NodeName='local-node'}
    if($NodeName -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$'){throw 'Choose a simple node name of 1-64 letters, digits, dots, hyphens or underscores.'}
    if(!$PlanOnly -and !(Test-RtxSetupAdmin)) {
        $launcher=Join-Path $KitRoot 'Unlock.ps1'
        $arguments=@('-NoLogo','-NoProfile','-File',$launcher,'-Action','Setup','-Node',$NodeName)
        if($RequestedWork){$arguments+=@('-WorkDirectory',$RequestedWork)}
        if($RequestedDrive){$arguments+=@('-Drive',$RequestedDrive)}
        if($CargoExe){$arguments+=@('-Cargo',$CargoExe)}
        if($InputCache){$arguments+=@('-Inputs',$InputCache)}
        foreach($value in $arguments){if($value -match '["\r\n]'){throw 'Invalid elevation argument.'}}
        # This is the interactive launcher window the user opened, not a background helper.
        $child=Start-Process -FilePath (Join-Path $env:SystemRoot 'System32/WindowsPowerShell/v1.0/powershell.exe') -Verb RunAs -WindowStyle Normal -Wait -PassThru -ArgumentList (($arguments | ForEach-Object {'"'+$_+'"'}) -join ' ')
        if($child.ExitCode -ne 0){throw 'Elevated setup stopped; review its message.'}
        return
    }
    Write-Host ("GPU Unlock guided setup - node $NodeName")
    $targets=@(Get-RtxInventory)
    $targets | Select-Object Label,Bdf,MemoryMiB,Family | Format-Table -AutoSize | Out-Host
    $problems=@(Get-RtxBootProblems)
    if($problems.Count){throw ("Resolve these prerequisites and reopen this launcher:`n"+($problems -join "`n"))}
    $engine=Get-RtxEngineManifest $KitRoot
    $machine=Get-RtxSetupMachine
    $key=Get-RtxSetupHash (($engine.SourceCommit+'|'+$engine.PatchSha256+'|')+((Get-RtxTargetRows $targets) -join '|'))
    $work=if($RequestedWork){[IO.Path]::GetFullPath($RequestedWork)}else{Join-Path $KitRoot ('.local/nodes/'+$NodeName+'/auto-'+$machine.Substring(0,12)+'/set-'+$key.Substring(0,16))}
    if(!$RequestedWork -and !(Test-Path -LiteralPath (Join-Path $work 'package'))) {
        foreach($legacy in @((Join-Path $KitRoot ('.local/nodes/'+$NodeName)),(Join-Path $KitRoot '.local/rtx'))) {
            if(!(Test-Path -LiteralPath (Join-Path $legacy 'package'))){continue}
            try {
                Assert-RtxSetupDirectory $legacy
                $null=Get-RtxVerifiedPackage (Join-Path $legacy 'package') $targets $engine
                $work=$legacy;break
            } catch {Write-Host 'An older package cannot be reused for this card set; it will be retained.'}
        }
    }
    $state=Read-RtxSetupState $work $machine $key
    if(!$state){Write-Host 'Optional: save a stock benchmark before the first unlock boot with Unlock.ps1 -Action Stock -Output stock.json -Execute (CUDA PyTorch required).'}
    $package=Join-Path $work 'package'
    $receipt=$null
    if(Test-Path -LiteralPath $package){$receipt=Get-RtxVerifiedPackage $package $targets $engine}
    if($PlanOnly){return [pscustomobject]@{Node=$NodeName;Cards=$targets.Count;Work=$work;PackageVerified=[bool]$receipt;Phase=$(if($state){$state.Phase}else{'Not started'});PlanOnly=$true}}
    if(!$receipt) {
        if(!(Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue)) {
            $git=Join-Path $env:ProgramFiles 'Git/cmd/git.exe'
            if(Test-Path -LiteralPath $git){$env:PATH=(Split-Path $git)+';'+$env:PATH}
            else {throw 'Install Git for Windows, then reopen Start-Unlock.cmd. The built kit needs no compiler or Python for USB setup.'}
        }
        Write-Host 'Preparing this PC package. Pinned downloads and firmware checks run automatically.'
        Invoke-RtxKit $KitRoot 'Build' '' $work $CargoExe $InputCache $true
        $receipt=Get-RtxVerifiedPackage $package $targets $engine
    } else {Write-Host 'Existing package verified; reusing it.'}
    $usb=Select-RtxSetupUsb @(Get-RtxSetupUsbCandidates) $state $RequestedDrive
    $boot=Get-RtxSetupBoot
    $phase=Get-RtxSetupUsbPhase $usb.Root $receipt
    if(!$state) {
        $state=[pscustomobject]@{Format=1;Machine=$machine;TargetKey=$key;UsbIdentity=$usb.Identity;Phase='Ready';Boot=$boot;LogBefore=''}
    }
    if($phase -ceq 'Unlock') {
        if($state.Phase -cnotin @('UnlockStaged','Reviewed')) {
            # Recover an interrupted state save without treating an old log as a fresh boot.
            $state.Phase='UnlockStaged';$state.Boot=$boot
            $state.LogBefore=if(Test-Path -LiteralPath (Join-Path $usb.Root 'loader.log')){Get-RtxMediaHash (Join-Path $usb.Root 'loader.log')}else{''}
            Save-RtxSetupState $work $state
        }
        $logPath=Join-Path $usb.Root 'loader.log'
        if($state.Phase -ceq 'Reviewed' -and $state.PSObject.Properties.Name -contains 'ReviewedLog' -and
           $state.ReviewedBoot -cne $boot -and (Test-Path -LiteralPath $logPath) -and (Get-RtxMediaHash $logPath) -ceq $state.ReviewedLog) {
            Write-Host 'This is the previous boot log; it does not verify the current Windows session.'
            Show-RtxSetupBoot 'Unlock' $usb.Letter;return
        }
        if($state.Boot -ceq $boot -or !(Test-Path -LiteralPath $logPath) -or (Get-RtxMediaHash $logPath) -ceq $state.LogBefore) {
            Show-RtxSetupBoot 'Unlock' $usb.Letter;return
        }
        $log=Get-RtxMediaFile $logPath
        if($log.Length -gt 4MB){throw 'Unexpected boot log size; keep it for review.'}
        $verdicts=@(Get-RtxSetupVerdicts ([IO.File]::ReadAllText($log.FullName)) $receipt)
        $verdicts | Format-Table -AutoSize | Out-Host
        Write-Host 'These are EFI log results. Windows-side retention and performance are separate checks.'
        Write-Host 'Optional: Unlock.ps1 -Action Unlocked -Output unlocked.json -Execute, then Compare against your saved stock result.'
        if(@($verdicts | Where-Object Status -CNE 'EFI checks passed').Count){throw 'One or more cards need log review. No automatic retry or restaging was attempted.'}
        $state.Phase='Reviewed'
        $state | Add-Member -NotePropertyName ReviewedLog -NotePropertyValue (Get-RtxMediaHash $logPath) -Force
        $state | Add-Member -NotePropertyName ReviewedBoot -NotePropertyValue $boot -Force
        Save-RtxSetupState $work $state
        Write-Host 'Setup boot sequence completed for every card. Keep this node package and USB together.'
        return
    }
    if($phase -ceq 'Empty') {
        Publish-RtxProbe $usb.Root $package $receipt
        $state.Phase='ProbeStaged';$state.Boot=$boot;Save-RtxSetupState $work $state
        Show-RtxSetupBoot 'Probe' $usb.Letter;return
    }
    if($state.Phase -ceq 'Ready') {
        $state.Phase='ProbeStaged';$state.Boot=$boot;Save-RtxSetupState $work $state
        Show-RtxSetupBoot 'Probe' $usb.Letter;return
    }
    if($state.Phase -cne 'ProbeStaged'){throw 'USB and saved setup step disagree. Keep the files for review; nothing was restaged.'}
    if($state.Boot -ceq $boot){Show-RtxSetupBoot 'Probe' $usb.Letter;return}
    # The saved step never grants write eligibility: rerun the production probe gate.
    Assert-RtxProbeBoot $usb.Root $receipt
    $answer=Read-Host 'Matching probe and Windows handoff verified. Stage the unlock for all listed cards? [Y/N]'
    if($answer -notmatch '^(?i)y(?:es)?$'){Write-Host 'Probe retained. Reopen this launcher when ready.';return}
    $state.LogBefore=Get-RtxMediaHash (Join-Path $usb.Root 'loader.log')
    Publish-RtxUnlock $usb.Root $package $receipt
    $state.Phase='UnlockStaged';$state.Boot=$boot;Save-RtxSetupState $work $state
    Show-RtxSetupBoot 'Unlock' $usb.Letter
}
if($MyInvocation.InvocationName -ne '.') {
    Invoke-RtxSetup -KitRoot (Split-Path -Parent $PSScriptRoot) @setupInvocation
}

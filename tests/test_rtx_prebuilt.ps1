# SPDX-License-Identifier: GPL-2.0-only
# Synthetic files only; verifies the prebuilt branch cannot accept changed tools.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../rtx/Build.ps1')
. (Join-Path $PSScriptRoot '../experimental/dual-gpu/Get-Source.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('rtx-prebuilt-'+[guid]::NewGuid().ToString('N'))
try {
    [void][IO.Directory]::CreateDirectory((Join-Path $root 'bin'))
    $files=@(foreach($name in @('Probe.EFI','Unlock.EFI','assets.exe')) {
        $path=Join-Path $root ('bin/'+$name)
        [IO.File]::WriteAllText($path,('synthetic-'+$name))
        [pscustomobject]@{Path=$name;Sha256=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()}
    })
    $m=[pscustomobject]@{PatchSha256=('1'*64);Prebuilt=[pscustomobject]@{PatchSha256=('1'*64);Files=$files}}
    $tools=Get-RtxPrebuiltTools $root $m
    if($tools.Count -ne 3){throw 'Missing prebuilt tool paths.'}
    [IO.File]::AppendAllText($tools['Unlock.EFI'],'changed')
    $refused=$false
    try{$null=Get-RtxPrebuiltTools $root $m}catch{$refused=$true}
    if(!$refused){throw 'Tampered EFI was accepted.'}
    $m.Prebuilt.PatchSha256='2'*64
    $refused=$false
    try{$null=Get-RtxPrebuiltTools $root $m}catch{$refused=$true}
    if(!$refused){throw 'Wrong source provenance was accepted.'}
    'PASS prebuilt verification: exact files, changed EFI and wrong source provenance.'
} finally {
    $resolved=[IO.Path]::GetFullPath($root)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(!$resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
       [IO.Path]::GetFileName($resolved) -cnotmatch '^rtx-prebuilt-[0-9a-f]{32}$'){throw 'Unexpected test cleanup path.'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}

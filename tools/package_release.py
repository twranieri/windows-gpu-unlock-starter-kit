# SPDX-License-Identifier: GPL-2.0-only
"""Package the source and optional verified built kit without local firmware/data."""
import argparse
import hashlib
import json
from pathlib import Path
import zipfile

ROOT=Path(__file__).resolve().parents[1]
TOP=(".gitattributes", ".gitignore", "README.md", "LICENSE", "NOTICES.txt", "VALIDATION.txt",
     "CHANGELOG.md", "pinned-source.json", "Start.ps1", "RTX.ps1", "Unlock.ps1", "Start-Unlock.cmd", "Get-Source.ps1",
     "Start-3090.cmd", "Start-3090.ps1", "prepare-assets.py", "benchmark-tensors.py", "compare-tensors.py", "gpu-nodes.py", "gpu-fleet.py",
     "rtx30-pci.json", "rtx40-pci.json", "unlock-evidence.json", "fleet.example.json", "BUILD-REPORT.json")
DIRS=("rtx", "experimental", "research", "docs", "tests", "tools", ".github")

def selected(built):
    paths=[ROOT/name for name in TOP]
    for name in DIRS:
        paths.extend(p for p in (ROOT/name).rglob('*') if p.is_file() and '__pycache__' not in p.parts and p.suffix!='.pyc')
    if built:
        manifest=json.loads((ROOT/'rtx/engine.json').read_text(encoding='utf-8'))
        assert manifest['Prebuilt']['PatchSha256']==manifest['PatchSha256']
        for item in manifest['Prebuilt']['Files']:
            assert item['Path'] in ('Probe.EFI','Unlock.EFI','assets.exe')
            path=ROOT/'bin'/item['Path']
            assert hashlib.sha256(path.read_bytes()).hexdigest()==item['Sha256']
            paths.append(path)
    paths=sorted(set(paths))
    assert all(p.is_file() and not p.is_symlink() for p in paths)
    return paths

def package(out,built):
    paths=selected(built)
    contents={p.relative_to(ROOT).as_posix():p.read_bytes() for p in paths}
    pins=json.loads(contents['pinned-source.json'])
    pins['included_binaries']=built
    contents['pinned-source.json']=(json.dumps(pins,indent=2)+'\n').encode()
    sums=''.join(hashlib.sha256(data).hexdigest()+'  '+name+'\n' for name,data in sorted(contents.items()))
    contents['SHA256SUMS.txt']=sums.encode()
    with zipfile.ZipFile(out,'x',compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
        for name,data in sorted(contents.items()):
            info=zipfile.ZipInfo('gpu-unlock-starter-kit/'+name,date_time=(2026,12,5,0,0,0))
            info.compress_type=zipfile.ZIP_DEFLATED
            z.writestr(info,data)
    digest=hashlib.sha256(out.read_bytes()).hexdigest()
    out.with_suffix(out.suffix+'.sha256').write_text(digest+'  '+out.name+'\n',encoding='ascii')
    with zipfile.ZipFile(out) as z:
        assert z.testzip() is None
        for name,data in contents.items():
            assert z.read('gpu-unlock-starter-kit/'+name)==data
    print(out.name, out.stat().st_size, digest)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output-directory',type=Path,required=True)
    p.add_argument('--variant',choices=('original','guided','restored-3090'),default='original')
    a=p.parse_args()
    a.output_directory.mkdir(parents=True,exist_ok=True)
    suffix='' if a.variant=='original' else '-'+a.variant
    package(a.output_directory/f'gpu-unlock-universal-v0.4.0{suffix}-source.zip',False)
    if (ROOT/'bin').exists():
        package(a.output_directory/f'gpu-unlock-universal-v0.4.0{suffix}-built.zip',True)

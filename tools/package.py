#!/usr/bin/env python3
"""Build a private editable playtest archive (includes the staged room).
Do not redistribute the third-party model until attribution/licensing is verified.
"""
from pathlib import Path
import sys, zipfile
root=Path(__file__).resolve().parents[1]
out=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else root.parent/'OCD-toilet-cleaning-playtest.zip'
if not (root/'assets/room/bathroom.gltf').exists():
    raise SystemExit('Stage original assets first.')
paths=[]
for p in root.rglob('*'):
    if not p.is_file():continue
    rel=p.relative_to(root)
    if any(n in ('.godot','.git','.tooling','build','__pycache__') for n in rel.parts):continue
    if p.suffix in ('.import','.tmp','.pyc','.zip'):continue
    if p.resolve()==out:continue
    paths.append(p)
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=5) as z:
    for p in paths:z.write(p,'OCD-toilet-cleaning/'+p.relative_to(root).as_posix())
with zipfile.ZipFile(out) as z:
    assert z.testzip() is None
    print(f'{out}: {out.stat().st_size/1024/1024:.1f} MiB, {len(z.namelist())} files; archive CRC checked')

#!/usr/bin/env python3
"""Create original-asset city UI art; no new map geometry or generative art."""
from pathlib import Path
import re, sys
from PIL import Image, ImageEnhance, ImageDraw
root=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parent.parent
src=root/'Data/textures/xb77/world_journal'
script=root/'Data/scripts/xb77/world_journal'
out=src/'city_r36';out.mkdir(parents=True,exist_ok=True)
atlas=(script/'local_atlas_p34.lua').read_text()
assets=dict(re.findall(r'\["([^"]+)"\]=\{\["native"\]=true,\["asset"\]="([^"]+)"',atlas))
rows=re.findall(r'\["([^"]+)"\]=\{(\d+),(\d+),(\d+),(\d+)\}',(script/'city_focus_p37.lua').read_text())
assert len(rows)==28
# Keep source coordinates exactly: no aspect ratio change, no shift.
# Smaller crops are resampled for presentation, not claimed as new detail.
def enhance(im):
    alpha=im.getchannel('A') if 'A' in im.getbands() else None
    rgb=ImageEnhance.Sharpness(ImageEnhance.Brightness(im.convert('RGB')).enhance(1.15)).enhance(1.20)
    if alpha is not None: rgb.putalpha(alpha)
    return rgb
for name,x,y,n,N in rows:
    x,y,n,N=map(int,(x,y,n,N))
    im=Image.open(src/(assets[name]+'.png'));assert im.size==(N,N)
    im=enhance(im.crop((x,y,x+n,y+n)))
    if n<650: im=im.resize((650,650),Image.Resampling.LANCZOS)
    im.save(out/(Path(assets[name]).name+'.png'),compress_level=6)
legacy=['city_balmora_doors','city_seyda_neen','vivec_map']
legacy += sorted(p.stem for p in src.glob('canton_*_sharp.png'))
assert len(legacy)==12
for name in legacy:
    im=Image.open(src/(name+'.png'));im.thumbnail((1024,1024),Image.Resampling.LANCZOS);enhance(im).save(out/(name+'.png'),compress_level=6)
# Solid, antialiased faction-colored leader beads, with dark outline.
for kind,c in [('fighters','#eb6259'),('mages','#5da8ff'),('thieves','#64d98b')]:
    im=Image.new('RGBA',(24,24));d=ImageDraw.Draw(im)
    d.ellipse((0,0,23,23),fill='#21190f');d.ellipse((3,3,20,20),fill=c)
    im.save(out/('leader_'+kind+'.png'))
assert len(list(out.glob('*.png')))==43
print('R36 generated 28 focus crops, 12 legacy city/canton layers and 3 leader assets')

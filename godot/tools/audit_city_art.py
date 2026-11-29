from pathlib import Path
from PIL import Image, ImageOps, ImageDraw
import json
from itertools import combinations

root = Path(__file__).resolve().parents[2]
out = root / "visual-output"
out.mkdir(exist_ok=True)
cities = "grozny urus_martan argun gudermes shali achkhoy_martan kurchaloy sernovodskoye shatoy oyskhara".split()
report = []
signatures = []
for city in cities:
    sheet = Image.new("RGB", (1000, 4*150), "#172b25")
    draw = ImageDraw.Draw(sheet)
    for level in range(1,21):
        path = root / f"godot/ui/city_markers/{city}_{level:02d}.webp"
        with Image.open(path) as src:
            im = src.convert("RGBA")
            im = im.crop(im.getchannel("A").getbbox())
            w,h = im.size
            sig = ImageOps.pad(im,(32,32),color=(0,0,0,0)).tobytes()
            signatures.append((city,level,sig))
            report.append({"city":city,"level":level,"visible_width":w,"visible_height":h,"low_resolution":w<160 or h<90})
            im.thumbnail((190,120),Image.Resampling.LANCZOS)
            x=((level-1)%5)*200
            y=((level-1)//5)*150
            sheet.paste(im,(x+(200-im.width)//2,y+5),im)
            draw.text((x+8,y+128),f"Level {level} | {w}x{h}",fill="white")
    sheet.save(out / f"art_{city}.jpg",quality=92)
duplicates=[]
for (c,l,a),(d,m,b) in combinations(signatures,2):
    if a==b:
        duplicates.append([c,l,d,m])
(out/"art_audit.json").write_text(json.dumps({"markers":report,"exact_normalized_duplicates":duplicates},indent=2))
print(f"Audited {len(report)} markers; {sum(r['low_resolution'] for r in report)} low-resolution; {len(duplicates)} duplicate pairs")

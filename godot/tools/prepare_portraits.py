#!/usr/bin/env python3
"""Materialize the approved image assets before Godot imports the project."""
from pathlib import Path
import base64, hashlib, io, json
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
GROUPS = ["08_11","12_14","15_17","18_21","22_25"]
expected = {f"{g}_{a}_{n}.webp" for g in ("m","f") for a in GROUPS for n in range(1,6)}
expected.add("launcher_approved.webp")
seen = set()
for pack in sorted((ROOT/"tools/portrait_packs").glob("*.json")):
    for row in json.loads(pack.read_text(encoding="utf-8")):
        name = row["name"]
        if name not in expected or name in seen:
            raise ValueError(f"Unexpected or duplicate asset: {name}")
        raw = base64.b64decode(row["data"],validate=True)
        if hashlib.sha256(raw).hexdigest() != row["sha"]:
            raise ValueError(f"Corrupt asset: {name}")
        with Image.open(io.BytesIO(raw)) as im:
            im.load()
            if im.format != "WEBP":
                raise ValueError(f"Wrong image format: {name}")
            if name == "launcher_approved.webp":
                main = im.convert("RGB").resize((432,432),Image.Resampling.LANCZOS)
                main.save(ROOT/"ui/launcher_approved.png")
                foreground = Image.new("RGBA",(432,432),(0,0,0,0))
                small = main.resize((272,272),Image.Resampling.LANCZOS)
                foreground.paste(small,(80,80))
                foreground.save(ROOT/"ui/launcher_approved_foreground.png")
                Image.new("RGB",(432,432),(6,46,29)).save(ROOT/"ui/launcher_approved_background.png")
            else:
                if im.size != (192,192):
                    raise ValueError(f"Unexpected dimensions: {name}")
                target = ROOT/"ui/avatars"/name
                target.parent.mkdir(parents=True,exist_ok=True)
                target.write_bytes(raw)
        seen.add(name)
if seen != expected:
    raise ValueError(f"Missing assets: {sorted(expected-seen)}")
print("Prepared 50 approved avatars and launcher icon")

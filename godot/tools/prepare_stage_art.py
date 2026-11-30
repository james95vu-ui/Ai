"""Import approved stage artwork packs without changing gameplay."""
import base64
import hashlib
import io
import json
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1]
packs = root / "tools" / "stage_art_packs"
out = root / "stages"
out.mkdir(exist_ok=True)
seen = set()
for pack in sorted(packs.glob("*.json")):
    for item in json.loads(pack.read_text(encoding="utf-8")):
        stage = item["stage"]
        if type(stage) is not int or not 1 <= stage <= 20 or stage in seen:
            raise ValueError(f"Invalid or duplicate stage: {stage}")
        data = base64.b64decode(item["webp"], validate=True)
        if hashlib.sha256(data).hexdigest() != item["sha256"]:
            raise ValueError(f"Stage {stage}: checksum mismatch")
        with Image.open(io.BytesIO(data)) as img:
            img.load()
            if img.format != "WEBP" or img.width < 540 or img.height < 900:
                raise ValueError(f"Stage {stage}: invalid portrait artwork")
        (out / f"stage_{stage:02d}.webp").write_bytes(data)
        seen.add(stage)
missing = sorted(set(range(1, 21)) - seen)
print(f"Approved standalone artwork: {len(seen)}/20")
if missing:
    cities = "grozny urus_martan argun gudermes shali achkhoy_martan kurchaloy sernovodskoye shatoy oyskhara".split()
    city_art_complete = all(
        (root / "stages" / city / f"stage_{stage:02d}.webp").is_file()
        for city in cities for stage in range(1, 21)
    )
    if city_art_complete:
        print("Using verified city-specific artwork for all 20 stages.")
    else:
        print("::warning::Missing standalone and city-specific artwork stages: " + ", ".join(map(str, missing)))

from pathlib import Path
import hashlib
import json
from PIL import Image

root = Path(__file__).resolve().parents[2]
manifest = json.loads((root / "graphics_manifest.json").read_text())
cities = "grozny urus_martan argun gudermes shali achkhoy_martan kurchaloy sernovodskoye shatoy oyskhara".split()
expected = {"godot/ui/region_map.webp"}
for city in cities:
    for level in range(1, 21):
        expected.add(f"godot/stages/{city}/stage_{level:02d}.webp")
        expected.add(f"godot/ui/city_markers/{city}_{level:02d}.webp")
assets = manifest["assets"]
assert len(assets) == len(expected) and {a["path"] for a in assets} == expected, "Asset manifest mismatch"
for asset in assets:
    path = root / asset["path"]
    assert hashlib.sha256(path.read_bytes()).hexdigest() == asset["sha256"], f"Checksum mismatch: {path}"
    with Image.open(path) as im:
        assert im.format == "WEBP" and list(im.size) == asset["size"], f"Invalid image: {path}"
        im.load()
        if "city_markers" in asset["path"]:
            lo, hi = im.convert("RGBA").getchannel("A").getextrema()
            assert lo == 0 and hi > 0, f"Invalid transparency: {path}"
print(f"Verified {len(assets)} city graphics")

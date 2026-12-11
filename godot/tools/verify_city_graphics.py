from pathlib import Path
import hashlib
import json
import xml.etree.ElementTree as ET
from PIL import Image

root = Path(__file__).resolve().parents[2]
redesign = root / "godot/assets/redesign"
expected = {
    path.relative_to(root).as_posix()
    for path in redesign.rglob("*")
    if path.is_file() and path.suffix.lower() in {".webp", ".svg"}
}
manifest = json.loads((root / "graphics_manifest.json").read_text(encoding="utf-8"))
assets = manifest["assets"]
assert len(assets) == len(expected) and {asset["path"] for asset in assets} == expected, "Redesign asset manifest mismatch"

for asset in assets:
    path = root / asset["path"]
    data = path.read_bytes()
    if path.suffix.lower() == ".svg":
        data = data.replace(b"\r\n", b"\n")
    assert hashlib.sha256(data).hexdigest() == asset["sha256"], f"Checksum mismatch: {path}"
    if path.suffix.lower() == ".svg":
        ET.parse(path)
    else:
        with Image.open(path) as image:
            assert image.format == "WEBP" and image.width > 0 and image.height > 0, f"Invalid image: {path}"
            image.load()

print(f"Verified {len(assets)} redesign visual assets")

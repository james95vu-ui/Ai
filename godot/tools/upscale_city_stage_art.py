"""Prepare city stage artwork at a phone-friendly display resolution."""
import hashlib
import json
import re
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
STAGES = ROOT / "godot" / "stages"
MANIFEST = ROOT / "graphics_manifest.json"
CITY_STAGE = re.compile(r"stage_\d{2}\.webp$")
TARGET_WIDTH = 768


def main() -> None:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    entries = {asset["path"]: asset for asset in manifest["assets"]}
    processed = 0
    for path in sorted(STAGES.glob("*/stage_*.webp")):
        if not CITY_STAGE.fullmatch(path.name):
            continue
        relative = path.relative_to(ROOT).as_posix()
        with Image.open(path) as original:
            image = original.convert("RGB")
            if image.width < TARGET_WIDTH:
                scale = TARGET_WIDTH / image.width
                size = (TARGET_WIDTH, round(image.height * scale))
                image = image.resize(size, Image.Resampling.LANCZOS)
                image = image.filter(ImageFilter.UnsharpMask(radius=1.4, percent=115, threshold=2))
                image.save(path, "WEBP", quality=92, method=6)
                processed += 1
        data = path.read_bytes()
        with Image.open(path) as result:
            result.load()
            entries[relative] = {
                "path": relative,
                "sha256": hashlib.sha256(data).hexdigest(),
                "size": list(result.size),
            }
    manifest["assets"] = sorted(entries.values(), key=lambda item: item["path"])
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Prepared {processed} city stage images at {TARGET_WIDTH}px; manifest covers {len(entries)} assets")


if __name__ == "__main__":
    main()

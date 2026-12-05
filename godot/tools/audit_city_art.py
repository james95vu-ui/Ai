from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[2]
out = root / "visual-output"
out.mkdir(exist_ok=True)
groups = [
    ("map-markers", sorted((root / "godot/assets/redesign/map_markers").glob("*.webp"))),
    ("restoration-layers", sorted((root / "godot/assets/redesign/restoration_layers").glob("*.webp"))),
]

for name, paths in groups:
    columns = 5
    cell_w, cell_h = 196, 146
    sheet = Image.new("RGB", (columns * cell_w, ((len(paths) + columns - 1) // columns) * cell_h), "#101a18")
    draw = ImageDraw.Draw(sheet)
    for index, path in enumerate(paths):
        with Image.open(path) as source:
            image = source.convert("RGBA")
            image.thumbnail((cell_w - 12, cell_h - 34), Image.Resampling.LANCZOS)
            x = (index % columns) * cell_w
            y = (index // columns) * cell_h
            sheet.paste(image, (x + (cell_w - image.width) // 2, y + 4), image)
            draw.text((x + 8, y + cell_h - 23), path.stem, fill="#f2d794")
    sheet.save(out / f"art_{name}.jpg", quality=90)

print(f"Audited {sum(len(paths) for _, paths in groups)} redesigned stage illustrations")

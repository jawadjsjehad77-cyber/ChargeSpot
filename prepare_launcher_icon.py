#!/usr/bin/env python3
"""Render the original ChargeSpot vector mark into centered transparent launcher icons."""
from pathlib import Path
from PIL import Image
import cairosvg

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "assets" / "chargespot_launcher.svg"
RENDERED = ROOT / "assets" / "chargespot_launcher_rendered.png"
TRIMMED = ROOT / "assets" / "chargespot_logo_trimmed.png"


def make_icon(source: Image.Image, size: int, scale: float = 0.76) -> Image.Image:
    image = source.convert("RGBA")
    image.thumbnail((int(size * scale), int(size * scale)), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((size - image.width) // 2, (size - image.height) // 2))
    return canvas


cairosvg.svg2png(url=str(SOURCE), write_to=str(RENDERED), output_width=1024, output_height=1024)
original = Image.open(RENDERED).convert("RGBA")
make_icon(original, 1024).save(TRIMMED)

for density, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                      ("xxhdpi", 144), ("xxxhdpi", 192)):
    output = ROOT / "android" / "app" / "src" / "main" / "res" / f"mipmap-{density}" / "ic_launcher.png"
    output.parent.mkdir(parents=True, exist_ok=True)
    make_icon(original, size).save(output)

web_icons = ROOT / "web" / "icons"
for name, size in (("Icon-192.png", 192), ("Icon-512.png", 512),
                   ("Icon-maskable-192.png", 192), ("Icon-maskable-512.png", 512)):
    web_icons.mkdir(parents=True, exist_ok=True)
    make_icon(original, size, scale=0.68 if "maskable" in name else 0.76).save(web_icons / name)

print("Prepared original vector ChargeSpot launcher icons.")

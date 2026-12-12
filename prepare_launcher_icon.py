#!/usr/bin/env python3
"""Generate fully visible, centered ChargeSpot launcher icons from the original artwork."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "assets" / "chargespot_logo.png"
TRIMMED = ROOT / "assets" / "chargespot_logo_trimmed.png"


def make_icon(source: Image.Image, size: int, scale: float = 0.72) -> Image.Image:
    """Fit the complete original picture inside a transparent square without cropping."""
    image = source.convert("RGBA")
    image.thumbnail((int(size * scale), int(size * scale)), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((size - image.width) // 2, (size - image.height) // 2))
    return canvas


original = Image.open(SOURCE).convert("RGBA")
# Keep the source image intact: no trimming, edge removal, or cropping.
make_icon(original, 1024).save(TRIMMED)

for density, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                      ("xxhdpi", 144), ("xxxhdpi", 192)):
    output = ROOT / "android" / "app" / "src" / "main" / "res" / f"mipmap-{density}" / "ic_launcher.png"
    output.parent.mkdir(parents=True, exist_ok=True)
    make_icon(original, size).save(output)

# Keep the web/PWA icons visually consistent with the Android launcher.
web_icons = ROOT / "web" / "icons"
for name, size in (("Icon-192.png", 192), ("Icon-512.png", 512),
                   ("Icon-maskable-192.png", 192), ("Icon-maskable-512.png", 512)):
    web_icons.mkdir(parents=True, exist_ok=True)
    make_icon(original, size, scale=0.68 if "maskable" in name else 0.72).save(web_icons / name)

print("Prepared full-artwork, uncropped, centered ChargeSpot icons.")

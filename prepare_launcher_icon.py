#!/usr/bin/env python3
"""Create transparent, centered app logos from the existing ChargeSpot artwork."""
from pathlib import Path
from collections import deque
from PIL import Image

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "assets" / "chargespot_logo.png"
TRIMMED = ROOT / "assets" / "chargespot_logo_trimmed.png"

def remove_edge_white(image):
    image = image.convert("RGBA")
    pixels = image.load()
    width, height = image.size
    queue = deque()
    seen = bytearray(width * height)

    def is_background(x, y):
        r, g, b, a = pixels[x, y]
        return a == 0 or (r >= 245 and g >= 245 and b >= 245)

    for x in range(width):
        for y in (0, height - 1):
            if is_background(x, y):
                idx = y * width + x
                if not seen[idx]:
                    seen[idx] = 1
                    queue.append((x, y))
    for y in range(height):
        for x in (0, width - 1):
            if is_background(x, y):
                idx = y * width + x
                if not seen[idx]:
                    seen[idx] = 1
                    queue.append((x, y))

    while queue:
        x, y = queue.popleft()
        r, g, b, a = pixels[x, y]
        pixels[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
            if 0 <= nx < width and 0 <= ny < height:
                idx = ny * width + nx
                if not seen[idx] and is_background(nx, ny):
                    seen[idx] = 1
                    queue.append((nx, ny))
    return image

def centered_square(image, size):
    bbox = image.getbbox()
    if not bbox:
        raise RuntimeError("Logo became empty after trimming.")
    image = image.crop(bbox)
    side = max(image.size)
    content = int(size * 0.80)
    image.thumbnail((content, content), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((size - image.width)//2, (size - image.height)//2))
    return canvas

logo = remove_edge_white(Image.open(SOURCE))
# Keep the cropped logo's original detail and center it in a transparent square.
bbox = logo.getbbox()
if not bbox:
    raise RuntimeError("No visible ChargeSpot logo found.")
logo = logo.crop(bbox)
side = max(logo.size)
logo.thumbnail((int(side * 0.96), int(side * 0.80)), Image.Resampling.LANCZOS)
square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
square.alpha_composite(logo, ((side-logo.width)//2, (side-logo.height)//2))
square.save(TRIMMED)

for density, size in (("mdpi",48),("hdpi",72),("xhdpi",96),("xxhdpi",144),("xxxhdpi",192)):
    out = ROOT / "android" / "app" / "src" / "main" / "res" / f"mipmap-{density}" / "ic_launcher.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    icon = square.copy()
    icon.thumbnail((size, size), Image.Resampling.LANCZOS)
    icon.save(out)
print("Prepared centered transparent ChargeSpot app icons.")

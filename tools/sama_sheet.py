#!/usr/bin/env python3
"""Lembar perbandingan sama-persis v0.8: game (kiri) vs promosi
(kanan) pada pose/skala/latar sama, plus overlay 50% di bawah.
Jalankan sesudah tools/capture_sama.tscn."""
import os
from PIL import Image, ImageDraw

HOME = os.path.expanduser("~")
OUT = os.path.join(HOME, "workspace/your_files/image/godot")
KAR = os.path.join(HOME, "workspace/your_files/image/karakter")

# id: (still promosi, pusat x promosi, tanah y promosi,
#      pusat x game, tanah y game, lebar crop, tinggi crop)
SPECS = {
    "kaji": ("/tmp/promo-kaji.png", 400, 840, 760, 980, 560, 560),
    "zeno": (os.path.join(KAR, "stickman-hitam-aura.png"),
             960, 968, 760, 980, 760, 1000),
    "yui": (os.path.join(KAR, "stickman-samurai-perempuan-pixel.png"),
            715, 980, 760, 980, 1500, 1080),
    "zeton": (os.path.join(KAR, "stickman-zeton-v3.png"),
              960, 952, 760, 980, 860, 1000),
}


def crop(img, cx, gy, w, h):
    """Crop w x h dengan pusat x=cx dan garis tanah 40px dari bawah."""
    x0 = int(cx - w / 2)
    y0 = int(gy + 40 - h)
    canvas = Image.new("RGB", (w, h), (0, 0, 0))
    canvas.paste(img, (-x0, -y0))
    return canvas


for cid, (promo_path, pcx, pgy, gcx, ggy, w, h) in SPECS.items():
    promo = crop(Image.open(promo_path).convert("RGB"), pcx, pgy, w, h)
    game = crop(Image.open(f"/tmp/sama-{cid}.png").convert("RGB"),
                gcx, ggy, w, h)
    overlay = Image.blend(game, promo, 0.5)
    scale = 900 / h
    tw, th = int(w * scale), 900
    sheet = Image.new("RGB", (tw * 2 + 12, th * 2 + 70), (16, 17, 22))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), f"{cid.upper()}  kiri=GAME v0.8  kanan=PROMOSI  "
           "bawah=overlay 50%", fill=(255, 210, 63))
    sheet.paste(game.resize((tw, th)), (0, 34))
    sheet.paste(promo.resize((tw, th)), (tw + 12, 34))
    sheet.paste(overlay.resize((tw, th)), (tw // 2 + 6, th + 40))
    path = os.path.join(OUT, f"sama-persis-{cid}.png")
    sheet.save(path)
    print(path, sheet.size)

# Pose serangan game (tidak ada still promosi sepose): satu lembar.
ids = ["kaji", "udin", "zeno", "yui", "zeton"]
sheet = Image.new("RGB", (5 * 380 + 48, 760), (16, 17, 22))
d = ImageDraw.Draw(sheet)
d.text((10, 8), "POSE SERANGAN GAME v0.8", fill=(255, 210, 63))
for i, cid in enumerate(ids):
    im = Image.open(f"/tmp/sama-{cid}-serang.png").convert("RGB")
    im = crop(im, 760, 980, 760, 1000).resize((380, 500))
    sheet.paste(im, (i * 392, 34))
    d.text((i * 392 + 10, 544), cid.upper(), fill=(255, 255, 255))
    im2 = crop(Image.open(f"/tmp/sama-{cid}.png").convert("RGB"),
               760, 980, 760, 1000).resize((190, 250))
    sheet.paste(im2, (i * 392, 570))
path = os.path.join(OUT, "sama-persis-serangan.png")
sheet.save(path)
print(path, sheet.size)

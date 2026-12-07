"""Vẽ lại ảnh nguồn của icon app (assets/icon/*.png): ghim bản đồ trắng có chữ Z trên nền san hô.
Hình giống assets/svg/t/logo.svg. Chạy:  python tool/gen_icon.py && dart run flutter_launcher_icons
"""
import math
import os

from PIL import Image, ImageDraw

CORAL, WHITE = (255, 92, 92, 255), (255, 255, 255, 255)
SIZE, SS = 1024, 4
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'icon')


def bezier(p0, p1, p2, p3, n=80):
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        yield tuple(u**3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t**3 * d for a, b, c, d in zip(p0, p1, p2, p3))


PIN = (list(bezier((24, 46), (24, 46), (7, 31.5), (7, 19)))
       + [(24 - 17 * math.cos(a * math.pi / 180), 19 - 17 * math.sin(a * math.pi / 180)) for a in range(0, 181, 2)]
       + list(bezier((41, 19), (41, 31.5), (24, 46), (24, 46))))
Z = [(17.5, 12), (30.5, 12), (30.5, 15.8), (23, 23.2), (30.5, 23.2), (30.5, 27), (17.5, 27), (17.5, 23.2), (25, 15.8), (17.5, 15.8)]


def glyph(d, height):
    """Ghim cao [height] px, đặt giữa ảnh (hình gốc cao 44 đơn vị, từ y=2 tới y=46)."""
    k = height * SS / 44
    c = SIZE * SS / 2
    at = lambda p: (c + (p[0] - 24) * k, c + (p[1] - 24) * k)
    d.polygon([at(p) for p in PIN], fill=WHITE)
    pts = [at(p) for p in Z]
    d.polygon(pts, fill=CORAL)
    d.line(pts + pts[:2], fill=CORAL, width=round(1.6 * k), joint='curve')


def save(name, height, tile=None, bg=(0, 0, 0, 0)):
    im = Image.new('RGBA', (SIZE * SS, SIZE * SS), bg)
    d = ImageDraw.Draw(im)
    if tile:
        a, b = (SIZE - tile) / 2 * SS, (SIZE + tile) / 2 * SS
        d.rounded_rectangle((a, a, b, b), radius=tile * 0.27 * SS, fill=CORAL)
    glyph(d, height)
    im.resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)


save('icon.png', 600, tile=940)
save('icon_foreground.png', 470)
save('icon_maskable.png', 560, bg=CORAL)

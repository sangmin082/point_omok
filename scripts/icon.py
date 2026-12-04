#!/usr/bin/env python3
"""앱 아이콘(1024×1024)을 그린다: 나무 판 위의 돌 넷과 값이 매겨진 다섯 번째 칸."""
import pathlib
from PIL import Image, ImageDraw, ImageFont

S = 4  # 슈퍼샘플링
N = 1024 * S
img = Image.new("RGB", (N, N), (224, 189, 126))
d = ImageDraw.Draw(img)

cell = N / 5
for i in range(6):
    p = int((i + 0.5) * cell)
    d.line([(p, 0), (p, N)], fill=(98, 68, 36), width=5 * S)
    d.line([(0, p), (N, p)], fill=(98, 68, 36), width=5 * S)
    d.line([(p - cell, 0), (p - cell, N)], fill=(98, 68, 36), width=5 * S)


def at(col, row):
    return ((col + 0.5) * cell, (row + 0.5) * cell)


def stone(center, color, edge=None):
    r = cell * 0.43
    x, y = center
    d.ellipse([x - r + 6 * S, y - r + 12 * S, x + r + 6 * S, y + r + 12 * S], fill=(150, 118, 70))
    d.ellipse([x - r, y - r, x + r, y + r], fill=color, outline=edge, width=3 * S)
    if color == (27, 30, 38):
        h = r * 0.5
        d.ellipse([x - r * 0.55, y - r * 0.6, x - r * 0.55 + h, y - r * 0.6 + h * 0.7], fill=(70, 74, 84))


# 대각선으로 흑돌 넷, 다섯 번째 칸은 주홍 값표
for k in range(4):
    stone(at(k, 4 - k), (27, 30, 38))
stone(at(1, 1), (248, 247, 243), edge=(120, 110, 95))
stone(at(3, 3), (248, 247, 243), edge=(120, 110, 95))
x, y = at(4, 0)
r = cell * 0.43
d.ellipse([x - r, y - r, x + r, y + r], fill=(198, 67, 43))
font = None
for path in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
             "/System/Library/Fonts/Supplemental/Arial Bold.ttf"]:
    if pathlib.Path(path).exists():
        font = ImageFont.truetype(path, int(cell * 0.56))
        break
d.text((x, y), "10", fill="white", font=font, anchor="mm")

out = pathlib.Path(__file__).resolve().parent.parent / "PointOmok/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img.resize((1024, 1024), Image.LANCZOS).save(out)
print(out)

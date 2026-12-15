"""launcher/game.json 의 name 으로 기본 카드 그림을 만들어요.

  launcher/cover.png    600×800   (런처 카드)
  launcher/preview.png  1920×1080 (큰 모니터 소개)

사용법 (프로젝트 폴더에서):  python tools/make_cover.py
Pillow 가 있으면 맑은 고딕 글씨로 예쁘게, 없으면 파이썬 기본 기능으로 글씨 없는 단색 그림을 만들어요.
(Pillow 설치:  pip install pillow)
이 그림은 "기본 그림"이에요. 나중에 게임에 어울리는 그림으로 바꿔 끼워도 돼요.
"""
import json
import os
import struct
import sys
import zlib

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
LAUNCHER = os.path.join(ROOT, "launcher")
FONT = "C:/Windows/Fonts/malgun.ttf"
SIZES = {"cover.png": (600, 800), "preview.png": (1920, 1080)}
TOP = (24, 90, 60)       # 위쪽 초록
BOTTOM = (8, 36, 28)     # 아래쪽 진한 초록
GOLD = (255, 220, 107)


def read_name() -> str:
    path = os.path.join(LAUNCHER, "game.json")
    with open(path, encoding="utf-8-sig") as f:
        return str(json.load(f).get("name", "게임"))


def gradient(width: int, height: int):
    """위→아래로 색이 변하는 줄 하나씩의 색 목록"""
    rows = []
    for y in range(height):
        t = y / max(height - 1, 1)
        rows.append(tuple(round(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    return rows


def write_plain_png(path: str, width: int, height: int) -> None:
    """Pillow 없이 단색 그라데이션 png (글씨 없음)"""
    raw = bytearray()
    for color in gradient(width, height):
        raw.append(0)
        raw += bytes(color) * width

    def chunk(kind: bytes, data: bytes) -> bytes:
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def write_pillow_png(path: str, width: int, height: int, name: str) -> None:
    from PIL import Image, ImageDraw, ImageFont
    image = Image.new("RGB", (width, height))
    draw = ImageDraw.Draw(image)
    for y, color in enumerate(gradient(width, height)):
        draw.line([(0, y), (width, y)], fill=color)
    # 글씨가 그림 폭의 80% 안에 들어가는 가장 큰 크기를 찾아요
    size = int(height * 0.16)
    while size > 20:
        font = ImageFont.truetype(FONT, size)
        box = draw.textbbox((0, 0), name, font=font)
        if box[2] - box[0] <= width * 0.8:
            break
        size -= 4
    box = draw.textbbox((0, 0), name, font=font)
    x = (width - (box[2] - box[0])) / 2 - box[0]
    y = (height - (box[3] - box[1])) * (0.84 if height > width else 0.86) - box[1]
    paste_cards(image, width, height)
    draw.text((x + 4, y + 4), name, font=font, fill=(0, 0, 0))  # 그림자
    draw.text((x, y), name, font=font, fill=GOLD)
    image.save(path)


CARDS = os.path.join(ROOT, "assets", "cards")
CARD_NAMES = ["08_1.png", "01_1.png", "03_1.png"]  # 화투 패 3장 (왼쪽, 가운데, 오른쪽)


def paste_cards(image, width: int, height: int) -> None:
    """화투 패 3장을 부채처럼 펼쳐 붙여요 (assets/cards 가 있을 때만)"""
    from PIL import Image
    angles = [-14, 0, 14]
    card_h = int(height * (0.46 if height > width else 0.52))
    for i, name in enumerate(CARD_NAMES):
        path = os.path.join(CARDS, name)
        if not os.path.exists(path):
            continue
        card = Image.open(path).convert("RGBA")
        card = card.resize((int(card.width * card_h / card.height), card_h))
        card = card.rotate(-angles[i], expand=True, resample=Image.BICUBIC)
        cx = width / 2 + (i - 1) * width * (0.24 if height > width else 0.13)
        cy = height * (0.30 if height > width else 0.42) + (abs(i - 1) * height * 0.02)
        image.paste(card, (int(cx - card.width / 2), int(cy - card.height / 2)), card)


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    try:
        name = read_name()
    except (OSError, ValueError) as err:
        print("launcher/game.json 을 읽지 못했어요:", err)
        return 1
    try:
        import PIL  # noqa: F401
        use_pillow = os.path.exists(FONT)
        if not use_pillow:
            print("맑은 고딕(malgun.ttf)이 없어서 글씨 없는 그림으로 만들어요.")
    except ImportError:
        use_pillow = False
        print("Pillow 가 없어서 글씨 없는 단색 그림으로 만들어요. (pip install pillow 하면 글씨가 들어가요)")
    for file_name, (width, height) in SIZES.items():
        path = os.path.join(LAUNCHER, file_name)
        if use_pillow:
            write_pillow_png(path, width, height, name)
        else:
            write_plain_png(path, width, height)
        print("만들었어요: launcher/%s (%d×%d)" % (file_name, width, height))
    return 0


if __name__ == "__main__":
    sys.exit(main())

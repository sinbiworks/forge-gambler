#!/usr/bin/env python3
"""대장간 도박사 앱 아이콘을 코드로 그려서 PNG/ICO 파일로 저장한다.

외부 그림 파일 없이 24×24 픽셀 지도(아래 ICON)만으로 그리므로 저작권 걱정이 없다.
파이썬 기본 모듈(zlib, struct)만 쓰므로 따로 설치할 것이 없다.

실행 위치: 레포 맨 위 폴더
    python3 tool/make_icons.py

만드는 파일
- android/app/src/main/res/mipmap-*/ic_launcher.png (48~192px)
- web/favicon.png, web/icons/Icon-*.png
- windows/runner/resources/app_icon.ico
"""

import math
import os
import struct
import zlib

# 글자 하나 = 픽셀 하나. '.'은 배경(아래 glow로 은은한 불빛을 깐다).
ICON = [
    "........................",
    "...........EE...........",
    "..........EBbE.....y....",
    "...y......EBbE..........",
    "..........EBbE......o...",
    "..o.......EBbE..........",
    "..........EBbE....y.....",
    ".....y....EBbE..........",
    "..........EBbE..........",
    "..........EBbE...o......",
    "..........EBbE..........",
    ".......EEEEEEEEEE.......",
    ".......EyyyyyyyyE.......",
    ".......EEEEhhEEEE.......",
    "..........EhhE..........",
    "..........EyyE..........",
    "..EEEEEEEEEEEEEEEEEEEE..",
    "EEGGGGGGGGGGGGGGGGGGGGE.",
    "EggggggggggggggggggggggE",
    ".EEEEggggggggggggggEEEE.",
    "......EddddddddddE......",
    "....EEggggggggggggEE....",
    "...EggggggggggggggggE...",
    "...EEEEEEEEEEEEEEEEEE...",
]

COLORS = {
    "E": (10, 10, 20),
    "B": (228, 232, 242),  # 칼날 밝은 면
    "b": (154, 162, 184),  # 칼날 어두운 면
    "y": (255, 200, 58),  # 금빛 칼막이·불티
    "o": (255, 122, 26),  # 주황 불티
    "h": (107, 58, 30),  # 손잡이
    "G": (138, 146, 166),  # 모루 윗면
    "g": (90, 96, 112),  # 모루
    "d": (58, 62, 76),  # 모루 허리
}

BG = (16, 20, 42)  # 밤하늘 남색
GLOW = (120, 46, 20)  # 용광로 불빛


def pixel_color(x, y):
    """지도 (x, y) 칸의 색. 빈칸이면 배경에 가운데가 밝은 불빛을 섞는다."""
    ch = ICON[y][x]
    if ch in COLORS:
        return COLORS[ch]
    # 칼 가운데(12, 9)에서 멀어질수록 불빛이 옅어진다.
    d = math.hypot(x + 0.5 - 12, y + 0.5 - 9) / 11
    t = max(0.0, 1 - d) ** 1.5
    return tuple(round(BG[i] + (GLOW[i] - BG[i]) * t) for i in range(3))


def render(size):
    """size×size 그림의 RGB 줄 목록. 칸 하나를 여러 픽셀로 키운다(가장 가까운 칸 색)."""
    n = len(ICON)
    rows = []
    for py in range(size):
        y = min(n - 1, py * n // size)
        rows.append([pixel_color(min(n - 1, px * n // size), y) for px in range(size)])
    return rows


def png_bytes(rows):
    """RGB 줄 목록을 PNG 파일 내용으로 바꾼다(필터 없음, zlib 압축)."""
    h, w = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + bytes(c for p in row for c in p) for row in rows)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )


def ico_bytes(png, size):
    """PNG 하나를 담은 윈도우 ICO 파일 내용. 256px는 크기 칸에 0을 쓴다."""
    s = 0 if size >= 256 else size
    header = struct.pack("<HHH", 0, 1, 1)
    entry = struct.pack("<BBBBHHII", s, s, 0, 0, 1, 32, len(png), 6 + 16)
    return header + entry + png


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    print(f"{path} ({len(data)} bytes)")


def main():
    android = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for folder, size in android.items():
        write(f"android/app/src/main/res/mipmap-{folder}/ic_launcher.png", png_bytes(render(size)))
    write("web/favicon.png", png_bytes(render(16)))
    for name, size in [("Icon-192", 192), ("Icon-512", 512), ("Icon-maskable-192", 192), ("Icon-maskable-512", 512)]:
        write(f"web/icons/{name}.png", png_bytes(render(size)))
    write("windows/runner/resources/app_icon.ico", ico_bytes(png_bytes(render(256)), 256))


if __name__ == "__main__":
    main()

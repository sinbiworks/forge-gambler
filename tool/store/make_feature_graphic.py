#!/usr/bin/env python3
"""구글 플레이 '그래픽 이미지'(1024×500)와 스토어 아이콘(512×512)을 만든다(26단계).

새 그림을 그리지 않고, 게임이 코드로 그린 타이틀 화면 캡처(store_shots_test.dart가 만든
docs/store/screenshots/01_title.png)에서 제목 글자와 용광로를 오려 붙인다.
그래서 저작권 걱정이 없다. 아이콘은 tool/make_icons.py가 만든 web/icons/Icon-512.png를 쓴다.

실행 위치: 레포 맨 위 폴더 (먼저 store_shots_test.dart로 캡처를 만든 뒤)
    python3 tool/store/make_feature_graphic.py
필요한 것: Pillow (pip install pillow)
"""

import shutil

from PIL import Image

TITLE = "docs/store/screenshots/01_title.png"
OUT_FEATURE = "docs/store/feature_graphic_1024x500.png"
OUT_ICON = "docs/store/icon_512.png"
NAVY = (11, 16, 38)  # 게임 배경색 #0B1026


def main():
    shot = Image.open(TITLE).convert("RGB")  # 1080×1920

    # 캡처에서 쓸 세로 범위(용광로와 땅). 이 범위를 높이 500에 맞춘다.
    top, bottom = 820, 1590
    scale = 500 / (bottom - top)

    # 배경: 캡처 왼쪽 끝 한 줄(밤하늘 띠와 땅)의 색을 가로로 늘려 깐다.
    # 그래서 용광로를 붙여도 하늘 띠가 끊기지 않는다.
    strip = shot.crop((4, top, 5, bottom)).resize((1024, 500), Image.NEAREST)
    canvas = strip.copy()

    # 오른쪽: 용광로와 모루. 픽셀 그림이라 NEAREST로 줄여 각진 느낌을 지킨다.
    furnace = shot.crop((0, top, 900, bottom))
    w = round(furnace.width * scale)
    furnace = furnace.resize((w, 500), Image.NEAREST)
    canvas.paste(furnace, (1024 - w + 40, 0))

    # 왼쪽 위: 제목 글자와 한 줄 소개. 바탕(남색)은 빼고 글자만 얹는다.
    title = shot.crop((40, 170, 1040, 490)).resize((560, 179), Image.LANCZOS)
    mask = Image.new("L", title.size, 0)
    px, mp = title.load(), mask.load()
    for y in range(title.height):
        for x in range(title.width):
            r, g, b = px[x, y]
            # 바탕색과 많이 다른 칸(글자·테두리)만 남긴다.
            diff = abs(r - NAVY[0]) + abs(g - NAVY[1]) + abs(b - NAVY[2])
            mp[x, y] = 255 if diff > 60 else 0
    canvas.paste(title, (16, 40), mask)

    canvas.save(OUT_FEATURE)
    shutil.copyfile("web/icons/Icon-512.png", OUT_ICON)
    print("만듦:", OUT_FEATURE, OUT_ICON)


if __name__ == "__main__":
    main()

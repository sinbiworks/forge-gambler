#!/usr/bin/env python3
"""대장간 도박사 효과음을 코드로 합성해서 WAV 파일로 저장한다.

녹음이나 남이 만든 소리 파일 없이, 사인파·잡음·감쇠 곡선을 더해서 만든다.
그래서 저작권 걱정이 없다. 파이썬 기본 모듈(wave, math, random)만 쓴다.
난수 시드를 고정해 두어서 몇 번을 돌려도 똑같은 파일이 나온다.

실행 위치: 레포 맨 위 폴더
    python3 tool/make_sfx.py

만드는 파일: assets/sfx/*.wav (22050Hz, 16비트, 모노)
"""

import math
import os
import random
import struct
import wave

RATE = 22050  # 1초에 몇 개의 소리 값을 쓰는지. 효과음에는 이 정도면 충분하다.
OUT = "assets/sfx"


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def mix(*tracks):
    """여러 소리를 겹친다(길이가 다르면 긴 쪽에 맞춘다)."""
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def delayed(track, seconds):
    return silence(seconds) + track


def tone(freq, seconds, decay, shape="sine", volume=1.0):
    """하나의 음. decay가 클수록 빨리 사그라든다. 시작 2ms는 살짝 키워서 '틱' 잡음을 막는다."""
    out = []
    n = int(RATE * seconds)
    for i in range(n):
        t = i / RATE
        phase = 2 * math.pi * freq * t
        if shape == "square":
            v = 1.0 if math.sin(phase) >= 0 else -1.0
            v *= 0.35  # 네모파는 같은 크기라도 시끄럽게 들려서 줄인다
        elif shape == "triangle":
            v = 2 / math.pi * math.asin(math.sin(phase))
        else:
            v = math.sin(phase)
        attack = min(1.0, t / 0.002)
        out.append(v * attack * math.exp(-decay * t) * volume)
    return out


def noise(seconds, decay, volume=1.0, smooth=0.0, seed=1):
    """잡음(쉿, 쨍 소리의 재료). smooth를 키우면 낮은 소리 쪽(퍽)이 된다."""
    rnd = random.Random(seed)
    out, prev = [], 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        v = rnd.uniform(-1, 1)
        prev = prev * smooth + v * (1 - smooth)
        out.append(prev * math.exp(-decay * t) * volume)
    return out


def clang(base, seconds, decay, volume=1.0):
    """쇠를 때리는 소리. 쇠는 배음이 정수배가 아니라서(종소리처럼) 어긋난 배수를 쓴다."""
    partials = [(1.0, 1.0), (2.76, 0.55), (5.40, 0.35), (8.93, 0.2)]
    layers = [
        tone(base * r, seconds, decay * (1 + r * 0.25), volume=volume * a)
        for r, a in partials
    ]
    # 망치가 닿는 순간의 짧은 '탁'
    layers.append(noise(0.03, 120, volume=volume * 0.6, seed=int(base)))
    return mix(*layers)


def normalize(track, peak=0.85):
    """가장 큰 값이 peak가 되게 키우거나 줄이고, 끝을 부드럽게 줄여 '툭' 끊김을 막는다."""
    m = max(abs(v) for v in track) or 1.0
    out = [v / m * peak for v in track]
    fade = int(RATE * 0.02)
    for i in range(1, min(fade, len(out)) + 1):
        out[-i] *= (i - 1) / fade
    return out


def save(name, track):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, f"{name}.wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in normalize(track)))
    print(f"{path} ({os.path.getsize(path)} bytes)")


def main():
    # 망치질: 판정마다 다른 소리
    save("hammer", clang(780, 0.35, 9))
    save(
        "hammer_perfect",
        mix(
            clang(1040, 0.45, 7),
            delayed(tone(2637, 0.15, 25, volume=0.25), 0.04),  # 반짝이는 높은 음
            delayed(tone(3136, 0.15, 25, volume=0.2), 0.09),
        ),
    )
    save(
        "hammer_miss",
        mix(
            tone(150, 0.2, 22, volume=0.9),
            noise(0.12, 30, volume=0.5, smooth=0.85, seed=3),
        ),
    )
    # 결과
    save(
        "success",
        mix(
            tone(1318.5, 0.18, 14, "triangle"),  # 미
            delayed(tone(1975.5, 0.35, 9, "triangle"), 0.09),  # 시 (올라가는 두 음)
        ),
    )
    save(
        "down",
        mix(
            tone(440, 0.16, 12, "square"),  # 라
            delayed(tone(330, 0.25, 10, "square"), 0.12),  # 미 (내려가는 두 음)
        ),
    )
    save(
        "destroy",
        mix(
            tone(80, 0.6, 6, volume=0.8),  # 낮게 울리는 쿵
            noise(0.5, 7, volume=0.6, smooth=0.3, seed=7),  # 와장창
            *[
                delayed(tone(random.Random(i).uniform(2400, 4200), 0.12, 30, volume=0.3), 0.03 + i * 0.055)
                for i in range(8)  # 쇳조각이 떨어지는 짤랑짤랑
            ],
        ),
    )
    save(
        "coin",
        mix(
            tone(987.8, 0.08, 20, "square"),  # 시
            delayed(tone(1318.5, 0.3, 9, "square"), 0.07),  # 미
        ),
    )
    save("tap", mix(tone(1200, 0.05, 80, "triangle"), noise(0.02, 200, volume=0.3, seed=11)))


if __name__ == "__main__":
    main()

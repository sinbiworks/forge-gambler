#!/usr/bin/env python3
"""대장간 도박사 효과음을 코드로 합성해서 WAV 파일로 저장한다.

녹음이나 남이 만든 소리 파일 없이, 사인파·잡음·감쇠 곡선을 더해서 만든다.
그래서 저작권 걱정이 없다. 파이썬 기본 모듈(wave, math, random)만 쓴다.
난수 시드를 고정해 두어서 몇 번을 돌려도 똑같은 파일이 나온다.

실행 위치: 레포 맨 위 폴더
    python3 tool/make_sfx.py

만드는 파일: assets/sfx/*.wav (22050Hz, 16비트, 모노)
            assets/music/*.wav (11025Hz, 16비트, 모노, 끊김 없이 이어지는 배경음악 2곡, 22단계)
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


def save(name, track, out=OUT, rate=RATE, fade=True):
    os.makedirs(out, exist_ok=True)
    path = os.path.join(out, f"{name}.wav")
    data = normalize(track) if fade else normalize_loop(track)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in data))
    print(f"{path} ({os.path.getsize(path)} bytes)")


def normalize_loop(track, peak=0.6):
    """배경음악용: 크기만 맞추고 끝을 줄이지 않는다(처음과 끝이 이어져야 해서)."""
    m = max(abs(v) for v in track) or 1.0
    return [v / m * peak for v in track]


# ───────────────────── 22단계: 늘어난 효과음과 배경음악 ─────────────────────

# 장조 음계(도레미파솔라시)의 반음 간격. 성공음이 단계마다 '한 칸씩' 올라가게 쓴다.
MAJOR = [0, 2, 4, 5, 7, 9, 11]


def scale_freq(base, step):
    """base에서 장조 음계로 step칸 올라간 음의 주파수."""
    octave, i = divmod(step, len(MAJOR))
    return base * 2 ** ((octave * 12 + MAJOR[i]) / 12)


def success_for_level(level):
    """+level 성공음. 기획안: 성공할 때 단계가 오를수록 음 높이가 한 칸씩 올라간다."""
    low = scale_freq(659.25, level - 1)  # +1은 미에서 시작
    high = scale_freq(659.25, level + 3)
    layers = [
        tone(low, 0.18, 14, "triangle"),
        delayed(tone(high, 0.35, 9, "triangle"), 0.09),
    ]
    if level >= 7:  # 높은 단계는 반짝이는 세 번째 음을 더한다
        layers.append(delayed(tone(high * 2, 0.3, 12, "triangle", volume=0.35), 0.16))
    if level >= 10:  # 전설: 화음까지
        layers.append(delayed(tone(high * 1.5, 0.5, 6, "triangle", volume=0.5), 0.2))
    return mix(*layers)


def heartbeat():
    """+7 이상 긴장 연출의 심장 박동. 낮은 쿵-쿵 두 번."""
    beat = lambda v: mix(tone(55, 0.18, 22, volume=v), noise(0.05, 60, volume=0.2 * v, smooth=0.95, seed=5))
    return mix(beat(1.0), delayed(beat(0.7), 0.2))


def fanfare():
    """왕실 주문이 오거나 판을 깼을 때: 솔-도-미-솔 나팔."""
    notes = [392.0, 523.25, 659.25, 784.0]
    layers = [delayed(tone(f, 0.22, 6, "square", volume=0.8), i * 0.11) for i, f in enumerate(notes)]
    layers.append(delayed(tone(1046.5, 0.6, 4, "square", volume=0.7), 0.44))
    layers.append(delayed(tone(523.25, 0.6, 4, "triangle", volume=0.6), 0.44))
    return mix(*layers)


def fail():
    """판 실패: 천천히 내려가는 세 음."""
    notes = [392.0, 349.2, 293.7]
    return mix(*[delayed(tone(f, 0.4, 5, "triangle"), i * 0.22) for i, f in enumerate(notes)])


def card():
    """아침 사건 카드가 뒤집히는 소리: 짧은 '샥'과 작은 종."""
    return mix(noise(0.09, 40, volume=0.6, smooth=0.2, seed=13), delayed(tone(1568, 0.2, 18, "triangle", volume=0.4), 0.05))


MUSIC_RATE = 11025  # 배경음악은 낮은 음이 많아 이 정도면 충분하다(파일 크기를 줄임).


def music_tone(freq, seconds, decay, shape, volume, rate=MUSIC_RATE):
    """배경음악용 음 하나(MUSIC_RATE로 만든다)."""
    out = []
    n = int(rate * seconds)
    for i in range(n):
        t = i / rate
        phase = 2 * math.pi * freq * t
        if shape == "square":
            v = (1.0 if math.sin(phase) >= 0 else -1.0) * 0.3
        elif shape == "triangle":
            v = 2 / math.pi * math.asin(math.sin(phase))
        else:
            v = math.sin(phase)
        attack = min(1.0, t / 0.005)
        release = min(1.0, (seconds - t) / 0.02)  # 다음 음과 겹칠 때 '틱'이 나지 않게
        out.append(v * attack * max(0.0, release) * math.exp(-decay * t) * volume)
    return out


def song(bpm, bars, chords, melody, bass_shape="triangle", lead_shape="square", lead_volume=0.35):
    """간단한 반복 곡. chords: 마디마다 근음 주파수, melody: 8분음표마다 음계 칸(None은 쉼표)."""
    beat = 60 / bpm
    eighth = beat / 2
    total = int(MUSIC_RATE * beat * 4 * bars)
    buf = [0.0] * total

    def put(track, at):
        start = int(at * MUSIC_RATE)
        for i, v in enumerate(track):
            j = (start + i) % total  # 끝을 넘으면 처음으로 감아서 이음새가 없게
            buf[j] += v

    for bar in range(bars):
        root = chords[bar % len(chords)]
        for b in range(4):  # 박마다 베이스(근음, 5도)
            f = root if b % 2 == 0 else root * 1.5
            put(music_tone(f / 2, beat * 0.9, 3, bass_shape, 0.8), (bar * 4 + b) * beat)
    for i, step in enumerate(melody):
        if step is None:
            continue
        put(music_tone(scale_freq(261.63, step), eighth * 1.6, 5, lead_shape, lead_volume), i * eighth)
    # 쇠 두드리는 박자(대장간 느낌): 1·3박에 작은 쨍
    rnd = random.Random(21)
    for b in range(bars * 4):
        if b % 2 == 0:
            n = int(MUSIC_RATE * 0.05)
            click = [rnd.uniform(-1, 1) * math.exp(-80 * i / MUSIC_RATE) * 0.15 for i in range(n)]
            put(click, b * beat)
    return buf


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

    # 22단계: 단계별 성공음 +1~+10, 심장 박동, 나팔, 실패, 사건 카드
    for level in range(1, 11):
        save(f"success_{level}", success_for_level(level))
    save("heartbeat", heartbeat())
    save("fanfare", fanfare())
    save("fail", fail())
    save("card", card())

    # 22단계: 배경음악 2곡(기획안: 잔잔한 대장간 루프 1곡, 왕실 주문용 긴장감 있는 곡 1곡)
    C, F, G, A = 261.63, 349.23, 392.0, 220.0
    calm = [0, None, 2, 4, None, 4, 2, None, 1, None, 2, None, 0, None, None, None,
            4, None, 5, 7, None, 5, 4, None, 2, None, 4, None, 2, 1, 0, None] * 2
    save("forge_calm", song(84, 8, [C, A, F, G], calm, lead_shape="triangle", lead_volume=0.3),
         out="assets/music", rate=MUSIC_RATE, fade=False)
    D, Bb = 293.66, 233.08
    tense = [5, 5, 6, None, 5, 4, 2, None, 5, 5, 6, None, 7, None, 6, 5,
             4, 4, 5, None, 4, 2, 1, None, 2, None, 4, None, 5, None, None, None] * 2
    save("royal_tense", song(126, 8, [A, F, D, A * 1.0, Bb, F, G * 0.75 * 1.5, A], tense, bass_shape="square", lead_volume=0.3),
         out="assets/music", rate=MUSIC_RATE, fade=False)


if __name__ == "__main__":
    main()

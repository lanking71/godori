"""섯다 게임 효과음을 직접 만들어요. (저작권 걱정 없는, 우리가 만든 소리)

실행: python tools/make_sounds.py   (numpy 가 필요해요: pip install numpy)
      python tools/make_sounds.py hand   (족보 등급 소리 4개만 다시 만들기)
결과: assets/sounds/*.wav

소리는 "숫자로 그린 파도"예요. 1초에 44100개 숫자를 만들어서 스피커를 흔들어요.
"""
import os
import sys
import wave

import numpy as np

RATE = 44100
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
rng = np.random.default_rng(7)  # 매번 같은 소리가 나오도록 고정


def t(seconds: float) -> np.ndarray:
    return np.arange(int(RATE * seconds)) / RATE


def envelope(n: int, attack: float, release: float) -> np.ndarray:
    """소리가 커졌다가(attack) 작아지는(release) 모양"""
    env = np.ones(n)
    a = max(1, int(RATE * attack))
    r = max(1, int(RATE * release))
    env[:a] = np.linspace(0, 1, a)
    env[-r:] *= np.linspace(1, 0, r) ** 2
    return env


def tone(freq: float, seconds: float, harmonics=(1.0, 0.4, 0.2), decay=4.0) -> np.ndarray:
    """종처럼 '띵' 하고 울리는 음"""
    x = t(seconds)
    s = sum(a * np.sin(2 * np.pi * freq * (i + 1) * x) for i, a in enumerate(harmonics))
    return s * np.exp(-decay * x) * envelope(len(x), 0.005, 0.05)


def noise(seconds: float) -> np.ndarray:
    return rng.uniform(-1, 1, int(RATE * seconds))


def lowpass(x: np.ndarray, amount: float) -> np.ndarray:
    """높은 소리를 깎아서 부드럽게 (amount 가 작을수록 더 둥글게)"""
    y = np.zeros_like(x)
    prev = 0.0
    for i, v in enumerate(x):
        prev += amount * (v - prev)
        y[i] = prev
    return y


def mix(length: float, *parts) -> np.ndarray:
    """(시작 시간, 소리) 들을 한 줄에 겹쳐 놓아요"""
    out = np.zeros(int(RATE * length))
    for start, snd in parts:
        i = int(RATE * start)
        end = min(len(out), i + len(snd))
        out[i:end] += snd[: end - i]
    return out


def save(name: str, x: np.ndarray, volume: float = 0.8) -> None:
    x = x / (np.max(np.abs(x)) + 1e-9) * volume
    data = (x * 32767).astype(np.int16)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print("만들었어요:", os.path.normpath(path))


def card_snap(seconds=0.06) -> np.ndarray:
    """카드가 '탁' 하는 짧은 소리"""
    n = noise(seconds)
    return lowpass(n, 0.5) * np.exp(-60 * t(seconds))


def flip() -> np.ndarray:
    # 휙(바람) + 탁(카드가 놓임)
    whoosh = lowpass(noise(0.18), 0.15) * np.sin(np.linspace(0, np.pi, int(RATE * 0.18)))
    return mix(0.3, (0.0, whoosh * 0.6), (0.17, card_snap() * 1.4))


def slide() -> np.ndarray:
    # 좌악~ : 점점 높아지는 바람 소리
    seconds = 0.55
    n = noise(seconds)
    x = t(seconds)
    sweep = np.zeros_like(n)
    prev = 0.0
    for i, v in enumerate(n):
        amount = 0.03 + 0.25 * (x[i] / seconds)
        prev += amount * (v - prev)
        sweep[i] = prev
    sweep *= envelope(len(n), 0.08, 0.2)
    return mix(0.7, (0.0, sweep), (0.5, card_snap(0.08) * 0.8))


def slap() -> np.ndarray:
    # 손으로 화투를 '딱!' 내리치는 소리: 날카로운 찰싹 + 담요가 울리는 낮은 '툭'
    crack = highpass(noise(0.05), 0.25) * np.exp(-110 * t(0.05))
    x = t(0.16)
    thump = np.sin(2 * np.pi * np.cumsum(np.linspace(210, 90, len(x))) / RATE) * np.exp(-32 * x)
    return mix(0.22, (0.0, crack * 1.5), (0.0, card_snap(0.08) * 1.6), (0.002, thump * 0.9))


def deal() -> np.ndarray:
    # 패를 한 장 돌릴 때 '슉-탁' : 짧게 날아가는 바람 소리 + 바닥에 놓이는 소리
    seconds = 0.14
    n = noise(seconds)
    x = t(seconds)
    swish = np.zeros_like(n)
    prev = 0.0
    for i, v in enumerate(n):
        amount = 0.08 + 0.35 * (x[i] / seconds)  # 점점 높아지는 '슉'
        prev += amount * (v - prev)
        swish[i] = prev
    swish *= np.sin(np.linspace(0, np.pi, len(n))) ** 2
    return mix(0.22, (0.0, swish * 0.9), (0.13, card_snap(0.05) * 1.2))


def shuffle() -> np.ndarray:
    # 패를 섞는 '드르륵'
    parts = [(0.02 + i * 0.035 + rng.uniform(0, 0.01), card_snap(0.03) * rng.uniform(0.5, 1.0)) for i in range(18)]
    return mix(0.75, *parts)


def turn() -> np.ndarray:
    # 차례가 바뀔 때 '띵'
    return tone(880, 0.6, decay=6.0)


def miss() -> np.ndarray:
    # 빈 곳 / 밖으로 나감: '뿌우' 내려가는 소리
    x = t(0.5)
    freq = np.linspace(300, 150, len(x))
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    s = np.sign(np.sin(phase)) * 0.3 + np.sin(phase)
    return lowpass(s, 0.2) * envelope(len(x), 0.01, 0.15)


def win() -> np.ndarray:
    # 승리 팡파레: 도 미 솔 도~
    notes = [(0.0, 523.25, 0.25), (0.15, 659.25, 0.25), (0.30, 783.99, 0.25), (0.45, 1046.5, 1.2)]
    parts = [(start, tone(f, d, harmonics=(1.0, 0.5, 0.3, 0.15), decay=2.5)) for start, f, d in notes]
    parts.append((0.45, tone(1318.5, 1.2, decay=2.5) * 0.5))
    return mix(1.8, *parts)


def draw() -> np.ndarray:
    # 무승부 / 다시 하기: '띵 동'
    return mix(1.0, (0.0, tone(659.25, 0.5)), (0.25, tone(523.25, 0.7)))


# ---- 족보 등급별 패 공개 소리 (끗 / 좋은 끗 / 땡 / 광땡) ----

def highpass(x: np.ndarray, amount: float) -> np.ndarray:
    """낮은 소리를 깎아서 '치지직' 같은 높은 소리만 남겨요"""
    return x - lowpass(x, amount)


def rising(seconds: float, f0: float, f1: float) -> np.ndarray:
    """위이잉~ 점점 높아지는 소리 (기대감을 키워요)"""
    x = t(seconds)
    freq = np.linspace(f0, f1, len(x))
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    s = np.sin(phase) + 0.3 * np.sin(2 * phase)
    return s * envelope(len(x), 0.05, 0.05) * np.linspace(0.2, 1.0, len(x))


def boom(seconds: float, freq: float) -> np.ndarray:
    """쿵! 하고 울리는 낮은 소리 (처음엔 높았다가 쑥 내려가요)"""
    x = t(seconds)
    sweep = freq * (1 + 2 * np.exp(-12 * x))
    thump = np.sin(2 * np.pi * np.cumsum(sweep) / RATE) * np.exp(-5 * x)
    rumble = lowpass(noise(seconds), 0.08) * np.exp(-9 * x) * 2.0
    return thump + rumble


def crackle(seconds: float = 0.25) -> np.ndarray:
    """불꽃놀이 '파바박'"""
    return highpass(noise(seconds), 0.4) * np.exp(-18 * t(seconds))


def hand_kkeut() -> np.ndarray:
    # 끗: 가볍게 '퐁' + 카드 탁
    x = t(0.3)
    pop = np.sin(2 * np.pi * np.cumsum(np.linspace(520, 300, len(x))) / RATE) * np.exp(-14 * x)
    return mix(0.35, (0.0, pop), (0.0, card_snap(0.05) * 0.8))


def hand_good() -> np.ndarray:
    # 좋은 끗: 반짝반짝 '띠리링~'
    notes = [1046.5, 1318.5, 1568.0, 2093.0]
    parts = [(i * 0.09, tone(f, 0.7, harmonics=(1.0, 0.35, 0.15), decay=5.0)) for i, f in enumerate(notes)]
    shimmer = highpass(noise(0.6), 0.3) * np.exp(-6 * t(0.6)) * 0.35
    parts.append((0.28, shimmer))
    return mix(1.1, *parts)


def hand_ddaeng() -> np.ndarray:
    # 땡: 위이잉 → 쿵! → 금빛 화음 '짜잔'
    chord = sum(tone(f, 1.1, harmonics=(1.0, 0.5, 0.3, 0.15), decay=3.0) for f in (784.0, 987.8, 1174.7)) * 0.6
    shimmer = highpass(noise(0.8), 0.3) * np.exp(-4 * t(0.8)) * 0.4
    return mix(1.6, (0.0, rising(0.35, 300, 1100) * 0.5), (0.34, boom(0.9, 80) * 1.1),
               (0.36, chord), (0.4, shimmer))


def hand_gwang() -> np.ndarray:
    # 광땡: 길게 차오르다가 → 큰 쿵! → 웅장한 화음 → 불꽃놀이 휘익, 파바박
    parts = [(0.0, rising(1.0, 150, 1400) * 0.55), (1.0, boom(1.4, 55) * 1.3)]
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        parts.append((1.02 + i * 0.06, tone(f, 1.9, harmonics=(1.0, 0.5, 0.3, 0.15), decay=1.8) * 0.7))
    parts.append((1.02, tone(1568.0, 1.9, decay=1.8) * 0.35))
    for start in (1.5, 1.9, 2.3, 2.65, 2.95):
        parts.append((start - 0.25, rising(0.25, 600, 1500) * 0.18))
        parts.append((start, crackle() * 0.9))
    return mix(3.3, *parts)


def make_hand_sounds() -> None:
    save("hand_kkeut.wav", hand_kkeut(), 0.6)
    save("hand_good.wav", hand_good(), 0.7)
    save("hand_ddaeng.wav", hand_ddaeng(), 0.85)
    save("hand_gwang.wav", hand_gwang(), 0.9)


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    if "hand" in sys.argv[1:]:
        make_hand_sounds()  # 족보 등급 소리 4개만 다시 만들어요 (python tools/make_sounds.py hand)
        raise SystemExit
    if "slap" in sys.argv[1:]:
        save("slap.wav", slap(), 0.9)  # 화투 내리치는 소리만 (python tools/make_sounds.py slap)
        raise SystemExit
    save("slap.wav", slap(), 0.9)
    save("flip.wav", flip())
    save("slide.wav", slide())
    save("shuffle.wav", shuffle(), 0.6)
    save("deal.wav", deal(), 0.7)
    save("turn.wav", turn(), 0.5)
    save("miss.wav", miss(), 0.6)
    save("win.wav", win())
    save("draw.wav", draw(), 0.6)
    make_hand_sounds()

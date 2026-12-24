"""Makes every sound of the game from scratch: python3 tools/make_sounds.py (needs numpy). Writes sounds/*.wav.

Nothing is recorded or taken from elsewhere. Loops have no seam, because their noise is built from whole waves."""
import os, wave
import numpy as np

RATE = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
rng = np.random.default_rng(7)


def noise(seconds, shape):
    """Endless noise; shape gives the loudness of each frequency in Hz."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    level = shape(np.maximum(f, 1.0))
    level[0] = 0
    x = np.fft.irfft(level * np.exp(2j * np.pi * rng.random(len(f))), n)
    return x / np.abs(x).max()


def band(low, high, fall=2.0):
    return lambda f: 1 / np.sqrt(1 + (low / f) ** (2 * fall)) / np.sqrt(1 + (f / high) ** (2 * fall)) / np.sqrt(f)


def swell(seconds, least, waves):
    t = np.arange(int(seconds * RATE)) / RATE / seconds * 2 * np.pi
    x = sum(np.sin(k * t + rng.random() * 6.28) / k ** 0.5 for k in waves)
    x = (x - x.min()) / (x.max() - x.min())
    return least + (1 - least) * x


def ring(freqs, decay, seconds, attack=0.001):
    t = np.arange(int(seconds * RATE)) / RATE
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / (decay * d)) for f, a, d in freqs)
    return x * np.minimum(t / attack, 1)


def scatter(seconds, times, make):
    """Lays short sounds into a loop; what runs over the end begins it again."""
    n = int(seconds * RATE)
    x = np.zeros(n)
    for t in times:
        s = make()
        np.add.at(x, (int(t * RATE) + np.arange(len(s))) % n, s)
    return x / np.abs(x).max()


def chirp(steps, gap=0.05):
    """A bird: [from Hz, to Hz, seconds, trill Hz] one after the other."""
    parts = []
    for a, b, long, trill in steps:
        t = np.arange(int(long * RATE)) / RATE
        f = a + (b - a) * t / long + (0.05 * a * np.sin(2 * np.pi * trill * t) if trill else 0)
        parts += [np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.sin(np.pi * t / long) ** 0.7, np.zeros(int(gap * RATE))]
    return np.concatenate(parts)


def save(name, x, loud):
    x = x / np.abs(x).max() * loud
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def grain():
    t = np.arange(int(rng.uniform(0.004, 0.014) * RATE)) / RATE
    return rng.uniform(0.2, 1) ** 2 * np.sin(2 * np.pi * rng.uniform(900, 4200) * t) * np.exp(-t / 0.003) * rng.choice([-1, 1])


def cobble():
    t = np.arange(int(0.07 * RATE)) / RATE
    return rng.uniform(0.6, 1) * (np.sin(2 * np.pi * rng.uniform(75, 120) * t) * np.exp(-t / 0.018) + 0.22 * np.sin(2 * np.pi * rng.uniform(700, 1500) * t) * np.exp(-t / 0.006))


def tick():
    t = np.arange(int(0.012 * RATE)) / RATE
    return np.sin(2 * np.pi * 3900 * t) * np.exp(-t / 0.0014) + 0.5 * np.sin(2 * np.pi * 6100 * t) * np.exp(-t / 0.0009)

def cry(tones, seconds, harmonics, rough=0.0, open_=1.0):
    """A call: tones are the pitch in Hz at even steps, harmonics how loud each overtone is, rough how hoarse it sounds."""
    n = int(seconds * RATE)
    u = np.linspace(0, 1, n)
    pitch = np.interp(u, np.linspace(0, 1, len(tones)), tones) * (1 + rough * 0.05 * np.interp(u, np.linspace(0, 1, 40), rng.normal(size=40)))
    turn = 2 * np.pi * np.cumsum(pitch) / RATE
    x = sum(a * np.sin(k * turn + rng.random() * 6.28) for k, a in enumerate(harmonics, 1))
    if rough:
        x = x * (1 + rough * np.sin(2 * np.pi * 62 * u * seconds)) + rough * 0.25 * rng.normal(size=n) * np.abs(x)
    return x * np.minimum(u / 0.08, 1) * np.minimum((1 - u) / 0.25, 1) ** open_


def quiet(seconds):
    return np.zeros(int(seconds * RATE))


def filtered(x, shape):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 1.0)
    return np.fft.irfft(np.fft.rfft(x) * shape(f), len(x))


def speech(seconds, pitch):
    """Somebody talks far off: syllables of vowels without any words."""
    n = int(seconds * RATE)
    x = np.zeros(n)
    at = rng.uniform(0, 1.0)
    while at < seconds - 0.4:
        if rng.random() < 0.16:                         # takes a breath, or listens
            at += rng.uniform(0.5, 2.2)
            continue
        long = rng.uniform(0.09, 0.24)
        f0 = pitch * rng.uniform(0.86, 1.2)
        first, second = [(300, 2200), (450, 1900), (700, 1250), (500, 950), (330, 750), (600, 1700)][rng.integers(6)]
        t = np.arange(int(long * RATE)) / RATE
        turn = 2 * np.pi * np.cumsum(f0 * (1 + 0.10 * np.sin(np.pi * t / long))) / RATE
        s = 0
        for k in range(1, int(3400 / f0)):
            f = k * f0
            s = s + np.sin(k * turn) / k ** 0.6 * (np.exp(-((f - first) / 130) ** 2) + 0.45 * np.exp(-((f - second) / 220) ** 2) + 0.03)
        s = s * np.sin(np.pi * t / long) ** 0.6 * rng.uniform(0.5, 1)
        i = int(at * RATE)
        m = min(len(s), n - i)
        x[i:i + m] += s[:m]
        at += long + rng.uniform(0.0, 0.07)
    return x


def clap():
    n = int(0.035 * RATE)
    t = np.arange(n) / RATE
    return rng.normal(size=n) * np.exp(-t / 0.007) * np.minimum(t / 0.002, 1)


def places():
    """What one hears of people, animals, churches and ships. A generator of its own, so that the older sounds stay as they are."""
    globals()["rng"] = np.random.default_rng(33)
    voices = sum(rng.uniform(0.35, 1) * np.roll(speech(9, rng.choice([105, 120, 135, 185, 205, 225])), rng.integers(9 * RATE)) for _ in range(16))
    save("murmur", filtered(voices, band(160, 1500, 1.0)) , 0.5)
    chirps = []
    for f, start, every in ((4300, 0.0, 0.5), (4650, 0.13, 0.4), (3950, 0.31, 0.75)):
        for k in range(int(6 / every)):
            chirps.append((start + k * every, f))
    x = np.zeros(6 * RATE)
    for at, f in chirps:
        for j in range(3):
            t = np.arange(int(0.028 * RATE)) / RATE
            s = np.sin(2 * np.pi * f * t) * np.sin(np.pi * t / 0.028) * (0.4 if f != 4300 else 0.7)
            np.add.at(x, (int((at + j * 0.042) * RATE) + np.arange(len(s))) % len(x), s)
    save("crickets", x + 0.05 * noise(6, band(3000, 6000)), 0.35)
    save("breeze", noise(8, band(140, 620, 1.6)) * swell(8, 0.35, [1, 2, 3, 5]) + 0.10 * noise(8, lambda f: np.exp(-((f - 780) / 60) ** 2)) * swell(8, 0.0, [2, 3]), 0.6)
    # animals
    honk = lambda f: cry([f, f * 1.45, f * 1.3], 0.30, [.5, 1, .8, .6, .35, .2], 0.35)
    save("goose", np.concatenate([honk(330), quiet(.16), honk(345), quiet(.22), honk(300)]), 0.4)
    quack = lambda a: a * cry([310, 290, 240], 0.17, [.3, .6, 1, .9, .7, .5, .4, .25], 0.6)
    save("duck", np.concatenate([quack(1), quiet(.08), quack(.85), quiet(.09), quack(.6), quiet(.10), quack(.4)]), 0.35)
    screech = [np.concatenate([quiet(rng.uniform(0, 1.6)), rng.uniform(.4, 1) * cry([2700 * k, 3500 * k, 2600 * k], rng.uniform(.09, .16), [1, .45, .15], 0.3)]) for k in rng.uniform(0.9, 1.15, 22)]
    x = np.zeros(int(2.0 * RATE))
    for s in screech:
        x[:len(s)] += s[:len(x)]
    save("parakeets", x * np.interp(np.arange(len(x)), [0, len(x) * .3, len(x) * .7, len(x)], [.2, 1, 1, 0]), 0.35)
    x = np.zeros(int(1.5 * RATE))
    for bird in range(7):
        at = rng.uniform(0, .16)
        while at < 1.35:
            s = clap() * rng.uniform(.4, 1) * (1.45 - at)
            i = int(at * RATE)
            m = min(len(s), len(x) - i)
            x[i:i + m] += s[:m]
            at += rng.uniform(.085, .105)
    save("flutter", filtered(x, band(350, 2600)), 0.5)
    save("pigeon", np.concatenate([cry([430, 520, 470], .22, [1, .12], .15), quiet(.05), cry([480, 560, 500], .50, [1, .12], .15), quiet(.07), cry([450, 420], .28, [1, .1], .15)]), 0.3)
    save("cow", cry([150, 178, 170, 128], 1.5, [.5, .9, 1, .7, .5, .35, .3, .2, .12], .18), 0.4)
    bleat = cry([420, 440, 400], .75, [.6, 1, .8, .6, .4, .3], .12)
    save("sheep", bleat * (1 + .55 * np.sin(2 * np.pi * 8.5 * np.arange(len(bleat)) / RATE)), 0.35)
    save("dog", np.concatenate([cry([420, 620, 330], .13, [.8, 1, .7, .5, .4, .3, .2], .7), quiet(.17), cry([400, 580, 310], .13, [.8, 1, .7, .5, .4, .3, .2], .7)]), 0.35)
    # birds of the woods
    save("blackbird", chirp([[2100, 2300, .16, 0], [2700, 2350, .14, 0], [1900, 2000, .20, 0], [2500, 3000, .10, 0], [6200, 5600, .05, 0], [5900, 6800, .06, 40]], 0.045), 0.35)
    save("great_tit", chirp([[4900, 4800, .09, 0], [3700, 3650, .13, 0]] * 4, 0.035), 0.3)
    save("cuckoo", np.concatenate([cry([700, 690], .20, [1, .06]), quiet(.13), cry([565, 550], .32, [1, .06]), quiet(.8), cry([700, 690], .20, [1, .06]), quiet(.13), cry([565, 550], .32, [1, .06])]), 0.3)
    x = np.zeros(int(.75 * RATE))
    for k in range(15):
        s = ring([(1150, 1, 1), (1900, .5, .7), (640, .5, 1)], .012, .06) * np.sin(np.pi * (k + 1.5) / 17)
        i = int(k * .042 * RATE)
        x[i:i + len(s)] += s
    save("woodpecker", x, 0.3)
    save("owl", np.concatenate([cry([360, 390, 370], .7, [1, .1], .06), quiet(1.1), cry([365, 372], .12, [1, .1], .06), quiet(.12), cry([370, 400, 360, 350], 1.2, [1, .1], .12)]), 0.3)
    # a church bell has a hum below and a minor third in it; a horn far down the river; wheels in a bend
    save("church_bell", ring([(196, .7, 2.2), (392, 1, 1.3), (466, .8, 1.0), (587, .45, .8), (784, .75, .6), (1175, .35, .35), (1570, .25, .25), (2100, .12, .15)], 1.5, 6.0, .003), 0.5)
    n = int(3.6 * RATE)
    t = np.arange(n) / RATE
    x = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in ((98, 1, 0), (196, .8, 1), (294, .45, 2), (392, .3, .5), (131, .7, .3), (262, .5, 2.1), (393, .25, 1.2)))
    save("ship_horn", filtered(x, band(60, 420, 1.0)) * np.minimum(t / .25, 1) * np.minimum((3.6 - t) / 1.1, 1) ** 1.5, 0.45)
    n = int(2.4 * RATE)
    t = np.arange(n) / RATE
    wobble = np.interp(t, np.linspace(0, 2.4, 30), rng.normal(size=30))
    x = sum(a * np.sin(2 * np.pi * np.cumsum(f * (1 + .006 * wobble)) / RATE) for f, a in ((1870, 1), (2790, .4), (3740, .25))) * np.interp(t, np.linspace(0, 2.4, 24), rng.uniform(.25, 1, 24))
    save("tram_squeal", (x + .25 * rng.normal(size=n) * np.abs(x)) * np.sin(np.pi * t / 2.4) ** .8, 0.3)



def main():
    os.makedirs(OUT, exist_ok=True)
    # what the wheels run on
    save("tyre_asphalt", noise(3, band(180, 1500)) * swell(3, 0.8, [2, 5, 9]), 0.6)
    save("tyre_loose", 0.5 * noise(3, band(300, 3200)) + scatter(3, rng.uniform(0, 3, 900), grain), 0.7)
    beats = (np.arange(42) + rng.uniform(-0.2, 0.2, 42)) / 14.0
    save("tyre_stones", scatter(3, beats, cobble) + 0.16 * noise(3, band(180, 1500)), 0.8)
    # the air, the drive
    save("wind", noise(6, band(90, 520, 1.5)) * swell(6, 0.55, [1, 2, 3, 5, 8]), 0.75)
    save("freewheel", scatter(1, (np.arange(24) + 0.5) / 24, tick), 0.5)
    whir = noise(1, band(900, 2600)) * (0.6 + 0.4 * np.sin(2 * np.pi * 26 * np.arange(RATE) / RATE))
    save("chain", whir, 0.4)
    save("brake", noise(2, band(1400, 3800)) * swell(2, 0.7, [3, 7, 11]), 0.4)
    # surroundings
    save("city", noise(8, band(50, 260, 1.6)) * swell(8, 0.5, [1, 2, 3, 5]), 0.6)
    save("leaves", noise(7, band(1500, 5200)) * swell(7, 0.15, [1, 2, 3, 4, 7]), 0.4)
    save("water", noise(6, band(250, 1300)) * swell(6, 0.2, [2, 5, 7, 11]), 0.5)
    # rain, from a generator of its own so that the other sounds stay as they are
    keep = globals()["rng"]
    globals()["rng"] = np.random.default_rng(21)
    drops = scatter(6, globals()["rng"].random(900) * 6, lambda: ring([(globals()["rng"].uniform(1800, 5200), globals()["rng"].uniform(0.1, 1.0), 1)], 0.006, 0.04))
    save("rain", noise(6, band(900, 6500)) + 0.5 * drops, 0.5)
    globals()["rng"] = keep
    save("bird1", chirp([[3400, 4300, .09, 0], [4300, 3500, .08, 0], [3400, 4300, .09, 0], [4300, 3300, .12, 0]]), 0.4)
    save("bird2", chirp([[5200, 4700, .05, 0]] * 5 + [[4600, 5600, .22, 28]], 0.035), 0.35)
    save("bird3", chirp([[2300, 2700, .16, 0], [2900, 2200, .24, 9], [2600, 3000, .10, 0]], 0.07), 0.4)
    save("bird4", chirp([[4100, 3000, .13, 0], [4100, 3000, .13, 0]], 0.09), 0.35)
    t = np.arange(int(0.42 * RATE)) / RATE
    cry = sum(np.sin(2 * np.pi * np.cumsum(k * (1150 + 420 * np.sin(np.pi * t / 0.42) ** 0.6)) / RATE) / k for k in (1, 2, 3)) * np.sin(np.pi * t / 0.42) ** 0.5
    save("gull", np.concatenate([cry, np.zeros(int(.08 * RATE)), cry[: int(.3 * RATE)] * np.linspace(1, 0, int(.3 * RATE))]), 0.4)
    # trams and cars
    hum = np.sin(2 * np.pi * 220 * np.arange(2 * RATE) / RATE) + 0.5 * np.sin(2 * np.pi * 331 * np.arange(2 * RATE) / RATE)
    save("tram", noise(2, band(60, 700, 1.4)) + 0.07 * hum, 0.7)
    bell = ring([(1320, 1, 1), (2640, .5, .6), (3570, .35, .4)], 0.35, 1.0)
    save("tram_bell", np.concatenate([bell[: int(.17 * RATE)], bell]), 0.55)
    save("car", noise(3, band(70, 900, 1.4)), 0.7)
    # signs from the game
    save("hello", np.concatenate([ring([(1760, 1, 1), (3520, .4, .5)], .12, .13), ring([(2349, 1, 1), (4698, .4, .5)], .25, .7)]), 0.45)
    save("beep", ring([(880, 1, 1), (1760, .25, 1)], .09, .22, .004), 0.4)
    save("go", ring([(1319, 1, 1), (2637, .3, 1)], .25, .6, .004), 0.45)
    up = [ring([(f, 1, 1), (2 * f, .35, .6)], .16, .13, .003) for f in (784, 988, 1175)]
    save("best", np.concatenate(up + [ring([(1568, 1, 1), (3136, .35, .6), (1175, .4, 1)], .4, 1.1, .003)]), 0.45)
    places()


if __name__ == "__main__":
    main()

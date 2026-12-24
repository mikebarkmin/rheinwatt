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


if __name__ == "__main__":
    main()

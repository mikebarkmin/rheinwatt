"""Makes the instruments of the music from scratch: python3 tools/make_music.py [FOLDER]  (needs numpy and scipy).
Writes music/rock.kit and music/techno.kit: a line of JSON {sound: [rate, first byte, bytes]}, then 16-bit samples. What is played with
them is in music/rock.json and music/techno.json, see scripts/music.gd.

Nothing is recorded or taken from elsewhere. A string is a sum of dying partials, plucked near the bridge; the amplifier bends it twice,
the loudspeaker is a filter. Names: power_40a is the chord on MIDI note 40, take a (the left guitar), power_40b the right one."""
import json, sys
from pathlib import Path
import numpy as np
from scipy import signal

HIGH = 96000                 # bending makes new high tones, so it is done at a high rate
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "music")
kit = {}
rng = np.random.default_rng(11)


def hz(note): return 440 * 2 ** ((note - 69) / 12)


def cut(x, rate, low=0, high=0, order=2):
    if low: x = signal.sosfilt(signal.butter(order, low, "hp", fs=rate, output="sos"), x)
    if high: x = signal.sosfilt(signal.butter(order, high, "lp", fs=rate, output="sos"), x)
    return x


def string(note, seconds, pluck=0.13, life=3.0, damp=1.0, cents=0.0, shake=0.0, late=0.0):
    """One plucked string. life: seconds until the lowest partial has nearly gone; damp: how much faster the high ones go."""
    n = int(seconds * HIGH); t = np.arange(n) / HIGH; f0 = hz(note + cents / 100)
    if shake: phase = 2 * np.pi * np.cumsum(f0 * 2 ** (shake / 1200 * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - .25) / .4, 0, 1))) / HIGH
    else: phase = 2 * np.pi * f0 * t
    x = np.zeros(n)
    for h in range(1, min(int(9000 / f0), 60) + 1):
        stiff = np.sqrt(1 + 0.00009 * h * h)
        x += np.sin(phase * h * stiff + rng.random() * .6) * np.sin(np.pi * h * pluck) / h * np.exp(-t * (3 / life) * (1 + damp * .10 * h))
    pick = rng.normal(size=n) * np.exp(-t * 900) * .10
    x = (x + cut(pick, HIGH, 1200, 6000)) * np.minimum(t * 1500, 1)
    return np.concatenate([np.zeros(int(late * HIGH)), x])[:n]


CAB = signal.firwin2(1201, [0, 60, 95, 140, 380, 900, 2200, 3300, 4600, 6500, 9000, HIGH / 2],
                     [0, .12, .75, .95, .70, .95, 2.1, 2.5, 1.2, .15, .008, 0], fs=HIGH)
def speaker(x): return signal.fftconvolve(x, CAB)[600:600 + len(x)]


def amp(x, gain, tight=110):
    x = cut(x / np.abs(x).max(), HIGH, tight, 0, 1)
    b, a = signal.iirpeak(780, .7, fs=HIGH); x = x + .9 * signal.lfilter(b, a, x)
    x = np.tanh(gain * x + .18) - np.tanh(.18)
    x = cut(x, HIGH, 70, 7500, 1)
    return speaker(np.tanh(2.2 * x))


def down(x, rate): return signal.resample_poly(x, rate, HIGH) if rate == 32000 else signal.resample_poly(x, 147, 320)


def save(name, x, rate, peak=.9, fade=.03):
    x = x - x.mean(); k = int(fade * rate); x[-k:] *= np.linspace(1, 0, k)
    kit[name] = (rate, (x / np.abs(x).max() * peak * 32767).astype("<i2").tobytes())


def pack(genre):
    index, at = {}, 0
    for name, (rate, data) in kit.items(): index[name] = [rate, at, len(data)]; at += len(data)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{genre}.kit").write_bytes(json.dumps(index).encode() + b"\n" + b"".join(d for _, d in kit.values()))
    print(genre, len(kit), "sounds,", round(at / 1e6, 1), "MB"); kit.clear()


def guitars():
    for note in range(40, 53, 2):
        for take in "ab":
            c = lambda: rng.uniform(-4, 4)
            chord = sum(string(note + k, 3.0, rng.uniform(.10, .16), 5, .7, c(), 0, i * rng.uniform(.003, .008)) * g for i, (k, g) in enumerate([(0, 1), (7, .85), (12, .7)]))
            save(f"power_{note}{take}", down(amp(chord, 14), 32000), 32000, fade=.5)
            mute = sum(string(note + k, .42, rng.uniform(.10, .16), .26, 2.2, c(), 0, i * .002) * g for i, (k, g) in enumerate([(0, 1), (7, .8)]))
            save(f"mute_{note}{take}", down(amp(mute, 10, 90), 32000), 32000)
    for note in range(63, 88, 3):
        x = string(note, 2.4, .21, 6, .5, 0, 24)
        x = cut(amp(x, 20, 200), HIGH, 0, 5200, 1)
        save(f"lead_{note}", down(x, 32000), 32000, fade=.4)
    for note in range(49, 80, 3):
        x = sum(string(note, 2.2, p, 2.6, 1.1, c) for p, c in ((.18, -3), (.31, 4)))
        x = speaker(np.tanh(1.3 * x / np.abs(x).max())) + .25 * cut(x / np.abs(x).max(), HIGH, 2500, 9000)
        save(f"clean_{note}", down(x, 32000), 32000, fade=.5)
    for note in range(28, 47, 3):
        x = string(note, 1.9, .16, 2.6, .8); x /= np.abs(x).max()
        dirt = speaker(np.tanh(6 * cut(x, HIGH, 250)))
        save(f"bass_{note}", down(cut(np.tanh(1.6 * x), HIGH, 35, 1100) + .33 * dirt, 32000), 32000, fade=.3)


SR = 44100
def noise(n): return rng.normal(size=n)
def time(s): return np.arange(round(s * SR)) / SR
def room(x, wet=.22, long=.35):
    t = time(long); ir = noise(len(t)) * np.exp(-t * 6.9 / long); ir = cut(ir, SR, 180, 7000); ir[:int(.006 * SR)] = 0; ir /= np.sqrt((ir ** 2).sum())
    wet_part = wet * signal.fftconvolve(x, ir); wet_part[:len(x)] += x; return wet_part
def skin(f0, f1, fast, fall, s):
    t = time(s); return np.sin(2 * np.pi * (f0 * t + (f1 - f0) * (1 - np.exp(-t * fast)) / fast)) * np.exp(-t * fall)


def metal(s, low, fall, partials, seed):
    """A cymbal: many partials that fit nothing, and noise, the high ones dying first."""
    r = np.random.default_rng(seed); t = time(s); x = np.zeros(len(t))
    for f in np.exp(r.uniform(np.log(low), np.log(15000), partials)):
        x += np.sin(2 * np.pi * f * t + r.random() * 6.3) * r.uniform(.3, 1) * np.exp(-t * fall * (.5 + f / 7000))
    hiss = signal.sosfilt(signal.butter(2, max(low * 1.8, 3500), "hp", fs=SR, output="sos"), r.normal(size=len(t)))
    return x / np.abs(x).max() + .5 * hiss / np.abs(hiss).max() * np.exp(-t * fall * 1.5)


def drums():
    t = time(.42)
    kick = skin(49, 150, 42, 9, .42) + .55 * cut(noise(len(t)), SR, 1800, 7000) * np.exp(-t * 170) + .30 * skin(95, 190, 60, 26, .42)
    save("kick", room(np.tanh(2.0 * kick), .10, .25), SR)
    for i in (1, 2):
        t = time(.36); wires = cut(noise(len(t)), SR, 1100, 11000)
        hit = .85 * skin(186 + i, 260, 60, 20, .36) + .45 * skin(331 + 2 * i, 380, 60, 28, .36) + .62 * wires * np.exp(-t * 17) + .8 * wires * np.exp(-t * 120)
        save(f"snare{i}", room(np.tanh(1.7 * hit), .38, .5), SR)
        save(f"hat{i}", cut(metal(.13, 2600, 42, 90, 20 + i), SR, 5200), SR)
    t = time(.12); save("rim", room(skin(1700, 1750, 40, 75, .12) + .5 * skin(480, 520, 40, 60, .12) + .2 * noise(len(t)) * np.exp(-t * 300), .3, .3), SR)
    save("open", cut(metal(.75, 2400, 5.5, 110, 23), SR, 4200), SR, fade=.2)
    save("crash", room(cut(metal(2.6, 420, 1.5, 260, 31), SR, 380), .2, .5), SR, fade=.6)
    ride = metal(1.1, 900, 3.2, 120, 41); t = time(1.1); ride = .55 * ride + .5 * np.sin(2 * np.pi * 4130 * t) * np.exp(-t * 16) + .3 * np.sin(2 * np.pi * 2790 * t) * np.exp(-t * 9)
    save("ride", cut(ride, SR, 1500), SR, fade=.3)
    for name, f in (("tom1", 165), ("tom2", 122), ("tom3", 84)):
        t = time(.6); x = skin(f, f * 1.5, 24, 8, .6) + .35 * skin(f * 1.6, f * 2, 30, 16, .6) + .3 * cut(noise(len(t)), SR, 900, 6000) * np.exp(-t * 70)
        save(name, room(np.tanh(1.5 * x), .3, .5), SR)


def saw(f, n, bright, voices=1, wide=0.0, square=False):
    """Saw waves without mirrored tones; bright(h * f, t) is the loudness of a partial over time."""
    t = np.arange(n) / SR; x = np.zeros(n)
    for v in range(voices):
        g = f * 2 ** (wide * (v - (voices - 1) / 2) / 1200); ph = rng.random() * 6.28 if voices > 1 else 0
        for h in range(1, min(int(14000 / g), 90) + 1, 2 if square else 1): x += np.sin(2 * np.pi * h * g * t + ph * h) / h * bright(h * g, t)
    return x


def sweep(low, high, fast, peak=0.0, steep=4):
    """A low-pass filter that closes after the start of a note, with a peak at its edge."""
    def level(f, t):
        edge = low + (high - low) * np.exp(-t * fast); q = f / edge
        return 1 / np.sqrt((1 - q ** 2) ** 2 / (1 + peak) ** 0 + (q / (1 + peak)) ** 2) * (1 / np.sqrt(1 + (q / 1.6) ** (2 * steep)))
    return level


def machines():
    t = time(.55); kick = skin(47, 230, 55, 6.5, .55) + .35 * skin(110, 420, 90, 40, .55) + .22 * cut(noise(len(t)), SR, 3000, 9000) * np.exp(-t * 260)
    save("kick", np.tanh(2.6 * kick), SR)
    save("thump", cut(np.tanh(1.4 * skin(46, 120, 40, 8, .5)), SR, 0, 900), SR)
    for i in (1, 2):
        t = time(.3); z = cut(noise(len(t)), SR, 900, 7500); e = sum(np.where(t >= d, np.exp(-np.maximum(t - d, 0) * k), 0) for d, k in ((0, 160), (.010, 160), (.021, 150), (.031, 22)))
        save(f"clap{i}", room(z * e, .5, .7), SR)
        save(f"hat{i}", cut(metal(.09, 3500, 55, 60, 50 + i), SR, 7000), SR)
        save(f"snare{i}", room(cut(noise(len(t)), SR, 1500, 12000) * np.exp(-t * 26) + .5 * skin(205, 300, 60, 26, .3), .25, .3), SR)
    save("open", cut(metal(.32, 3200, 9, 80, 53), SR, 6000), SR, fade=.12)
    save("ride", cut(metal(.55, 2800, 6, 120, 54), SR, 4500), SR, fade=.2)
    save("crash", room(cut(metal(2.6, 700, 1.4, 240, 55), SR, 900), .3, 1.0), SR, fade=.6)
    save("tick", room(skin(1250, 1400, 60, 60, .1), .4, .5), SR)
    save("tom", room(np.tanh(1.5 * skin(105, 190, 30, 11, .4)), .35, .5), SR)
    n = int(5.2 * SR); t = np.arange(n) / SR; u = t / t[-1]; z = noise(n); parts = [cut(z, SR, f, f * 2.2) for f in (500, 1100, 2400, 5000)]
    save("rise", sum(p * np.exp(-((u * 3.4 - k) / .8) ** 2) for k, p in enumerate(parts)) * (.15 + .85 * u ** 1.5), SR, fade=.02)
    for note in range(28, 47, 3):
        t = time(.55); f = hz(note); x = np.sin(2 * np.pi * f * t) + .5 * saw(f, len(t), sweep(130, 700, 14, .6)); save(f"bass_{note}", np.tanh(1.7 * x) * np.exp(-t * 2.2), SR, fade=.06)
        t = time(.7); x = cut(np.tanh(3 * (np.sin(2 * np.pi * f * t) + .3 * cut(noise(len(t)), SR, 40, 160))), SR, 0, 260); save(f"rumble_{note}", x * np.minimum(t / .05, 1) * np.exp(-t * 3), SR, fade=.1)
    for note in range(40, 80, 3):
        t = time(.34); x = saw(hz(note), len(t), sweep(260, 3600, 15, 7)); save(f"acid_{note}", np.tanh(2.2 * x / np.abs(x).max()) * np.exp(-t * 4), SR, fade=.04)
    for note in range(48, 61, 2):                    # no third, so that they fit every chord
        t = time(.7); x = sum(saw(hz(note + k), len(t), sweep(350, 4200, 9, 1.2), 3, 13) * g for k, g in ((0, 1), (7, .9), (12, .8), (17, .5)))
        save(f"stab_{note}", room(np.tanh(1.3 * x / np.abs(x).max()) * np.exp(-t * 5), .35, .9), SR, fade=.3)
        t = time(3.0); x = sum(saw(hz(note + k), len(t), lambda f, t: 1 / (1 + (f / (900 + 500 * np.sin(2 * np.pi * .4 * t))) ** 3), 3, 11) * g for k, g in ((0, 1), (7, .8), (12, .7), (14, .35)))
        save(f"pad_{note}", x * np.minimum(t / .25, 1), 44100, fade=1.0)
    for note in range(63, 88, 3):
        t = time(.9); x = saw(hz(note), len(t), sweep(1400, 7000, 5, .4), 5, 11); save(f"lead_{note}", x * np.minimum(t / .004, 1) * np.exp(-t * 2.4), SR, fade=.25)


def more_voices(genre):
    """Other instruments for the tune, so that the songs do not all sound the same."""
    for note in range(52 if genre == "rock" else 63, 88, 3):
        f = hz(note)
        if genre == "rock":
            t = time(2.9); turn = np.sin(2 * np.pi * 6.1 * t)             # an organ with a turning loudspeaker
            x = sum(g * np.sin(2 * np.pi * h * f * t + .18 * h ** .5 * turn) for h, g in ((.5, .5), (1, 1), (1.5, .35), (2, .7), (3, .45), (4, .3), (6, .12), (8, .1)))
            click = cut(noise(len(t)), SR, 1500, 5000) * np.exp(-t * 180) * .5
            save(f"organ_{note}", (np.tanh(.9 * x) * (1 + .13 * turn) + click) * np.minimum(t / .008, 1), SR, fade=.5)
            if note < 61: continue
            x = string(note, 1.8, .09, 2.6, .8, 0, 12); save(f"twang_{note}", down(amp(x, 3.2, 160), 32000), 32000, fade=.4)
        else:
            t = time(1.0); x = saw(f, len(t), sweep(500, 6500, 16, 1.5), 3, 9) + .4 * saw(2 * f, len(t), sweep(500, 6500, 22, 1), 2, 7)
            save(f"pluck_{note}", room(x / np.abs(x).max() * np.exp(-t * 5.5), .3, .6), SR, fade=.3)
            x = np.sin(2 * np.pi * f * t + 2.4 * np.exp(-t * 5) * np.sin(2 * np.pi * 3.5 * f * t)) + .3 * np.sin(4 * np.pi * f * t) * np.exp(-t * 7)
            save(f"bell_{note}", room(x * np.minimum(t / .002, 1) * np.exp(-t * 3.4), .3, .8), SR, fade=.4)


if __name__ == "__main__":
    guitars(); drums(); more_voices("rock"); pack("rock")
    machines(); more_voices("techno"); pack("techno")

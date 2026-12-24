"""Makes the instruments of the music: python3 tools/make_music.py SOUNDFONT [FOLDER]   (needs numpy, scipy and fluidsynth)
Writes FOLDER/*.pcm, one for each kit, or only the one named as third argument; tools/pack_music.gd makes music/*.kit of them, a fifth of
the size. synthwave, drumbass and funk hold only what rock and techno do not have: their songs borrow the rest.

    godot --headless --path . -s tools/pack_music.gd -- FOLDER

SOUNDFONT is "MS Basic.sf3", which comes with MuseScore 4 (MIT licence, see music/LICENSE.md): recorded drums, basses, guitars, piano, organ,
strings and choir. Here they are cut to their first sound, played through amplifiers, loudspeakers and a room, and balanced.
The machines of the techno and the tuned noises are computed. What is played with all this is written by tools/compose.py.

A .pcm file is a line of JSON {sound: {rate, at, size, stereo}} and then 16-bit samples. "pow_40a" is a family, a MIDI note and a take."""
import json, multiprocessing, os, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
from scipy import signal

SR, HIGH = 44100, 88200      # bending a wave makes new high tones, so that is done at twice the rate
FONT = sys.argv[1] if len(sys.argv) > 1 else ""
OUT = Path(sys.argv[2] if len(sys.argv) > 2 else tempfile.gettempdir())
rng = np.random.default_rng(11)
kit = {}


# ---- the recordings ----

def recorded(bank, program, notes):
    """notes: (MIDI note, how hard, seconds held, seconds in all). Gives back a stereo recording of each, beginning with its first sound."""
    def number(n):
        o = [n & 127]; n >>= 7
        while n: o.append(128 | n & 127); n >>= 7
        return bytes(reversed(o))
    ch = 9 if bank == 128 else 0; ev = b"\0\xff\x51\x03\x0f\x42\x40" + (b"" if bank == 128 else b"\0" + bytes([0xB0, 0, bank])) + b"\0" + bytes([0xC0 | ch, program]); wait = 100
    for n, v, held, all_ in notes: ev += number(wait) + bytes([0x90 | ch, n, v]) + number(int(held * 1000)) + bytes([0x80 | ch, n, 0]); wait = int((all_ - held) * 1000)
    ev += number(wait) + b"\xff\x2f\0"
    with tempfile.TemporaryDirectory() as d:
        Path(d, "a.mid").write_bytes(b"MThd" + struct.pack(">IHHH", 6, 0, 1, 1000) + b"MTrk" + struct.pack(">I", len(ev)) + ev)
        subprocess.run(["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", "0.6", "-r", str(SR), "-O", "float", "-T", "wav", "-F", d + "/a.wav", FONT, d + "/a.mid"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        b = Path(d, "a.wav").read_bytes()
    i = b.index(b"data") + 8; x = np.frombuffer(b[i:len(b) - (len(b) - i) % 8], "<f4").reshape(-1, 2).astype(float)
    out, t = [], .1
    for n, v, held, all_ in notes:
        y = x[int(t * SR):int((t + all_) * SR)]; m = np.abs(y).max(1); first = max(int(np.argmax(m > m.max() * .06)) - 60, 0)
        out.append(y[first:] * np.minimum(np.arange(len(y) - first) / 40, 1)[:, None]); t += all_
    return out


# ---- tools ----

def hz(note): return 440 * 2 ** ((note - 69) / 12)
def time(s): return np.arange(round(s * SR)) / SR
def noise(n): return rng.normal(size=n)
def norm(x): return x / np.abs(x).max()
def mono(x): return x.mean(1) if x.ndim == 2 else x


def cut(x, low=0, high=0, order=2, rate=SR):
    if low: x = signal.sosfilt(signal.butter(order, low, "hp", fs=rate, output="sos"), x, axis=0)
    if high: x = signal.sosfilt(signal.butter(order, high, "lp", fs=rate, output="sos"), x, axis=0)
    return x


def bell(x, f, db, q=1.0, rate=SR):
    a = 10 ** (db / 40); w = 2 * np.pi * f / rate; k = np.sin(w) / 2 / q; c = -2 * np.cos(w)
    return signal.lfilter(np.array([1 + k * a, c, 1 - k * a]) / (1 + k / a), [1, c / (1 + k / a), (1 - k / a) / (1 + k / a)], x, axis=0)


def shelf(x, f, db, rate=SR):
    """More or less of everything above f."""
    return x + (10 ** (db / 20) - 1) * cut(x, f, 0, 1, rate)


def squeeze(x, floor, ratio, fast=.003, slow=.12, rate=SR):
    """A compressor. floor in dB below the peak."""
    level = np.abs(x).max(1) if x.ndim == 2 else np.abs(x)
    env = np.maximum.reduceat(level, np.arange(0, len(level), 32)); up, dn = np.exp(-32 / rate / fast), np.exp(-32 / rate / slow); e = 0.0; out = np.zeros(len(env))
    for i, v in enumerate(env): k = up if v > e else dn; e = v + (e - v) * k; out[i] = e
    db = 20 * np.log10(np.maximum(out / level.max(), 1e-5)); gain = 10 ** (np.minimum(floor - db, 0) * (1 - 1 / ratio) / 20)
    g = np.interp(np.arange(len(level)), np.arange(len(env)) * 32 + 16, gain)
    return x * (g[:, None] if x.ndim == 2 else g)


_rooms = {}
def room(x, wet, long, dark=6500, late=.008, bright=250):
    """Into a stereo room."""
    key = (long, dark, late, bright)
    if key not in _rooms:
        r = np.random.default_rng(5); t = time(long * 1.15); sides = []
        for s in range(2):
            ir = r.normal(size=len(t)) * np.exp(-t * 6.9 / long) * np.clip((t - late) / .004, 0, 1)
            for k in range(9): ir[int((late + r.uniform(0, .035)) * SR)] += r.choice((-1, 1)) * 9 * .8 ** k
            low = cut(ir, 0, 1800, 1); ir = low + (cut(ir, bright, dark) - cut(low, bright, dark)) * np.exp(-t * 3 / long); sides.append(cut(ir, bright) / np.sqrt((ir ** 2).sum()))
        _rooms[key] = np.stack(sides, 1)
    ir = _rooms[key]; x = x if x.ndim == 2 else np.stack([x, x], 1); y = np.zeros((len(x) + len(ir) - 1, 2)); y[:len(x)] = x
    for s in range(2): y[:, s] += wet * signal.fftconvolve(x[:, s], ir[:, s])
    return y


def pan(x, p):
    x = mono(x); return np.stack([x * np.cos((p + 1) * np.pi / 4), x * np.sin((p + 1) * np.pi / 4)], 1) * 1.414


def trim(x, s, fade=.05):
    x = x[:int(s * SR)].copy(); k = min(int(fade * SR), len(x)); f = np.linspace(1, 0, k) ** 2; x[-k:] *= f[:, None] if x.ndim == 2 else f
    return x


def add(*xs):
    n = max(len(x) for x in xs); out = np.zeros((n, 2))
    for x in xs: out[:len(x)] += x if x.ndim == 2 else x[:, None]
    return out


def save(name, x, db=0.0, rate=SR, stereo=None):
    """db: its loudest 50 ms against all others of the kit (0 is -14 dB below full scale)."""
    stereo = x.ndim == 2 if stereo is None else stereo
    if not stereo: x = mono(x)
    x = x - x.mean(0); m = x if x.ndim == 1 else np.sqrt((x ** 2).mean(1)); e = np.sqrt(np.convolve(m ** 2, np.ones(2205) / 2205, "same").max())
    x = x / e * 10 ** ((db - 14) / 20); over = np.abs(x).max()
    if over > .97: x = np.where(np.abs(x) > .7, np.sign(x) * (.7 + .27 * np.tanh((np.abs(x) - .7) / .27)), x)
    if rate != SR: x = signal.resample_poly(x, 320, 441, axis=0); x = np.clip(x, -1, 1)
    kit[name] = (rate, stereo, (x * 32767).astype("<i2").tobytes())


def pack(genre):
    index, at = {}, 0
    for name, (rate, stereo, data) in kit.items(): index[name] = dict(rate=rate, at=at, size=len(data), stereo=stereo); at += len(data)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{genre}.pcm").write_bytes(json.dumps(index).encode() + b"\n" + b"".join(d for _, _, d in kit.values()))
    print(genre, len(kit), "sounds,", round(at / 1e6, 1), "MB"); kit.clear()


_jobs = []
def _one(i):
    kit.clear(); _jobs[i](); return dict(kit)


def together(jobs):
    """Does the jobs side by side; what they save comes back into the kit."""
    _jobs[:] = jobs; mine = dict(kit)
    with multiprocessing.get_context("fork").Pool(min(8, os.cpu_count())) as pool: got = pool.map(_one, range(len(jobs)), 1)
    kit.clear(); kit.update(mine)
    for k in got: kit.update(k)


# ---- drums ----

def skin(f0, f1, fast, fall, s):
    t = time(s); return np.sin(2 * np.pi * (f0 * t + (f1 - f0) * (1 - np.exp(-t * fast)) / fast)) * np.exp(-t * fall)


def metal(s, low, fall, partials, seed):
    """A computed cymbal: many partials that fit nothing, and noise, the high ones dying first."""
    r = np.random.default_rng(seed); t = time(s); x = np.zeros(len(t))
    for f in np.exp(r.uniform(np.log(low), np.log(15000), partials)): x += np.sin(2 * np.pi * f * t + r.random() * 6.3) * r.uniform(.3, 1) * np.exp(-t * fall * (.5 + f / 7000))
    hiss = cut(r.normal(size=len(t)), max(low * 1.8, 3500))
    return norm(x) + .5 * norm(hiss) * np.exp(-t * fall * 1.5)


def drums():
    ask = lambda program, notes: recorded(128, program, [(n, v, s - .05, s) for n, v, s in notes])
    power, power2, rooms, plain = ask(16, [(36, 120, .8), (38, 122, .9), (40, 118, .9), (38, 60, .6), (50, 118, 1.2), (47, 118, 1.2), (43, 118, 1.2), (41, 118, 1.3)]), ask(17, [(36, 120, .8), (38, 120, .9)]), ask(8, [(40, 120, .9), (38, 112, .9)]), \
        ask(0, [(42, 120, .5), (42, 70, .5), (44, 110, .5), (46, 118, 1.6), (49, 122, 3.6), (57, 122, 3.6), (51, 118, 2.6), (53, 118, 2.2), (37, 118, .5), (55, 118, 1.8)])
    for i, src in enumerate((power[0], power2[0])):               # two strokes of the same foot
        k = norm(mono(src)); t = time(.45); click = cut(noise(len(t)), 2500, 8000) * np.exp(-t * 260)
        x = add(bell(bell(k, 320, -7, .8), 3800, 9, .9), .45 * skin(52, 120, 45, 11, .45), .10 * click)
        save("kick" + "ab"[i], room(squeeze(np.tanh(1.5 * norm(x)), -12, 3), .16, .30, 5000), 3)
    hard = [(power[1], power[2], .55), (power[2], rooms[0], .8), (power[1], rooms[1], .7)]
    for i, (a, b, k) in enumerate(hard):
        x = add(norm(mono(a)), k * norm(mono(b))); x = shelf(bell(bell(x, 210, 3, 1.2), 520, -5, 1), 4500, 6)
        t = time(.25); x = add(x, .16 * cut(noise(len(t)), 2500, 11000) * np.exp(-t * 16))
        save("snare" + "abc"[i], trim(room(squeeze(np.tanh(1.4 * norm(x)), -14, 3.5, .004), .55, .75, 7000), 1.1, .3), 1)
    for i, src in enumerate((power[3], rooms[1])): save("ghost" + "ab"[i], room(cut(mono(src), 160, 5000), .25, .5), -10)
    save("stick", trim(room(bell(norm(mono(plain[8])), 1700, 4), .5, .8), .9, .3), -6)
    bite = lambda s, k: k * cut(metal(s, 3800, 60, 80, 61), 6000)
    save("hata", pan(add(trim(cut(norm(mono(plain[0])), 700), .16), bite(.07, .5)), .35), -10); save("hatb", pan(add(trim(cut(norm(mono(plain[1])), 900), .15), bite(.05, .4)), .35), -10)
    save("pedal", pan(trim(cut(mono(plain[2]), 700), .14), .35), -13)
    save("half", pan(trim(shelf(cut(mono(plain[3]), 600), 6000, 3), .34, .2), .35), -8); save("open", pan(trim(shelf(cut(mono(plain[3]), 600), 6000, 3), .9, .4), .35), -7)
    for i, (n, p) in enumerate(((4, -.45), (5, .5))): save("crash" + "ab"[i], add(pan(trim(shelf(cut(mono(plain[n]), 350), 7000, 3), 3.0, 1.2), p), .25 * room(cut(mono(plain[n]), 500), .8, 1.2)[:int(3.0 * SR)]), -4)
    save("ride", pan(trim(cut(mono(plain[6]), 500), 1.6, .8), -.4), -11); save("bell", pan(trim(cut(mono(plain[7]), 500), 1.5, .7), -.4), -10); save("splash", pan(trim(cut(mono(plain[9]), 500), 1.3, .6), -.2), -8)
    for name, n, p in (("tomh", 4, -.45), ("tomm", 5, -.05), ("toml", 6, .3), ("floor", 7, .55)):
        x = norm(mono(power[n])); x = bell(bell(x, 450, -6, .8), 3500, 7, .8); save(name, trim(room(pan(np.tanh(1.6 * norm(x)), p), .4, .7), 1.1, .4), 1)
    x = mono(plain[4])[:int(1.9 * SR)]; save("back", room(cut(x, 400), .5, 1.0)[:int(1.9 * SR)][::-1], -7)


# ---- strings through an amplifier ----

CAB = signal.firwin2(1601, [0, 55, 85, 120, 240, 420, 800, 1500, 2400, 3400, 4400, 5200, 6500, 9000, HIGH / 2], [0, .1, .8, 1.15, .95, .62, .72, 1.0, 1.55, 1.75, 1.25, .55, .12, .01, 0], fs=HIGH)
for _d, _g in ((37, -.22), (83, .15), (171, -.10)): CAB[800 + _d:] += _g * CAB[800:-_d]          # reflections in the box


def amp(x, gain, tight=120, mid=6.0, treble=0.0):
    """Preamplifier, tone, power amplifier, loudspeaker. Wants a wave at SR, gives one back."""
    x = signal.resample_poly(norm(x), 2, 1); x = cut(x, tight, 0, 2, HIGH); x = bell(x, 850, mid, .6, HIGH)
    for g, bias, low in ((gain, .22, 9500), (2.6, -.12, 8000)): x = np.tanh(g * x + bias) - np.tanh(bias); x = cut(x, 60, low, 1, HIGH)
    x = bell(x, 480, -3.5, .8, HIGH); x = shelf(x, 2200, treble, HIGH); x = np.tanh(1.3 * x)
    return signal.resample_poly(signal.fftconvolve(x, CAB)[800:800 + len(x)], 1, 2)


def bent(x, cents):
    """The same wave with a pitch that moves: cents is a curve over its length."""
    at = np.cumsum(2 ** (cents / 1200)); at = np.minimum(at - at[0], len(x) - 2); i = at.astype(int); f = at - i
    return x[i] * (1 - f) + x[i + 1] * f


def pick(n, seed, much=1.0):
    r = np.random.default_rng(seed); t = np.arange(n) / SR; return much * cut(r.normal(size=n) * np.exp(-t * 700), 1500, 7000)


def guitars():
    notes = list(range(40, 89)); held = 3.4
    with ThreadPoolExecutor() as ex:
        jobs = [ex.submit(recorded, b, p, [(n, v, h, h + .1) for n in notes]) for b, p, v, h in ((0, 27, 112, held), (0, 28, 118, .8), (0, 25, 112, held), (0, 25, 80, held))]
        clean, muted, steel, soft = [dict(zip(notes, (mono(x) for x in j.result()))) for j in jobs]
    def stack(src, root, shape, seed, spread, length, bright, cents=5.0):
        """Several strings struck one after the other."""
        r = np.random.default_rng(seed); n = int(length * SR); out = np.zeros(n)
        for i, (k, g) in enumerate(shape):
            x = src[root + k][:n]; x = shelf(norm(x), 1100, bright); x = bent(x, np.full(len(x), r.uniform(-cents, cents)) + 9 * np.exp(-np.arange(len(x)) / SR * 28)); x = x + pick(len(x), seed + i, .12)
            at = int(i * spread * r.uniform(.7, 1.3) * SR); out[at:at + len(x)] += (g * r.uniform(.9, 1.1) * x)[:n - at]
        return out
    strong = lambda x: trim(x, 3.2, .7)
    def heavy(root):                                   # higher up only what riffs need
        for k, take in enumerate("ab"):
            s = root * 10 + k
            save(f"pow_{root}{take}", strong(amp(stack(clean, root, ((0, 1), (7, .8), (12, .6)), s, .004, held, 14), 9 + k, 115, 6, 1)), -2, 32000)
            x = stack(muted, root, ((0, 1), (7, .7)), s + 5, .002, .5, 13); t = np.arange(len(x)) / SR
            save(f"mut_{root}{take}", trim(amp(x * np.exp(-t * 9), 10, 95, 5, 1), .42, .12), -2, 32000)
    def chords(root):
        for k, take in enumerate("ab"):
            s = root * 10 + k
            save(f"pow_{root}{take}", strong(amp(stack(clean, root, ((0, 1), (7, .8), (12, .6)), s, .004, held, 14), 9 + k, 115, 6, 1)), -2, 32000)
            save(f"maj_{root}{take}", strong(amp(stack(clean, root, ((0, .9), (7, .7), (12, .7), (16, .5)), s + 1, .007, held, 13, 3), 3.0, 130, 4, 3)), -2, 32000)
            save(f"min_{root}{take}", strong(amp(stack(clean, root, ((0, .9), (7, .7), (12, .7), (15, .5)), s + 2, .007, held, 13, 3), 3.0, 130, 4, 3)), -2, 32000)
            save(f"sus_{root}{take}", strong(amp(stack(clean, root, ((0, .9), (7, .8), (14, .6), (19, .4)), s + 3, .007, held, 13, 3), 3.4, 130, 4, 3)), -2, 32000)
            for v, (g, name) in enumerate(((10, "mut"), (7, "chug"))):
                x = stack(muted, root, ((0, 1), (7, .7)), s + 5 + v, .002, .5, 13); t = np.arange(len(x)) / SR
                save(f"{name}_{root}{take}", trim(amp(x * np.exp(-t * (9 if v == 0 else 16)), g, 95, 5, 1), .42, .12), -2 - 3 * v, 32000)
    def picked(note):                                  # one by one, with a chorus
        x = shelf(norm(squeeze(clean[note], -14, 2.5)), 1500, 7 if note < 60 else 1) + pick(len(clean[note]), note, .05); n = np.arange(len(x)) / SR
        wet = [bent(x, 7 * np.sin(2 * np.pi * .7 * n + p)) for p in (0, 2.2)]
        save(f"clean_{note}", trim(room(np.stack([x + .7 * wet[0], x + .7 * wet[1]], 1), .16, 1.0, 5000), 3.0, .8), -5, 32000)
    def strummed(root):                                # an acoustic guitar
        for name, shape in (("amaj", (0, 7, 12, 16, 19, 24)), ("amin", (0, 7, 12, 15, 19, 24))):
            for src, take, sp in ((steel, "a", .011), (soft, "b", .006)):
                x = stack(src, root, [(k, .8) for k in (shape if take == "a" else shape[2:])], root, sp, held, 6, 2); save(f"{name}_{root}{take}", trim(room(shelf(cut(bell(x, 220, -4), 90), 5000, 4), .12, .6), 2.8 if take == "a" else 1.2, .7), -4 if take == "a" else -8, 32000)
    def solo(note):                                    # sings: long, with vibrato, or bent up to the note
        x = clean[note]; x = shelf(norm(squeeze(x, -26, 9, .002, .3)), 1300, 8 if note < 64 else 0); n = np.arange(len(x)) / SR
        shake = np.clip((n - .28) / .35, 0, 1) * 26 * np.sin(2 * np.pi * 5.6 * (n - .28)); down = clean[max(note - 2, 40)]; d = shelf(norm(squeeze(down, -26, 9, .002, .3)), 1300, 8 if note < 64 else 0)
        for name, src, curve in (("lead", x, shake + 14 * np.exp(-n * 30)), ("bend", d, 200 * (1 / (1 + np.exp(-(n - .085) * 55))) + shake)):
            y = bent(src + pick(len(src), note, .10), curve); y = amp(y, 16, 220, 7, 0); y = cut(y, 180, 6500, 1); save(f"{name}_{note}", trim(y, 2.8, .5), -3, 32000)
    together([lambda n=n: chords(n) for n in range(40, 52, 2)] + [lambda n=n: heavy(n) for n in range(52, 60, 2)] + [lambda n=n: strummed(n) for n in range(40, 52, 2)] + [lambda n=n: picked(n) for n in range(40, 85, 3)] + [lambda n=n: solo(n) for n in range(52, 89, 3)])


def basses():
    notes = list(range(28, 53, 3))
    with ThreadPoolExecutor() as ex: a, b = [j.result() for j in [ex.submit(recorded, 0, p, [(n, 118, 2.6, 2.7) for n in notes]) for p in (34, 33)]]
    for n, x, y in zip(notes, a, b):
        x, y = mono(x), mono(y); m = min(len(x), len(y)); clean = norm(squeeze(norm(x[:m]) + .6 * norm(y[:m]), -15, 4, .006, .15)); dirt = cut(amp(clean, 5, 180, 5, 2), 500)
        save(f"bass_{n}", trim(bell(cut(clean, 32, 2800), 750, 3) + .30 * norm(dirt) + pick(m, n, .03), 2.4, .4), 0, 32000)
        save(f"finger_{n}", trim(cut(norm(squeeze(norm(y), -15, 3)), 32, 2200), 2.4, .4), 0, 32000)


def keys(names):
    jobs = {"piano": (0, 0, range(40, 89, 4), 112, 3.2), "organ": (0, 18, range(40, 89, 4), 100, 3.8), "strings": (0, 48, range(40, 89, 4), 112, 4.2), "choir": (0, 52, range(48, 85, 4), 110, 4.2), "tines": (0, 4, range(44, 89, 4), 110, 3.0)}
    with ThreadPoolExecutor() as ex: got = {k: ex.submit(recorded, jobs[k][0], jobs[k][1], [(n, jobs[k][3], jobs[k][4], jobs[k][4] + .1) for n in jobs[k][2]]) for k in names}
    for k in names:
        for n, x in zip(jobs[k][2], got[k].result()):
            t = np.arange(len(x)) / SR
            if k == "piano": x = trim(room(shelf(bell(squeeze(norm(x), -14, 2.5), 350, -3), 3500, 6), .14, .9), 3.0, .8); db = -4
            elif k == "organ":
                m = norm(mono(x)); m = np.tanh(1.6 * (m + pick(len(m), n, .04))); s = 2 * np.pi * 6.3 * np.maximum(t - .3, 0)
                x = trim(room(np.stack([bent(m, 9 * np.sin(s)) * (1 + .16 * np.sin(s)), bent(m, -9 * np.sin(s)) * (1 - .16 * np.sin(s))], 1), .14, .9), 3.6, .4); db = -6
            elif k == "tines": m = norm(mono(x)); s = 2 * np.pi * 4.2 * t; x = trim(room(np.stack([m * (1 + .3 * np.sin(s)), m * (1 - .3 * np.sin(s))], 1), .2, 1.2), 2.8, .8); db = -5
            else: x = trim(room(shelf(cut(norm(x), 130), 3000, 3), .35, 1.6, 6000), 4.2, .6) * np.minimum(t[:, None][:int(4.2 * SR)] / .09, 1); db = -7
            save(f"{k}_{n}", x, db, 32000)


# ---- the machines ----

def saw(f, n, bright, voices=1, wide=0.0, seed=1):
    """Saw waves without mirrored tones, detuned and spread from left to right; bright(h * f, t) is the loudness of a partial over time."""
    r = np.random.default_rng(seed); t = np.arange(n) / SR; out = np.zeros((n, 2)); many = min(int(15000 / f), 80)
    for v in range(voices):
        p = 2 * v / (voices - 1) - 1 if voices > 1 else 0; g = f * 2 ** (wide * p * abs(p) ** .3 / 1200); ph = r.random() * 6.28 if voices > 1 else 0; x = np.zeros(n)
        for h in range(1, many + 1): x += np.sin(2 * np.pi * h * g * t + ph * h) / h * bright(h * g, t)
        side = p * (1 if v % 2 else -1); out += x[:, None] * (1 - .25 * abs(p)) * np.array([np.cos((side + 1) * np.pi / 4), np.sin((side + 1) * np.pi / 4)])
    return out


def sweep(low, high, fast, peak=0.0, steep=4, rise=0.0):
    """A low-pass filter that closes after the start of a note (and opens before, in `rise` seconds), with a peak at its edge."""
    def level(f, t):
        edge = low + (high - low) * np.exp(-t * fast) * (np.minimum(t / rise, 1) if rise else 1); q = f / edge
        return 1 / np.sqrt((1 - q ** 2) ** 2 + (q / (1 + peak)) ** 2) * (1 / np.sqrt(1 + (q / 1.6) ** (2 * steep)))
    return level


def machines():
    tr = recorded(128, 25, [(42, 118, .2, .3), (46, 118, .7, .8), (39, 118, .5, .6), (38, 118, .4, .5), (70, 118, .2, .3), (51, 118, .8, .9), (56, 110, .3, .4), (37, 118, .3, .4)])
    hand = recorded(128, 0, [(62, 118, .4, .5), (63, 118, .6, .7), (64, 118, .6, .8), (49, 120, 3.4, 3.5), (69, 110, .3, .4), (54, 118, .4, .5)])
    t = time(.5); body = skin(49, 260, 60, 7.5, .5) + .30 * skin(98, 480, 80, 30, .5); click = cut(noise(len(t)), 2500, 9000) * np.exp(-t * 320)
    save("kick", cut(np.tanh(2.2 * body + .25 * click), 28), 3); save("soft", cut(np.tanh(1.3 * skin(48, 130, 45, 9, .45)), 28, 1400), 1)
    x = np.tanh(5 * skin(50, 330, 60, 6, .42) + .5 * click[:len(time(.42))]); x = bell(np.tanh(2 * cut(x, 0, 6000)), 220, -4); save("hard", trim(room(cut(x, 30), .12, .25), .5, .15), 3)
    c = norm(mono(tr[2])); z = time(.3); e = sum(np.where(z >= d, np.exp(-np.maximum(z - d, 0) * k), 0) for d, k in ((0, 170), (.011, 170), (.022, 150), (.033, 24)))
    for i, seed in enumerate((3, 4)): save("clap" + "ab"[i], trim(room(add(c, .8 * norm(cut(np.random.default_rng(seed).normal(size=len(z)), 900, 7500) * e)), .5, 1.1, 7000), 1.0, .4), -3)
    save("snare", trim(room(squeeze(norm(mono(tr[3])) + .4 * norm(cut(noise(len(tr[3])), 1800, 11000) * np.exp(-np.arange(len(tr[3])) / SR * 24)), -12, 3), .35, .6), .9, .3), -2)
    save("hata", pan(trim(add(norm(mono(tr[0])), .4 * cut(metal(.08, 3600, 50, 70, 51), 7000)), .10), .15), -10); save("hatb", pan(trim(add(.8 * norm(mono(tr[0])), .5 * cut(metal(.07, 4200, 60, 70, 52), 7500)), .08), .15), -10)
    save("open", pan(trim(add(norm(mono(tr[1])), .35 * cut(metal(.4, 3000, 9, 90, 53), 6000)), .32, .15), .15), -7); save("ride", pan(trim(add(.7 * norm(mono(tr[5])), .5 * cut(metal(.6, 2700, 5, 130, 54), 4000)), .5, .25), -.25), -10)
    save("shake", pan(trim(norm(mono(tr[4])), .12), -.35), -11); save("cow", pan(room(norm(mono(tr[6])), .3, .6), .3), -9); save("rim", trim(room(norm(mono(tr[7])), .45, .9), .7, .3), -7)
    for i, p in enumerate((-.4, .3, .45)): save(f"conga{'abc'[i]}", trim(room(pan(norm(mono(hand[i])), p), .3, .7), .8, .3), -5)
    save("crash", room(shelf(cut(mono(hand[3]), 400), 6000, 3), .5, 1.8)[:int(3.4 * SR)], -4); save("back", room(cut(mono(hand[3])[:int(1.9 * SR)], 400), .5, 1.2)[:int(1.9 * SR)][::-1], -7)
    n = int(5.4 * SR); u = np.arange(n) / n; z = noise(n); rise = sum(cut(z, f, f * 2) * np.exp(-((u * 3.6 - k) / .8) ** 2) for k, f in enumerate((400, 900, 2000, 4200, 7000)))
    tone = np.sin(2 * np.pi * np.cumsum(110 * 2 ** (2 * u)) / SR); save("rise", room(norm(rise) * (.1 + .9 * u ** 1.6) + .10 * tone * u ** 2, .3, 1.0)[:n], -4)
    t = time(2.6); boom = np.sin(2 * np.pi * np.cumsum(34 + 60 * np.exp(-t * 5)) / SR) * np.exp(-t * 2.0); save("impact", add(np.tanh(1.8 * boom), .4 * room(cut(noise(int(.3 * SR)), 200, 5000) * np.exp(-time(.3) * 22), 1.0, 2.0)[:len(t)]), 0)
    save("fall", room(cut(noise(len(t)), 600, 9000) * np.exp(-t * 2.2), .4, 1.2)[:int(2.4 * SR)], -9)


def synths():
    def low(note):
        f = hz(note); t = time(.6); sub = np.sin(2 * np.pi * f * t); x = sub + .55 * mono(saw(f, len(t), sweep(140, 1100, 16, .8), 2, 9)); save(f"bass_{note}", trim(np.tanh(1.8 * x) * np.exp(-t * 1.8), .55, .06), 0, 32000)
        t = time(2.6); x = mono(saw(f, len(t), sweep(420, 900, 2, .3), 3, 22, 3)); save(f"reese_{note}", trim(cut(np.tanh(1.5 * norm(x)), 30) + .5 * np.sin(2 * np.pi * f * t), 2.6, .3), 0, 32000)
        t = time(.8); x = cut(np.tanh(3.5 * (np.sin(2 * np.pi * f * t) + .35 * norm(cut(np.random.default_rng(note).normal(size=len(t)), 40, 170)))), 0, 240); save(f"rumble_{note}", trim(x * np.minimum(t / .06, 1) * np.exp(-t * 2.6), .75, .15), 0, 32000)
    def acid(note):
        t = time(.5); f = hz(note)
        for name, hi, pk in (("acid", 1900, 7), ("squelch", 5200, 11)): x = mono(saw(f, len(t), sweep(230, hi, 13, pk, 5))); save(f"{name}_{note}", trim(room(np.tanh(2.6 * norm(x)) * np.exp(-t * 2.6), .10, .5), .45, .06), -4, 32000)
    def chord(note):
        f = hz(note)
        t = time(.9); x = saw(f, len(t), sweep(420, 5200, 8, 1.4), 4, 16, note); save(f"stab_{note}", trim(room(np.tanh(1.2 * norm(shelf(x, 2000, 5))) * np.exp(-t * 4.2)[:, None], .30, 1.4), 1.5, .5), -5, 32000)
        t = time(4.0); x = saw(f, len(t), lambda g, u: 1 / (1 + (g / (950 + 450 * np.sin(2 * np.pi * .23 * u + note))) ** 3), 5, 13, note); save(f"pad_{note}", room(norm(x) * np.minimum(t / .22, 1)[:, None], .35, 1.8)[:int(4.0 * SR)] * np.minimum((4.0 - t) / .6, 1)[:, None], -6, 32000)
    def plucked(note):
        f = hz(note)
        t = time(.9); x = saw(f, len(t), sweep(480, 6800, 15, 1.4), 3, 10, note); save(f"pluck_{note}", trim(room(norm(shelf(x, 2500, 5)) * np.exp(-t * 5)[:, None], .30, 1.2), 1.4, .5), -4, 32000)
    def tune(note):
        f = hz(note)
        t = time(2.4); shake = 1; x = saw(f, len(t), sweep(2600, 9500, 2.5, .2), 7, 19, note) + .35 * saw(f / 2, len(t), sweep(1800, 5000, 3), 3, 9, note); save(f"super_{note}", trim(room(norm(shelf(x, 2500, 6)) * np.minimum(t / .004, 1)[:, None], .22, 1.3), 2.4, .25), -4, 32000)
        plucked(note)
        t = time(1.6); x = np.sin(2 * np.pi * f * t + 2.6 * np.exp(-t * 4.5) * np.sin(2 * np.pi * 3.5 * f * t)) + .3 * np.sin(4 * np.pi * f * t + np.exp(-t * 9) * np.sin(2 * np.pi * 7 * f * t)) * np.exp(-t * 6); save(f"glass_{note}", trim(room(x * np.minimum(t / .002, 1) * np.exp(-t * 2.8), .35, 1.6), 2.0, .7), -5, 32000)
        t = time(2.2); sq = lambda g, u: sweep(1500, 4200, 5, .8)(g, u); s = np.cumsum(f * 2 ** (np.clip((t - .25) / .3, 0, 1) * 18 / 1200 * np.sin(2 * np.pi * 5.2 * t))) / SR * 2 * np.pi; x = sum(np.sin(h * s) / h * sq(h * f, t) for h in range(1, min(int(13000 / f), 40), 2)); save(f"square_{note}", trim(room(x * np.minimum(t / .003, 1), .22, 1.0), 2.1, .25), -4, 32000)
    together([lambda n=n: low(n) for n in range(28, 50, 3)] + [lambda n=n: acid(n) for n in range(40, 80, 3)] + [lambda n=n: chord(n) for n in range(48, 85, 3)] + [lambda n=n: plucked(n) for n in range(39, 57, 3)] + [lambda n=n: tune(n) for n in range(57, 91, 3)])


# ---- the other channels: only what the two big kits do not have ----

def neon():
    """The eighties: a snare in a big room that is shut at once, electric toms, warm synthesizers."""
    tr = recorded(128, 25, [(38, 118, .4, .5)]); t = time(.5); body = norm(skin(178, 330, 70, 13, .5)) + .8 * norm(cut(noise(len(t)), 1200, 9000) * np.exp(-t * 14))
    big = room(squeeze(add(norm(mono(tr[0])), .8 * norm(body)), -14, 4), 1.4, 2.2, 7500)[:int(.42 * SR)]; big *= (np.arange(len(big)) < .30 * SR)[:, None] * 1.0 + (np.arange(len(big)) >= .30 * SR)[:, None] * np.exp(-(np.arange(len(big)) / SR - .30) * 60)[:, None]
    save("gate", squeeze(big, -10, 4), 1)
    for name, f, p in (("etomh", 210, -.4), ("etomm", 150, 0), ("etoml", 100, .4)): x = skin(f, f * 2.6, 22, 7, .6) + .16 * cut(noise(int(.6 * SR)), 800, 5000) * np.exp(-time(.6) * 30); save(name, trim(room(pan(np.tanh(1.6 * norm(x)), p), .4, .9), .9, .3), 0)
    def voices(note):
        f = hz(note)
        if note <= 52: t = time(.9); x = mono(saw(f, len(t), sweep(300, 2600, 9, 1.0), 2, 12, note)) + .7 * np.sin(2 * np.pi * f * t); save(f"sbass_{note}", trim(np.tanh(1.9 * norm(x)) * np.exp(-t * 1.2), .85, .08), 0, 32000)
        if note >= 45: t = time(3.4); x = saw(f, len(t), sweep(900, 3600, 1.2, .5, 3, .07), 5, 12, note); save(f"brass_{note}", trim(room(norm(shelf(x, 2000, 3)) * np.minimum(t / .03, 1)[:, None], .3, 1.6), 3.4, .5), -5, 32000)
        if note >= 57:
            t = time(2.6); s = 2 * np.pi * np.cumsum(f * 2 ** ((np.clip((t - .3) / .4, 0, 1) * 22 * np.sin(2 * np.pi * 5 * t) - 60 * np.exp(-t * 22)) / 1200)) / SR; x = sum((np.sin(h * s) + .8 * np.sin(h * s * 1.004 + h)) / h * sweep(2000, 6500, 2.2, .7)(h * f, t) for h in range(1, min(int(13000 / f), 50)))
            save(f"hero_{note}", trim(room(np.tanh(1.5 * norm(x)) * np.minimum(t / .006, 1), .28, 1.5), 2.6, .25), -4, 32000)
    together([lambda n=n: voices(n) for n in range(28, 91, 3)])


def breaks():
    """Drum and bass: short dry drums that can be played very fast, and a bass that growls."""
    a, b, c = recorded(128, 16, [(36, 122, .5, .6), (38, 122, .5, .6)]), recorded(128, 8, [(40, 124, .5, .6), (38, 60, .4, .5)]), recorded(128, 0, [(42, 118, .3, .4), (51, 116, 1.0, 1.1), (46, 116, .5, .6)])
    k = squeeze(norm(mono(a[0])) + .7 * norm(np.pad(skin(58, 190, 60, 16, .3), (0, max(len(a[0]) - int(.3 * SR), 0)))[:len(a[0])]), -10, 4); save("bkick", trim(shelf(k, 3000, 5), .26, .08), 2)
    x = add(norm(mono(a[1])), .9 * norm(mono(b[0]))); t = np.arange(len(x)) / SR; x = add(x, .5 * skin(205, 300, 90, 22, .3)); x = np.tanh(2.2 * norm(shelf(bell(bell(x, 200, 4), 500, -5), 4000, 7)))
    save("bsnare", trim(room(squeeze(x, -10, 4), .16, .35), .30, .12), 1); save("bghost", trim(cut(mono(b[1]), 250), .16, .06), -11)
    save("bhat", pan(trim(shelf(cut(mono(c[0]), 900), 7000, 4), .09, .04), .25), -10); save("bride", pan(trim(cut(mono(c[1]), 700), .8, .4), -.3), -12); save("bopen", pan(trim(shelf(cut(mono(c[2]), 800), 7000, 3), .22, .1), .25), -8)
    def growl(note):
        f = hz(note); t = time(1.8); move = 500 + 900 * np.abs(np.sin(2 * np.pi * 1.45 * t)) ; x = mono(saw(f, len(t), lambda g, u: np.exp(-((np.log(g) - np.log(move)) / .5) ** 2) + .25 / (1 + (g / 300) ** 2), 3, 28, 4)); x = np.tanh(4 * norm(x)); x = cut(x, 110, 4500)
        save(f"growl_{note}", trim(.8 * norm(x) + .9 * np.sin(2 * np.pi * f * t), 1.8, .1), 0, 32000)
        t = time(1.4); save(f"deep_{note}", trim(np.tanh(1.7 * (np.sin(2 * np.pi * f * t) + .25 * np.sin(4 * np.pi * f * t))) * np.minimum(t / .004, 1), 1.4, .1), 0, 32000)
    together([lambda n=n: growl(n) for n in range(28, 50, 3)])


def soul():
    """Funk: slapped bass, a clavinet, chopped guitar, horns and a saxophone."""
    want = {"slap": (36, range(28, 56, 3), 120, .9), "clav": (7, range(43, 80, 3), 112, .7), "horn": (61, range(48, 86, 3), 118, 2.6), "sax": (66, range(48, 82, 3), 116, 2.6), "gtr": (28, range(52, 84, 3), 118, .4)}
    with ThreadPoolExecutor() as ex: got = {k: ex.submit(recorded, 0, p, [(n, v, h, h + .2) for n in notes]) for k, (p, notes, v, h) in want.items()}
    for k, (p, notes, v, h) in want.items():
        for n, x in zip(notes, got[k].result()):
            if k == "slap": x = trim(cut(norm(squeeze(shelf(norm(mono(x)), 1800, 5), -12, 4, .004, .12)), 35, 5500), .9, .1); db = 0
            elif k == "clav": m = norm(mono(x)); t = np.arange(len(m)) / SR; wah = bell(m, 1100, 9, 1.4); x = trim(room(np.tanh(1.8 * norm(wah)), .10, .4), .8, .15); db = -5
            elif k == "horn": x = trim(room(shelf(norm(squeeze(x, -14, 2.5)), 2500, 4), .18, .8), 2.6, .3); db = -4
            elif k == "sax": x = trim(room(shelf(norm(squeeze(mono(x), -14, 3)), 2500, 3), .22, 1.1), 2.6, .3); db = -4
            else: m = norm(mono(x)); x = trim(room(shelf(bell(m, 1800, 5), 3000, 4), .08, .3), .35, .12); db = -5
            save(f"{k}_{n}", x, db, 32000)
    t = recorded(128, 0, [(54, 116, .3, .4)]); save("tamb", pan(trim(cut(mono(t[0]), 1500), .25, .1), -.4), -10)


if __name__ == "__main__":
    if not os.path.exists(FONT): sys.exit(__doc__)
    want = sys.argv[3:4] or ["rock", "techno", "synthwave", "drumbass", "funk"]
    if "rock" in want: drums(); guitars(); basses(); keys(("piano", "organ", "strings")); pack("rock")
    if "techno" in want: machines(); synths(); keys(("piano", "strings", "choir", "tines")); pack("techno")
    if "synthwave" in want: neon(); pack("synthwave")
    if "drumbass" in want: breaks(); pack("drumbass")
    if "funk" in want: soul(); pack("funk")

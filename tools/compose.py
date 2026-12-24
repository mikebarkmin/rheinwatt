"""Writes the music: python3 tools/compose.py [rock|techno|synthwave|drumbass|funk]   ->  music/*.notes  (needs numpy)
The songs are in tools/songs_*.py, with the radio station that plays them; here are the bands that know how to play them.

A song has a key ("Em", "D", "A dorian"), a form of eight parts (V verse, C chorus, B bridge, S solo) of eight bars each, and
  V C B      its chords, | between bars, two chords in a bar with a space. Four bars are played twice
  v c b      its tunes, as "degree of the scale:sixteenths" (0 is the note `tune`, 7 an octave higher, r a rest)
  arp        how chords are picked: digits walk up the chord
  strum hard how chords are struck, a sign for each sixteenth: X strong, x light, m damped, - rings on, . stops
  riff       halftones above the key note, "3:2" rings for two sixteenths, "m" is damped, "." a rest; the bass plays along
  bass       r root, o octave, f fifth, t third, a the way to the next chord, - rings on, . stops
Each part is written for five efforts: calm, rolling, pushing, all out, and all out for slow legs (where a beat is a leg, not a turn).

A .notes file is a line of JSON and then deflated notes of 8 bytes: when (1/3840 bar), how long (0: until it fades), instrument, MIDI note,
loudness in half decibels, line (a new note on a line ends the last one). See scripts/music.gd."""
import importlib, json, struct, sys, zlib
from pathlib import Path
import numpy as np

STEP, BAR = 240, 3840
ROOT = Path(__file__).resolve().parent.parent
LEVELS = ROOT / "tools/song_levels.json"        # dB more or less for a song, measured, so that all are equally loud
MODES = {"": (0, 2, 4, 5, 7, 9, 11), "m": (0, 2, 3, 5, 7, 8, 10), "dorian": (0, 2, 3, 5, 7, 9, 10), "mixolydian": (0, 2, 4, 5, 7, 9, 10), "phrygian": (0, 1, 3, 5, 7, 8, 10)}
SHAPES = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "sus4": (0, 5, 7), "sus2": (0, 2, 7), "5": (0, 7), "add9": (0, 4, 7, 14), "m9": (0, 3, 7, 10, 14)}
LOUD = {"X": 0, "x": -4, "o": -11, "M": 0, "m": -4, "u": -8}
ACCENT = [0, -5, -3, -5, -1.5, -5, -3, -4.5, -.7, -5, -3, -5, -1.5, -5, -3, -4]


def pitch(name):
    n = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[name[0]]
    return (n + name.count("#") - name[1:].count("b")) % 12


def chord(text):
    text, _, low = text.partition("/"); k = 2 if text[1:2] in ("#", "b") else 1; r = pitch(text[:k])
    return dict(root=r, kind=text[k:], notes=[(r + s) % 12 for s in SHAPES[text[k:]]], low=pitch(low) if low else r)


def chords(text):
    """-> a chord for each of the 128 sixteenths"""
    out = []
    for bar in text.split("|"):
        c = bar.split(); assert len(c) in (1, 2, 4), bar
        for x in c: out += [chord(x)] * (16 // len(c))
    while len(out) < 128: out += out[:]
    return out[:128]


def tune(text):
    """-> (sixteenth, degree, how many)"""
    out, at = [], 0
    for i, bar in enumerate(text.split("|")):
        for n in bar.split():
            d, _, k = n.partition(":")
            if d != "r": out.append((at, int(d), int(k)))
            at += int(k)
        assert at == 16 * (i + 1), (i + 1, bar, at)
    assert at in (32, 64, 128), at
    whole = at
    while at < 128: out += [(s + at, d, k) for s, d, k in out if s + at < 128 and s < whole]; at += whole
    return sorted(set(out))


class Song:
    def __init__(self, spec, band):
        groove = spec.get("groove", {}); self.s = spec; self.band = dict(band, **(band["grooves"][groove] if isinstance(groove, str) else groove)) if isinstance(band, dict) else band; key = spec["key"].split(); k = key[0]; minor = k.endswith("m"); self.key = pitch(k.rstrip("m"))
        self.scale = MODES[key[1] if len(key) > 1 else "m" if minor else ""]; self.swing = spec.get("swing", 0.0)
        self.chords = {p: chords(spec[p]) for p in "VCB"}; self.chords["S"] = self.chords[spec.get("solo_over", "B" if "B" not in spec["form"] else "C" if spec.get("solo_c") else "V")]
        self.rng = np.random.default_rng(sum(map(ord, spec["name"]))); self.notes = []
        if isinstance(band, dict): self.s = dict(dict(voice=band["roles"]["voice"], soft=band["roles"]["soft"], chords=band["roles"]["chop"], low=40 + (self.key - 40) % 12), **spec)

    def note(self, degree): return self.s["tune"] + self.scale[degree % 7] + 12 * (degree // 7)

    # one note: sixteenth from the start of the part (may be broken), what, MIDI note, dB, sixteenths long, line, milliseconds early or late
    def put(self, at, what, note=0, db=0.0, long=0.0, line="", late=0.0, loose=1.0):
        whole = int(at); at += self.swing * .5 * (whole % 2 if self.s.get("swing16") else 0)
        if self.swing and not self.s.get("swing16") and whole % 4 in (2, 3): at += self.swing * (2 if whole % 4 == 2 else 1)      # the second eighth of a beat comes late
        t = at * STEP + (late + self.rng.normal() * 3.2 * loose) * 1.42; end = (long * STEP) if long else 0
        self.notes.append((max(t, 0.0), end, what, int(note), db + self.rng.normal() * .7 * loose, line))

    def next_root(self, ch, at):
        for k in range(at + 1, 128):
            if ch[k] is not ch[at] and ch[k]["low"] != ch[at]["low"]: return ch[k]["low"]
        return ch[at]["low"]


def near(pcs, low, high, before, count):
    """Notes of a chord between low and high that move as little as possible from the ones before."""
    pool = [n for n in range(low, high + 1) if n % 12 in pcs]; best, cost = None, 1e9
    for i in range(len(pool) - count + 1):
        v = pool[i:i + count]; c = sum(min(abs(n - b) for b in before) for n in v) + sum(min(abs(n - b) for n in v) for b in before) if before else abs(np.mean(v) - (low + high) / 2)
        if len({n % 12 for n in v}) < min(count, len(pcs)): c += 6
        if c < cost: best, cost = v, c
    return best


def runs(pattern):
    """-> (sixteenth, sign, how long it rings)"""
    for i, c in enumerate(pattern):
        if c in "-. ": continue
        k = i + 1
        while k < len(pattern) and pattern[k] == "-": k += 1
        yield i, c, k - i


# ---- the rock band ----

def pat(k="", s="", h="", o="", r="", **more): return {"kick": k, "snare": s, "hat": h, "half": o, "ride": r, **more}


GROOVES = {   # for each: rolling a and b, pushing a and b
    "straight": (("X-----x-X-------", "x---x-x-X-----x-"), ("X-----x-X-x-----", "X--x--x-X-x---x-"), "----X-------X---", "X-x-X-x-X-x-X-x-"),
    "funk": (("X--x------x--x--", "X--x---x--x-----"), ("X--x--x---x--x--", "X-xx---x--x--x--"), "----X--o-o--X--o", "XoxoXoxoXoxoXoxo"),
    "half": (("X-------------x-", "X-----x---------"), ("X-----x-----x---", "X--x--x-----x-x-"), "--------X-------", "X---x---X---x---"),
    "shuffle": (("X-----x-X-----x-", "X---x-x-X-----x-"), ("X-x---x-X-x---x-", "X-x---x-X-x-x-x-"), "----X-------X---", "X-x-X-x-X-x-X-x-"),
    "gallop": (("X-xxX-xxX-xxX-xx", "X-xxX-xxX-xxX-x-"), ("X-xxX-xxX-xxX-xx", "X-xxX-xxX-xxX-xx"), "----X-------X---", "X---X---X---X---"),
    "punk": (("X-----x-X-x-----", "X-----x-X-x---x-"), ("X-x---x-X-x---x-", "X-x---x-X-x-x-x-"), "----X-------X---", "X-X-X-X-X-X-X-X-"),
    "blues": (("X--x------x-----", "X--x---x--x-----"), ("X--x--x---x--x--", "X--x--x---x--xx-"), "----X--o----X--o", "X-x-X-x-X-x-X-x-"),
    "toms": (("X-------X-------", "X-------X-----x-"), ("X---X---X---X---", "X---X---X---X-x-"), "----x-------X---", "X---X---X---X---"),
    "heavy": (("X-x---x-X-------", "X-x---x-X--x----"), ("X-xx--x-X-xx--x-", "X-xx--x-X--x-xx-"), "----X-------X---", "X---X---X---X---"),
}
FILLS = [dict(snare="----X-xx", kick="X-------"), dict(tomh="XX------", tomm="--XX----", toml="----XX--", floor="------XX", kick="X---X---"), dict(snare="X--X--X-", floor="-xx-xx-X", kick="X--X--X-"),
         dict(snare="x-x-xxXX", kick="X---X---"), dict(snare="X-------", tomh="--X-x---", tomm="---X----", toml="-----X--", floor="------XX", kick="X-------"), dict(snare="XX-XX-X-", kick="--X--X-X", crasha="------X-"),
         dict(tomm="X-x-X---", floor="----X-XX", snare="-x-x-x--", kick="X---X---"), dict(snare="xxxxxxXX", floor="----X-X-", kick="X-X-X-X-")]
SMALL = [dict(snare="--oX"), dict(half="--X-", snare="---x"), dict(tomm="--X-", floor="---X"), dict(snare="-x-X"), {}]


def drum(self, bar, step, name, sign, extra=0.0):
    b = 16 * bar + step; late = {"snare": 5, "hat": -2, "stick": 4}.get(name, 0); r = self.rng
    if name == "kick" and self.s["drums"] == "gallop" and sign == "x": extra -= 4
    if name == "snare" and sign == "o": return self.put(b, "ghost" + "ab"[r.integers(2)], 0, -1 + extra, late=late)
    pick = {"kick": "kick" + "ab"[r.integers(2)], "snare": "snare" + "abc"[r.integers(3)], "hat": "hat" + "ab"[r.integers(2)]}.get(name, name)
    self.put(b, pick, 0, LOUD[sign] * (.7 if name in ("kick", "snare") else 1) + extra + (ACCENT[step] * .5 if name in ("hat", "half", "ride", "open") else 0), late=late, loose=.8)


def rock_drums(self, part, level, count, last):
    s = self.s; g = GROOVES[s["drums"]]; chorus = part == "C"; r = self.rng
    for bar in range(8):
        big, small = bar == 7, bar == 3 and level > 0; stop = 8 if big and level > 0 else 12 if small else 16
        hit = lambda n, p, e=0.0: [drum(self, bar, i, n, c, e) for i, c in enumerate(p) if c in "Xxo" and i < stop]
        if level == 0:
            if part != "V" or count: hit("kick", "x---------x-----" if bar % 2 else "x---------------", -5); hit("stick", "--------x-------", -3)
            hit("ride" if chorus else "pedal", "x-o-x-o-x-o-x-o-" if chorus else "----x-------x---", -4)
            if bar == 7: [drum(self, bar, i, "half", "o") for i in (14,)]
            continue
        if bar == 0: drum(self, 0, 0, "crasha" if not chorus or count % 2 == 0 else "crashb", "X", -3 if level == 1 else 0)
        elif bar == 4 and level > 1 and part in "CS": drum(self, 4, 0, "crashb", "x")
        if level == 4 or level < 3:
            a = g[0 if level == 1 else 1][bar % 2]; back = g[2]
            if part == "B" and s["drums"] != "half": back = "--------X-------"; a = "X-----x---x-----" if bar % 2 else "X-----x---------"
            hit("kick", a, -1.5 if level == 1 else 0)
            if s["drums"] == "toms" and part in "VB": hit("floor", "X-x---x-X-x---x-", -4 if level == 1 else -1); hit("tomm", "----x-------x-x-", -5); hit("snare", back, -5)
            elif level == 1 and part == "V" and count == 0 and s["drums"] in ("half", "funk", "shuffle"): hit("stick", back.replace("o", "-"), 1)
            else: hit("snare", back, -2 if level == 1 else 0)
            if part == "V": hit("hat", g[3], -2 if level == 1 else 0)
            elif part == "B" or part == "S" and count % 2 == 0: hit("ride", "X-x-X-x-X-x-X-x-", 0); hit("pedal", "----X-------X---", -3)
            else: hit("half" if level == 1 else "open", "X---X---X---X---", -3 if level == 1 else -2); hit("hat", "--x---x---x---x-", -3)
            if level == 4: hit("kick", "--------x-x---x-", -2)
        else:                                     # twice as fast: the snare on every other leg
            kick = ("X---XX--X---XX--", "X---XX--X--XXX--") if s["drums"] != "gallop" else ("X-xxX-xxX-xxX-xx",) * 2; hit("kick", kick[bar % 2]); hit("snare", "--X---X---X---X-", -1)
            if part == "V" or part == "S" and count == 0: hit("hat", "XxXxXxXxXxXxXxXx", 0)
            elif part == "B": hit("ride", "X-X-X-X-X-X-X-X-", 1); hit("bell", "X---X---X---X---", -3)
            else: hit("open", "X-X-X-X-X-X-X-X-", -2)
        if small:
            for n, p in SMALL[(r.integers(5) + level) % 5].items(): [drum(self, bar, 12 + i, n, c, -3 if level == 1 else -1) for i, c in enumerate(p) if c in "Xxo"]
            drum(self, bar, 12, "kick", "x", -2)
            if not chorus: drum(self, bar, 12, "snare", "X", -3)
        if big:
            f = FILLS[int(r.integers(8))] if level > 1 else FILLS[(0, 3, 4)[int(r.integers(3))]]
            for n, p in f.items(): [drum(self, bar, 8 + i, n, c, -3 if level == 1 else 0) for i, c in enumerate(p) if c in "Xxo"]
            drum(self, bar, 8, "hat", "X", -3)
            if last or level > 1: self.put(16 * bar + 5, "back", 0, -6 if level == 1 else -3, 11, loose=0)


def bass_line(self, ch, pattern, what, db, line="bass", low=28):
    root = lambda pc: low + (pc - low) % 12
    for bar in range(8):
        for i, c, k in runs(pattern[16 * bar % len(pattern):][:16]):
            at = 16 * bar + i; h = ch[at]; n = root(h["low"])
            if c == "a": nx = root(self.next_root(ch, at)); n = nx + (2 if n > nx else -2 if n < nx else 0); n = min((x for x in (n - 1, n, n + 1) if (x - self.key) % 12 in self.scale), key=lambda x: abs(x - n))
            else: n += {"r": 0, "o": 12, "f": 7, "t": (h["notes"][1] - h["root"]) % 12, "s": 10}[c]
            self.put(at, what, n, db + ACCENT[i] * .4, k * .94, line, late=2)


def bass_riff(self, riff, what, db):
    base = 28 + (self.key - 28) % 12
    for at, off, k, damped in riff: self.put(at, what, base + off if base + off >= 27 else base + off + 12, db + ACCENT[at % 16] * .4, k * (.55 if damped else .94), "bass", late=2)


def riff_of(text):
    out, at = [], 0
    for b, bar in enumerate(text.split("|")):
        for n in bar.split():
            n, _, k = n.partition(":"); k = int(k or 1); damped = n[0] == "m"; n = n.lstrip("m")
            if n != ".": out.append((at, int(n or 0), k, damped))
            at += k
        assert at == 16 * (b + 1), (b + 1, bar, at)
    whole = at
    return [(s + whole * r, o, k, d) for r in range(128 // whole) for s, o, k, d in out]


def play_riff(self, riff, db):
    base = 40 + (self.key - 40) % 12
    for side, take, late in (("l", "a", -3), ("r", "b", 4)):
        for at, off, k, damped in riff: self.put(at, ("mut" if damped else "pow") + side, base + off if base + off >= 39 else base + off + 12, db + ACCENT[at % 16] * .35 - (2 if damped else 0), k * (.9 if damped else .97), side, late)


def play_strum(self, ch, pattern, db, kind, sides="lr", push=False):
    """kind: crunch, power or acoustic"""
    for side, late in (("l", -4), ("r", 5)):
        if side not in sides: continue
        for bar in range(8):
            for i, c, k in runs(pattern[16 * bar % len(pattern):][:16]):
                at = 16 * bar + i; h = ch[min(at + (2 if push and i >= 14 else 0), 127)]; root = 40 + (h["root"] - 40) % 12
                if c == "m": self.put(at, ("mut" if kind != "acoustic" else "chug") + side, root, db - 5 + ACCENT[i] * .4, .8, side, late); continue
                shape = "maj" if h["kind"] in ("", "7", "maj7") else "min" if h["kind"][0] == "m" else "sus"
                what = "pow" if kind == "power" else shape if kind == "crunch" else "amin" if shape == "min" else "amaj"
                self.put(at, what + side, root, db + LOUD[c] * .7, k * .98, side, late + (6 if c == "x" else 0))


def play_arp(self, ch, pattern, what, db, low=52, long=0):
    for bar in range(8):
        for i, c, k in runs(pattern[16 * bar % len(pattern):][:16]):
            at = 16 * bar + i; pool = [n for n in range(low, low + 34) if n % 12 in ch[at]["notes"]]; first = next(j for j, n in enumerate(pool) if n % 12 in (ch[at]["root"], ch[at]["low"]))
            if bar % 4 == 3 and i >= 12: c = str((int(c) + 1) % 6)          # not the same for ever
            self.put(at, what, pool[min(first + int(c), len(pool) - 1)], db + ACCENT[i] * .6, long)


def play_pad(self, ch, what, db, low=55, high=74, count=3):
    before, at = None, 0
    while at < 128:
        k = at
        while k < 128 and ch[k] is ch[at] and k - at < 16: k += 1
        before = near(ch[at]["notes"], low, high, before, count)
        for n in before: self.put(at, what, n, db, (k - at) * .98, loose=.6)
        at = k


def play_tune(self, notes, what, db, ch, bend=None, octave=0, line="lead", second=0, short=.95):
    """second: a third below (-1) or above (1), moved to a note of the chord where the tune stays long."""
    prev = None; top = max(self.note(d) for _, d, _ in notes)
    while top + 12 * octave > (87 if what in ("clean", "piano") else 91): octave -= 1        # no guitar goes higher
    if second > 0 and top + 12 * octave > 87: second = -second
    for i, (at, d, k) in enumerate(notes):
        n = self.note(d)
        if second:
            e = d + 2 * second; n = self.note(e)
            if k >= 4 and n % 12 not in ch[at]["notes"]: n = min((self.note(e + j) for j in (-1, 1, 2 * second) if self.note(e + j) % 12 in ch[at]["notes"]), key=lambda x: abs(x - n), default=n)
        sound = what; top = i + 1 >= len(notes) or notes[i + 1][1] <= d
        if bend and k >= 4 and (prev is None or n > prev) and top: sound = bend
        self.put(at, sound, n + 12 * octave, db + ACCENT[at % 16] * .3 + (1 if k >= 6 else 0), k * short, line, late=6 if k >= 4 else 2); prev = n


def rock_part(self, part, level, count, last):
    s = self.s; ch = self.chords[part]; chorus = part == "C"; self.notes = []; soft = s["soft"]; v, c, b = tune(s["v"]), tune(s["c"]), tune(s["b"]); riff = riff_of(s["riff"])
    solo = b if part in "BS" else c if chorus else v; pad = s["pad"]; hard = level >= 2; mine = "clean" if soft == "clean" else "piano"
    if part == "S": ch = self.chords["B"]
    rock_drums(self, part, level, count, last)
    if level == 0:
        play_arp(self, ch, s["arp"], mine, -3 if mine == "clean" else -2, 52)
        bass_line(self, ch, "r-------------a-" if part == "V" else "r-------f-----a-", "finger", -5)
        if s.get("acoustic") and part != "V": play_strum(self, ch, "X-------x---x---", -5, "acoustic")
        if part != "V" or count: play_pad(self, ch, "strings", -3 if chorus else -5)
        play_tune(self, solo, "piano" if soft == "clean" else "clean", (6 if soft == "clean" else 4) - (0 if part != "V" else 2), ch)
        return self.notes
    fast = level == 3
    # bass
    if part == "V" and hard or part == "S" and hard and count % 2 == 0 and s.get("riff_solo"): bass_riff(self, riff, "bass", 0)
    elif fast: bass_line(self, ch, "r-r-r-r-r-r-r-a-" if s["drums"] != "gallop" else "r-rrr-rrr-rrr-a-", "bass", 0)
    elif part == "B": bass_line(self, ch, "r-------r-----a-" if level == 1 else "r-----r-r---f-a-", "bass", -1)
    else: bass_line(self, ch, s["bass"] if not (chorus and hard) else "r-r-r-r-r-r-f-a-", "bass" if hard else "finger", 0)
    # guitars and keys
    if part == "V":
        if hard: play_riff(self, riff, -1 if fast else -2)
        elif s.get("acoustic"): play_strum(self, ch, s["strum"], -3, "acoustic")
        elif count: play_strum(self, ch, "m-m-m-m-m-m-m-m-", -5, "power")
        if level == 1 or count: play_arp(self, ch, s["arp"], mine, -1 if level == 1 else -3, 52)
        if count and pad: play_pad(self, ch, pad, -5)
    elif chorus:
        kind = "crunch" if s.get("crunch") and not fast or level == 1 else "power"
        play_strum(self, ch, s["strum"] if level == 1 else "X-X-X-X-X-X-X-X-" if fast and s["drums"] == "punk" else s["hard"], (-4 if level == 1 else -1), kind, push=True)
        if s.get("acoustic") and level == 1: play_arp(self, ch, "0-3-2-4-3-2-4-3-", "clean", -3, 52)
        elif level == 1: play_arp(self, ch, s["arp"], mine, -3, 52)
        if pad: play_pad(self, ch, pad, -3 if hard else -4)
        if last: play_pad(self, ch, "strings", -4, 64, 83)
    elif part == "B":
        if level == 1: play_arp(self, ch, s["arp"], "piano" if count % 2 == 0 else "clean", 0, 52)
        else: play_strum(self, ch, "X---------------" if not fast else "X-----X-X-----X-", -2, "crunch" if not s.get("twin") else "power")
        play_pad(self, ch, "strings", -2)
    else:
        play_strum(self, ch, s["strum"] if level == 1 else s["hard"], -4 if level == 1 else -3, "crunch" if level == 1 else "power")
        if pad: play_pad(self, ch, pad, -5)
    # the tune
    lead, bend = ("lead", "bend")
    if part == "V":
        if level == 1: play_tune(self, solo, soft if soft != "clean" or count == 0 else "organ" if pad == "organ" else "piano", 3, ch, octave=0)
        else: play_tune(self, solo, lead, -1, ch, bend, octave=1 if s["tune"] < 62 else 0)
    else:
        play_tune(self, solo, lead, (-2 if level == 1 else 0) + (1 if part == "S" else 0), ch, bend)
        if hard and (chorus and count or s.get("twin") and part != "V"): play_tune(self, solo, lead + "2", -5, ch, bend + "2", line="lead2", second=-1 if not s.get("twin") else 1)
    return self.notes


def rock_build(self):
    """Two bars that lead into something hard."""
    self.notes = []; ch = [self.chords["C"][127]] * 32; up = lambda at: (at / 32) ** 1.2
    for at in range(0, 30, 2): self.put(at, "mutl", 40 + (ch[0]["root"] - 40) % 12, -9 + 8 * up(at), 1.6, "l", -3); self.put(at, "mutr", 40 + (ch[0]["root"] - 40) % 12, -9 + 8 * up(at), 1.6, "r", 4)
    for at in list(range(0, 16, 4)) + list(range(16, 24, 2)) + list(range(24, 30)): drum(self, at // 16, at % 16, "snare", "X", -9 + 8 * up(at)); drum(self, at // 16, at % 16, "floor", "X", -8 + 6 * up(at))
    for at in range(0, 30, 4): drum(self, at // 16, at % 16, "kick", "X", -2)
    for at in range(0, 30, 2): self.put(at, "bass", 28 + (ch[0]["low"] - 28) % 12, -5 + 5 * up(at), 1.8, "bass")
    self.put(0, "back", 0, -9, 16); self.put(16, "back", 0, -2, 15.6, loose=0)
    for n in near(ch[0]["notes"], 55, 74, None, 3): self.put(0, "strings", n, -4, 30)
    drum(self, 1, 14, "snare", "X"); drum(self, 1, 14, "kick", "X")
    return self.notes


def only(self, first, end, play, fade=0.0):
    """What play() adds, but only from one bar to another; and fade dB softer with each bar."""
    n = len(self.notes); play(); self.notes[n:] = [(t, k, w, p, db - fade * (t / BAR - first), line) for t, k, w, p, db, line in self.notes[n:] if first * BAR - 40 <= t < end * BAR - 40]


def fall_chords(self): return (self.chords["C"][:16] * 2 + self.chords["V"][96:128]) * 2


def slow_theme(self): return [(2 * at, d, 2 * k) for at, d, k in tune(self.s["c"]) if at < 16]


def rock_fall(self):
    """Four bars out of something hard into something calm: a last stroke that rings, the theme of the chorus at half speed over slow drums,
    then the quiet instruments take over. The player lets the tempo sink meanwhile. In short recoveries only the first and the last bar."""
    s = self.s; self.notes = []; ch = fall_chords(self); mine = "clean" if s["soft"] == "clean" else "piano"
    for n in ("crasha", "crashb", "kick", "snare", "floor"): drum(self, 0, 0, n, "X", -2 if n == "crashb" else 0)
    for bar, k, sn, h, db in ((0, "------x---x-----", "--------X-------", "----X---X---X---", -1), (1, "x-----x---------", "--------X-------", "X---x---X---x---", -5)):
        for name, p in (("kick", k), ("snare", sn), ("ride", h)): [drum(self, bar, i, name, c, db) for i, c in struck(p) if not (bar and i >= 12)]
    for i, n in ((12, "tomm"), (13, "toml"), (14, "floor")): drum(self, 1, i, n, "x", -5)
    for bar in (2, 3): drum(self, bar, 0, "kick", "x", -5); drum(self, bar, 8, "stick", "x", -3); [drum(self, bar, i, "pedal", "x", -4) for i in (4, 12)]
    drum(self, 3, 14, "half", "o")
    only(self, 0, 2, lambda: play_strum(self, ch, "X---------------", -1, "crunch"), 5)
    only(self, 0, 2, lambda: bass_line(self, ch, "r---------------", "bass", 0), 3)
    only(self, 2, 4, lambda: bass_line(self, ch, "r-------------a-", "finger", -4))
    only(self, 0, 4, lambda: play_pad(self, ch, "strings", 0), 1.2)
    only(self, 0, 2, lambda: play_tune(self, slow_theme(self), "lead", -1, ch, "bend"), 2.5)
    only(self, 1, 2, lambda: play_arp(self, ch, s["arp"], mine, -6, 52)); only(self, 2, 4, lambda: play_arp(self, ch, s["arp"], mine, -2, 52))
    return self.notes


# name: (bus, sound, take, dB in the mix, seconds to fade; -1: played so fast that it lasts as long as the note)
ROCK = {**{n: ("drums", n, "", d, 0) for n, d in dict(kicka=-4, kickb=-4, snarea=-1, snareb=-1, snarec=-1, ghosta=0, ghostb=0, stick=0, hata=0, hatb=0, pedal=0, half=-2.5, open=-5.5, crasha=-5, crashb=-5, ride=-2, bell=-3, tomh=-2, tomm=-2, toml=-1, floor=-1, splash=-4).items()}, "back": ("drums", "back", "", -5, -1),
        **{f"{n}{side}": (bus, n, take, d, .05) for n, d in dict(pow=-4, maj=-5, min=-5, sus=-5, mut=-4, chug=-6, amaj=-3, amin=-3).items() for side, bus, take in (("l", "left", "a"), ("r", "right", "b"))},
        "bass": ("bass", "bass", "", 0, .04), "finger": ("bass", "finger", "", 0, .06), "clean": ("tones", "clean", "", -4, .3), "piano": ("tones", "piano", "", -4, .25), "organ": ("tones", "organ", "", -9, .12), "strings": ("tones", "strings", "", -9, .45),
        "lead": ("lead", "lead", "", -3, .09), "bend": ("lead", "bend", "", -3, .09), "lead2": ("lead", "lead", "", -5, .09), "bend2": ("lead", "bend", "", -5, .09)}


# ---- the techno band ----

def struck(text): return [(i, c) for i, c in enumerate(text) if c in "Xxo"]


BEATS = {   # rolling and pushing: kick, hats, open hats, claps, more
    "straight": dict(kick="X---X---X---X---", hat="--x---x---x---x-", hat2="X-xxX-xxX-xxX-xx", open="--X---X---X---X-", clap="----X-------X---", conga="---x--x----x--x-"),
    "trance": dict(kick="X---X---X---X---", hat="x-X-x-X-x-X-x-X-", hat2="xxXxxxXxxxXxxxXx", open="--X---X---X---X-", clap="----X-------X---", conga=""),
    "minimal": dict(kick="X---X---X---X---", hat="--X-x-X---X-x-Xx", hat2="xoXoxoXxxoXoxoXx", open="------X-------X-", clap="------------X---", rim="---x--x----x-x--", conga="-----x--x-----x-"),
    "broken": dict(kick="X-----X---X-----", hat="x-X-x-X-x-X-x-X-", hat2="XoxoXoxxXoxoXoxx", open="--------------X-", snare="----X--o-o--X---", clap="----X-------X---", conga="--x--x---x--x---"),
    "motor": dict(kick="X---X---X---X---", hat="X-X-X-X-X-X-X-X-", hat2="XxXxXxXxXxXxXxXx", open="--X---X---X---X-", snare="----X-------X---", clap="------------X---", conga=""),
}


def beat(self, at, name, sign, db=0.0):
    what = {"hat": "hat" + "ab"[int(self.rng.integers(2))], "clap": "clap" + "ab"[int(self.rng.integers(2))]}.get(name, name)
    self.put(at, what, 0, LOUD[sign] + db + (ACCENT[at % 16] * .4 if name in ("hat", "shake") else 0), loose=.25 if name == "kick" else .5)


def techno_drums(self, part, level, count, last):
    b = BEATS[self.s["drums"]]; r = self.rng; rest = part == "B" and level < 3
    for bar in range(8):
        z = 16 * bar; end = bar == 7; hit = lambda n, p, db=0.0, what=None: [beat(self, z + i, what or n, c, db) for i, c in struck(p) if not (end and i >= 12 and n in ("open", "conga", "rim"))]
        if level == 0:
            if part != "V" or count: hit("soft", "x---x---x---x---", -3)
            hit("shake", "--x---x---x---x-" if part == "V" else "x-X-x-X-x-X-x-X-", -4); hit("rim", "----------x-----" if bar % 2 else "", -8)
            continue
        if bar == 0 and level > 0: self.put(0, "crash", 0, -6 if level == 1 else -3); self.put(0, "fall", 0, -8)
        if level == 3:                            # the bass drum on every leg
            hit("hard" if part in "CS" else "kick", "X-X-X-X-X-X-X-X-" if not end else "X-X-X-X-X-X-X---"); hit("clap", "--X---X---X---X-", -1); hit("open", "-X-X-X-X-X-X-X-X", -4)
            if part != "V": hit("ride", "X-X-X-X-X-X-X-X-", -3)
            hit("hat", "xxxxxxxxxxxxxxxx", -4)
        elif rest:                                # the beat takes a breath, but the pulse goes on
            quiet = bar < 6
            if quiet: hit("soft", "X-------X-------" if bar < 4 else "X---X---X---X---", -3); hit("shake", "x-X-x-X-x-X-x-X-", 0); hit("clap", "----x-------x---", -6)
            else:
                for i in range(0, 14, 1 if bar == 7 else 2): beat(self, z + i, "snare", "X", -13 + (16 * (bar - 6) + i) / 3)
            if bar in (2, 5) and "conga" in b: hit("conga", b["conga"], -3, "congab")
            if bar == 6: self.put(z, "rise", 0, -3, 31.5, loose=0)
        else:
            hit("kick", b["kick"] if not end else "X---X---X-------", -2 if level == 1 else 0)
            hit("hat", b["hat" if level == 1 else "hat2"], -3 if level == 1 else -1)
            if level > 1 or part != "V": hit("open", b["open"], -4 if level == 1 else -1)
            if "snare" in b: hit("snare", b["snare"], -2)
            if part != "V" or count or level > 1: hit("clap", b["clap"], -3 if level == 1 else -1)
            if "rim" in b: hit("rim", b["rim"], -2)
            if level > 1 and part in "CS": hit("ride", "X-x-X-x-X-x-X-x-", -3)
            if level == 4: hit("clap", "--------------xx" if bar % 2 else "", -3)
        if b["conga"] and (count or level > 1) and not rest:
            for i, c in struck(b["conga"]):
                if not (end and i >= 12): beat(self, z + i, "conga" + "abc"[(i + bar) % 3], c, -3)
        if bar == 3 and not rest: beat(self, z + 14, "clap", "x", -4); beat(self, z + 15, "clap", "x", -2)
        if end and not rest:
            for i in range(12, 16): beat(self, z + i, "snare", "X", -9 + 2 * (i - 12))
            self.put(z + 5, "back", 0, -5, 11, loose=0)


def near_chords(self, ch, pattern, what, db, low=58, high=77, count=4, long=0):
    """Chords in a rhythm, with as little movement as possible from one to the next. long: 0 until they fade, -1 as the pattern says."""
    before, held = None, None
    for bar in range(8):
        for i, c, k in runs(pattern[16 * bar % len(pattern):][:16]):
            at = 16 * bar + i
            if ch[at] is not held: before = near(ch[at]["notes"], low, high, before, count); held = ch[at]
            for j, n in enumerate(before): self.put(at, what, n, db + LOUD[c] + ACCENT[i] * .4, long if long >= 0 else k * .85, loose=.4)


def sequence(self, ch, text, what, db, line="", length=.9, up=0):
    """Halftones above the root of the chord, a sign each sixteenth: digits, a = 10, b = 11, c = 12, - a rest; upper case is louder."""
    signs = "0123456789abcdefghijklmno"
    for at in range(128):
        c = text[at % len(text)]
        if c in "-. ": continue
        h = ch[at]; k = signs.index(c.lower()); root = self.s["low"] + up; root = root + (h["root"] - root) % 12; n = root + k
        if (n - self.key) % 12 not in self.scale: n += 1 if (n + 1 - self.key) % 12 in self.scale else -1
        slow = 2.5 * np.sin(at / 128 * 2 * np.pi - 1.3)          # louder and softer over the part, like a hand at the filter
        self.put(at, what, n, db + (2 if c.isupper() else 0) + ACCENT[at % 16] * .5 + slow, length, line, loose=.4)


def techno_part(self, part, level, count, last):
    s = self.s; self.notes = []; main = "C" if part == "S" else part; ch = self.chords[main]; v, c, b = tune(s["v"]), tune(s["c"]), tune(s["b"]); t = {"V": v, "C": c, "B": b, "S": b}[part]
    if part == "S": ch = self.chords["B"]
    hard = level >= 2; big = part in "CS"; techno_drums(self, part, level, count, last); voice = s["voice"]; soft = s["soft"]; rest = part == "B" and level < 3
    if level == 0:
        play_pad(self, ch, s["pad"], 0, 52, 74, 4); bass_line(self, ch, "r-------------a-" if part == "V" else "r-----r-------a-", "reese", -9)
        near_chords(self, ch, "x-----------x---" if part == "V" else s["stab"], "tines", -5, 60, 79, 3)
        if part != "V" or count: play_tune(self, t, "glass" if soft != "glass" else "pluck", -1, ch, short=1.0)
        return self.notes
    # low
    if rest: bass_line(self, ch, "r---------------", "reese", -5)
    elif level == 3:
        bass_line(self, ch, "-r-r-r-r-r-r-r-o", "bass", -1); 
        if big: bass_line(self, ch, "r---------------", "reese", -10, "reese")
    else:
        bass_line(self, ch, s["bass"], s.get("deep", "bass"), 0)
        if hard and s.get("rumble"): bass_line(self, ch, "-rrr-rrr-rrr-rrr", "rumble", -4, "rumble")
    # chords
    if big or count or s.get("early"): near_chords(self, ch, s["stab"], s.get("chords", "stab"), (-4 if level == 1 else -1) - (2 if not big else 0), 57, 76, 4)
    play_pad(self, ch, s["pad"], (-1 if part == "B" else -5) - (2 if level == 3 else 0), 55, 76, 4)
    if part == "B": near_chords(self, ch, "x--x--x---x-x---", "piano", -3 if level < 3 else -5, 60, 79, 4)
    # what runs through
    if not rest or level > 1:
        q = -8 if level == 1 else -3 if not big else -5
        if s["seq_by"] in ("acid", "squelch"): sequence(self, ch, s["seq"], "acid" if level < 3 and s["seq_by"] == "acid" else "squelch", q, "acid")
        else: sequence(self, ch, s["seq"], "arp" if s["seq_by"] == "pluck" else "glass2", q - 1, "", .0, up=12 if s["low"] < 50 else 0)
    # the tune
    if part == "V":
        if count or level > 1: play_tune(self, v, soft, -4 if level == 1 else -2, ch, short=.8)
    else:
        play_tune(self, t, voice if not rest else soft, -2 if level == 1 else 0, ch, short=.92)
        if hard and big and (count or last): play_tune(self, t, "lead2", -6, ch, line="lead2", second=1 if s["tune"] < 63 else -1)
        if hard and big and last: play_tune(self, t, "glass2", -7, ch, line="", octave=1 if s["tune"] < 63 else 0, short=.0)
    return self.notes


def techno_build(self):
    self.notes = []; ch = [self.chords["C"][127]] * 128; up = lambda at: (at / 32) ** 1.3
    self.put(0, "rise", 0, -1, 31.8, loose=0); self.put(16, "back", 0, -3, 15.8, loose=0)
    for at in list(range(0, 16, 4)) + list(range(16, 24, 2)) + list(range(24, 30)): beat(self, at, "snare", "X", -12 + 10 * up(at)); beat(self, at, "clap", "X", -12 + 8 * up(at))
    for at in range(0, 24, 4): beat(self, at, "kick", "X", -2)
    before = near(ch[0]["notes"], 57, 76, None, 4)
    for at in range(0, 30): 
        if self.s.get("seq", "0-")[at % len(self.s.get("seq", "0-"))] != "-" or at >= 16: self.put(at, "stab", before[at % len(before)] + (12 if at >= 16 else 0), -10 + 8 * up(at), 0, loose=.4)
    for n in before: self.put(0, "pad", n, -3, 30)
    return self.notes


def techno_fall(self):
    """The same for the machines: the stabs echo away, the bass drum lets go, and the pad stays."""
    s = self.s; self.notes = []; ch = fall_chords(self)
    for n in ("impact", "crash", "fall"): self.put(0, n, 0, -2, loose=0)
    for bar, k, h, c, db in ((0, "X---X---X---X---", "--x---x---x---x-", "----X-------X---", -1), (1, "X-------X-------", "--x-------x-----", "------------x---", -4)):
        for name, p in (("kick", k), ("hat", h), ("clap", c)): [beat(self, 16 * bar + i, name, sign, db) for i, sign in struck(p)]
    for bar in (2, 3): [beat(self, 16 * bar + i, "soft", "x", -3) for i in ((0, 8) if bar == 2 else (0, 4, 8, 12))]
    for bar in (1, 2, 3): [beat(self, 16 * bar + i, "shake", "x", -4) for i in (2, 6, 10, 14)]
    only(self, 0, 2, lambda: near_chords(self, ch, "X--x--x---x--x--", s.get("chords", "stab"), 0, 57, 76, 4), 7)
    only(self, 0, 4, lambda: bass_line(self, ch, "r---------------", "reese", -3), 2)
    only(self, 0, 4, lambda: play_pad(self, ch, s["pad"], 1, 55, 76, 4), .8)
    only(self, 0, 2, lambda: play_tune(self, slow_theme(self), s["voice"], 0, ch), 3)
    only(self, 2, 4, lambda: near_chords(self, ch, "x-----------x---", "tines", -5, 60, 79, 3))
    return self.notes


TECHNO = {**{n: (b, n, "", d, 0) for n, b, d in (("kick", "kick", -3), ("hard", "kick", -8), ("soft", "kick", -2), ("clapa", "drums", 0), ("clapb", "drums", 0), ("snare", "drums", -2), ("hata", "drums", 4), ("hatb", "drums", 4), ("open", "drums", 1), ("ride", "drums", 1), ("shake", "drums", 5),
              ("rim", "drums", 0), ("congaa", "drums", -2), ("congab", "drums", -2), ("congac", "drums", -2), ("crash", "drums", -3), ("fall", "drums", -3), ("impact", "drums", -5))},
          "back": ("drums", "back", "", -6, -1), "rise": ("drums", "rise", "", -4, -1), "bass": ("bass", "bass", "", -3, .03), "reese": ("bass", "reese", "", -3, .12), "rumble": ("bass", "rumble", "", -5, .05),
          "acid": ("tones", "acid", "", -1, .04), "squelch": ("tones", "squelch", "", -1, .04), "stab": ("tones", "stab", "", -3, .2), "pad": ("tones", "pad", "", -5, .6), "strings": ("tones", "strings", "", -5, .5), "choir": ("tones", "choir", "", -6, .5), "piano": ("tones", "piano", "", -6, .3), "tines": ("tones", "tines", "", -6, .3),
          "arp": ("tones", "pluck", "", -2, .2), "glass2": ("tones", "glass", "", -4, .2), **{n: ("lead", n, "", d, f) for n, d, f in (("super", -1, .16), ("pluck", 1, .2), ("glass", 1, .25), ("square", -2, .10))}, "lead2": ("lead", "super", "", -2, .16)}


# ---- a band that is described in the file of its songs: synthwave, drum and bass, funk ----

def strike(self, at, name, sign, db=0.0, loose=.5):
    """One stroke; "kick" takes kicka, kickb ... by turns when there are several."""
    table = self.band["instruments"]; many = [name + t for t in "abc" if name + t in table] or [name]
    self.put(at, many[int(self.rng.integers(len(many)))], 0, LOUD[sign] + db + ACCENT[int(at) % 16] * .4, loose=loose)


def rows(self, table, bars, part, count, db=0.0, first=0, stop=16):
    """table: (name, pattern, dB, parts). A pattern has 16 or 32 signs for a bar, "one/two" by turns; parts "CS" only there, "+" not in the first verse."""
    for bar in bars:
        for name, pattern, loud, *where in table:
            if where and not (part in where[0] or "+" in where[0] and (part != "V" or count)): continue
            p = pattern.split("/"); p = p[bar % len(p)]; k = 16 / len(p)
            for i, c in struck(p):
                if first <= i * k < stop: strike(self, 16 * bar + i * k, name, c, loud + db)


def modern_drums(self, part, level, count, last):
    b = self.band; table = b["rest"] if part == "B" and level in (1, 2, 4) else b["drums"][level]
    if level == 0: return rows(self, table, range(8), part, count)
    rows(self, table, (0, 1, 2, 4, 5, 6), part, count); rows(self, table, (3,), part, count, stop=14 if b.get("small") else 16); rows(self, table, (7,), part, count, stop=8)
    r = self.rng; soft = -4 if level == 1 else 0
    strike(self, 0, b["accent"][0], "X", -4 if level == 1 else -1)
    if b.get("small"): rows(self, [(n, "-" * 12 + p, -2 + soft) for n, p in b["small"][int(r.integers(len(b["small"])))].items()], (3,), part, count)
    rows(self, [(n, "-" * len(p) + p, soft) for n, p in b["fills"][int(r.integers(len(b["fills"])))].items()], (7,), part, count)
    if level > 1 or last: self.put(16 * 7 + 5, "back", 0, -5 if level > 1 else -9, 11, loose=0)


def modern_part(self, part, level, count, last):
    """Who plays when. The roles of the band (its file says which instrument): bass, sub (under the chorus), chop (chords in the rhythm s["stab"]),
    hits (s["hits"], in choruses), arp (s["arp"]), seq (s["seq"], see sequence), pad, voice and soft (the tune), more (its second voice)."""
    s, b = self.s, self.band; self.notes = []; ch = self.chords["B" if part == "S" else part]; hard = level >= 2; big = part in "CS"; rest = part == "B" and level in (1, 2, 4)
    who = lambda role: s.get(role + "_by", b["roles"].get(role)); loud = lambda role: b.get("loud", {}).get(role, (0,) * 5)[level]; t = tune(s[{"V": "v", "C": "c"}.get(part, "b")]); soft, voice = s.get("soft", b["roles"]["soft"]), s.get("voice", b["roles"]["voice"])
    modern_drums(self, part, level, count, last)
    if level == 0:
        play_pad(self, ch, s["pad"], loud("pad"), 52, 74, 4); bass_line(self, ch, "r-------------a-" if part == "V" else "r-------f-----a-", b["roles"]["calm_bass"], loud("bass"))
        play_arp(self, ch, s["arp"], b["roles"]["calm_arp"], loud("arp") - (3 if part == "V" else 0), 57)
        if part != "V" or count: play_tune(self, t, b["roles"]["calm"], loud("voice"), ch, short=1.0)
        return self.notes
    bass_line(self, ch, "r-------r-----a-" if rest else b["fast_bass"] if level == 3 and "fast_bass" in b else s.get("bass2", s["bass"]) if big else s["bass"], who("bass"), loud("bass") - (3 if rest else 0))
    if big and hard and who("sub"): bass_line(self, ch, "r---------------", who("sub"), loud("sub"), "sub")
    if big or count or hard: near_chords(self, ch, s["stab"] if not rest else "x-------x-------", who("chop"), loud("chop") - (0 if big else 2), 57, 76, 4 if len(ch[0]["notes"]) > 3 else 3)
    if who("hits") and s.get("hits") and (big and (hard or count) or part == "B" and level == 3): near_chords(self, ch, s["hits"], who("hits"), loud("hits"), 60, 80, 3, -1)
    if who("seq") and s.get("seq") and not rest: sequence(self, ch, s["seq"], who("seq"), loud("seq") - (2 if big else 0), "seq")
    if who("arp") and (not big or level != 3): play_arp(self, ch, s["arp"], who("arp"), loud("arp") - (3 if big else 0), 57)
    if part == "B" or big or count: play_pad(self, ch, s["pad"], loud("pad") + (4 if rest else 0), 55, 76, 4)
    if last and big: play_pad(self, ch, s["pad"], loud("pad"), 67, 86, 3)
    if part == "V":
        if count or hard or b.get("early"): play_tune(self, t, soft, loud("voice") - 1, ch, short=.85)
    else:
        play_tune(self, t, voice if not rest else soft, loud("voice") + (1 if part == "S" else 0), ch, short=.93)
        if hard and big and (count or last) and who("more"): play_tune(self, t, who("more"), loud("voice") - 5, ch, line="lead2", second=1 if s["tune"] < 63 else -1)
    return self.notes


# ---- writing it down ----

def check(song, spec):
    """Strong and long notes belong to the chord, or move on to it by a step."""
    out = []
    for part, name in (("V", "v"), ("C", "c"), ("B", "b")):
        t = tune(spec[name]); ch = song.chords[part]
        for i, (at, d, k) in enumerate(t):
            n = song.note(d); h = ch[at]["notes"]
            if n % 12 in h or n % 12 == (ch[at]["root"] + 10) % 12 or at + k < 128 and n % 12 in ch[at + k]["notes"]: continue      # or its seventh, or the next chord
            nx = t[i + 1] if i + 1 < len(t) else None
            step = nx and abs(nx[1] - d) == 1 and nx[0] == at + k and k < 6
            if k >= 3 and not step: out.append(f"{spec['name']} {name} bar {at // 16 + 1}: {d}:{k}")
        jumps = [abs(a[1] - b[1]) for a, b in zip(t, t[1:])]
        if max(jumps) > 8: out.append(f"{spec['name']} {name}: a jump of {max(jumps)}")
    return out


def write(genre, specs, band, instruments, parts, build, fall, head):
    names = list(instruments); pool, blob, songs, wrong, count = {}, [], [], [], 0
    levels_of = json.loads(LEVELS.read_text()).get(genre, {}) if LEVELS.exists() else {}
    def bars(notes, many):
        rows = [[] for _ in range(many)]; more = levels_of.get(spec["name"], 0)
        for t, k, what, n, db, line in notes:
            b = int(t // BAR)
            if b < many: rows[b].append((int(t - b * BAR), min(int(k), 65535), names.index(what), n, int(round(max(min(2 * (db + more + instruments[what][3]), 60), -120))), lines.setdefault(line, len(lines)) if line else 0))
        ids = []
        for r in rows:
            d = b"".join(struct.pack("<HHBBbB", *e) for e in sorted(r))
            if d not in pool: pool[d] = len(blob); blob.append(d)
            ids.append(pool[d])
        return ids
    for spec in specs:
        song = Song(spec, band); wrong += check(song, spec); lines = {"": 0}; out = []; seen = {}
        for i, p in enumerate(spec["form"]):
            c = seen.get(p, 0); seen[p] = c + 1; levels = []
            for level in range(5): got = parts(song, p, level, c, i == len(spec["form"]) - 1); count += len(got); levels.append(bars(got, 8))
            out.append(dict(kind=p, levels=levels))
        songs.append(dict(name=spec["name"], artist=spec["artist"], parts=out, build=bars(build(song), 2), fall=bars(fall(song), 4), **({"echo": spec["echo"]} if "echo" in spec else {})))
    raw = b"".join(blob); at = np.cumsum([0] + [len(b) // 8 for b in blob]).tolist()
    top = dict(head, instruments=[dict(name=n, bus=b, sound=s, take=t, fade=f) for n, (b, s, t, _, f) in instruments.items()], songs=songs, bars=at, size=len(raw))
    (ROOT / "music").mkdir(exist_ok=True); (ROOT / f"music/{genre}.notes").write_bytes(json.dumps(top, ensure_ascii=False, separators=(",", ":")).encode() + b"\n" + zlib.compress(raw, 9))
    about = dict({k: head[k] for k in ("station", "mhz", "colour")}, songs=[[s["name"], s["artist"]] for s in specs])
    (ROOT / f"music/{genre}.json").write_text(json.dumps(about, ensure_ascii=False, indent=1) + "\n")          # for the radio
    print(genre, len(songs), "songs,", count, "notes,", (ROOT / f"music/{genre}.notes").stat().st_size // 1000, "KB")
    for w in wrong: print("  listen again:", w)


if __name__ == "__main__":
    sys.path.insert(0, str(ROOT / "tools")); want = sys.argv[1:] or ["rock", "techno", "synthwave", "drumbass", "funk"]
    for genre in want:
        m = importlib.import_module("songs_" + genre); head = dict(m.STATION, legs_below=72)
        if genre == "rock": write(genre, m.SONGS, genre, ROCK, rock_part, rock_build, rock_fall, dict(head, kits=["rock"], accent=["crasha"], filter=[9000, 13000, 17000, 18000]))
        elif genre == "techno": write(genre, m.SONGS, genre, TECHNO, techno_part, techno_build, techno_fall, dict(head, kits=["techno"], accent=["crash", "impact"], gain=2.0, filter=[4500, 9000, 14000, 18000]))
        else: write(genre, m.SONGS, m.BAND, m.BAND["instruments"], modern_part, techno_build, techno_fall, dict(head, **{k: m.BAND[k] for k in ("kits", "accent", "gain", "filter")}))

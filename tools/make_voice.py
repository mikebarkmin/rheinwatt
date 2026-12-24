"""Makes the spoken cues: voice/en.voice and voice/de.voice, many short recordings that scripts/voice.gd puts together.

  python3 tools/make_voice.py texts de FOLDER      writes the texts to be read, FOLDER/de_00.txt ...
  python3 tools/make_voice.py speak en FOLDER      lets Mistral read them (key in MISTRAL_STUDIO_API_KEY), FOLDER/en_00.mp3 ...
  python3 tools/make_voice.py cut de FOLDER        cuts the readings into pieces, FOLDER/de/KEY.wav, and says what does not fit
  python3 tools/make_voice.py check de FOLDER      has every piece written down by Mistral and compares
  python3 tools/make_voice.py pack de FOLDER       voice/de.voice

With host_en and host_de instead of en and de: what the host of the radio says, voice/host_de.voice, for scripts/host.gd.

English is "Jane" by Mistral. German is "Livia" by ElevenLabs (elevenlabs.io), read on their site from the texts of the first step.
Numbers that are read as a list sound like counting, so the pieces are mixed. Pieces that went wrong: texts de FOLDER KEY KEY ...
"""
import base64, json, os, random, re, subprocess, sys, urllib.error, urllib.request, wave
from concurrent.futures import ThreadPoolExecutor
import numpy as np

RATE = 44100
API = "https://api.mistral.ai/v1/"
JANE, MODEL = "cbe96cf0-85ec-4a10-accb-0b35c93b6dfd", "voxtral-mini-tts-3-1"
STYLE = {"en": "", "de": "[energetic sports coach]\n", "host_en": "", "host_de": "[radio host]\n"}
SIZE = {"en": 260, "de": 780}            # characters read in one go

FIXED = {                                # key: English, German
    "warm up": ("Warm up.", "Einrollen."), "easy": ("Easy.", "Locker."), "cool down": ("Cool down.", "Ausrollen."),
    "steady": ("Steady.", "Gleichmäßig."), "a little more": ("A little more.", "Etwas mehr."), "sweet spot": ("Sweet spot.", "Sweet Spot."),
    "threshold": ("Threshold.", "Schwelle."), "hard": ("Hard!", "Jetzt hart!"), "go": ("Go!", "Los!"), "by pulse": ("By pulse.", "Nach Puls."),
    "heavy gear": ("Heavy gear.", "Dicker Gang."), "fast": ("Fast legs!", "Schnelle Beine!"), "opener": ("Opener.", "Kurz antreten."),
    "all you have": ("All you have!", "Alles, was du hast!"), "tempo": ("Tempo.", "Tempo."), "ramp": ("Ramp.", "Rampe."), "climb": ("Climb.", "Anstieg."),
    "as you like": ("As you like.", "Fahr, wie du magst."), "step": ("Next step.", "Nächste Stufe."), "last": ("Last one!", "Das letzte Mal!"),
    "uneven": ("Uneven. Try to hold it.", "Ungleichmäßig. Ruhiger treten."), "well": ("Good and steady.", "Gut gehalten."), "very": ("Very steady!", "Sehr gleichmäßig!"),
    "done": ("Workout done!", "Training geschafft!"), "ridden": ("Well ridden!", "Stark gefahren!"), "paused": ("Paused.", "Pause."),
    "going on": ("Going on.", "Weiter geht's!"), "drink": ("Time for a drink.", "Zeit, etwas zu trinken."), "ease off": ("Ease off.", "Nimm etwas raus."),
    "ahead": ("Climb ahead.", "Gleich kommt ein Anstieg."),
}


# What the host says besides the names of the songs and artists. A key that is a style of music is the greeting of its station.
HOST = {
    "now": ("Now:", "Jetzt kommt:"), "next": ("Here is:", "Weiter geht's mit:"), "was": ("That was:", "Das war:"),
    "rock": ("This is Deichfunk, rock from the left bank of the Rhine.", "Hier ist Deichfunk, Rock vom linken Rheinufer."),
    "techno": ("Halle Neun. Techno from the harbour.", "Halle Neun. Techno aus dem Hafen."),
    "synthwave": ("You are listening to Neon Nord, synthwave for the night.", "Du hörst Neon Nord, Synthwave für die Nacht."),
    "drumbass": ("Tunnel 176, drum and bass from under the city.", "Tunnel 176, Drum and Bass aus dem Untergrund."),
    "funk": ("Radio Kurbelwelle, funk and soul with a round pedal stroke.", "Radio Kurbelwelle, Funk und Soul mit rundem Tritt."),
    "hello": ("Good to have you here. Let's ride!", "Schön, dass du dabei bist. Los geht's!"),
    "hard soon": ("It gets serious in a moment. Take a deep breath!", "Gleich wird es ernst. Hol tief Luft!"),
    "after": ("Strong work! Now let your legs relax.", "Stark gemacht! Jetzt lass die Beine locker."),
    "half": ("Half way! From here we count down.", "Halbzeit! Ab jetzt wird rückwärts gezählt."),
    "hour": ("One hour in the saddle. Respect!", "Eine Stunde im Sattel. Respekt!"),
    "nearly": ("The last few minutes. Bring it home!", "Die letzten Minuten. Bring es gut nach Hause!"),
    "rain": ("Rain on the road, music in your ears.", "Regen auf der Straße, Musik in den Ohren."),
    "snow": ("Snow on the dike, and you ride anyway.", "Schnee auf dem Deich, und du fährst trotzdem."),
    "christmas": ("Merry Christmas! You ride, we play.", "Frohe Weihnachten! Du fährst, wir spielen."),
}
BY = {"Kopfsteinkinder": "den Kopfsteinkindern", "Die Altbierspeichen": "den Altbierspeichen", "Die Flachlandbergziegen": "den Flachlandbergziegen",
      "Die Mostertbrüder": "den Mostertbrüdern", "Kapelle Kranzgeflecht": "der Kapelle Kranzgeflecht", "Blaskapelle Luftdruck": "der Blaskapelle Luftdruck",
      "Kommando Katzenauge": "Kommando Katzenauge", "Nabenkollektiv": "m Nabenkollektiv", "Kadenz Kollektiv 90": "Kadenz Kollektiv 90"}


def host(en):
    """{key: text}: rock_3 is the fourth song of the station, the name of an artist says who it is by."""
    out = {k: v[0 if en else 1] for k, v in HOST.items()}
    if en: return {k: out[k] for k in out if k not in ("now", "next", "was")}      # Jane cannot say the German names
    for g in ("rock", "techno", "synthwave", "drumbass", "funk"):
        about = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "music", g + ".json")))
        for i, (song, artist) in enumerate(about["songs"]):
            out["%s_%d" % (g, i)] = song + "."
            out[artist] = ("Von %s." % BY.get(artist, artist)).replace("Von m ", "Vom ")
    return out


def pieces(lang):
    """{key: text}. The keys are the same in both languages: w200 (watts), s30, m12, h2 (two and a half minutes), d2400 (metres), p182, c90, r7, g5, n2."""
    en = lang.endswith("en")
    if lang.startswith("host_"): return host(en)
    out = {k: v[0 if en else 1] for k, v in FIXED.items()}
    for w in range(40, 605, 5): out["w%d" % w] = "%d watts." % w if en else "%d Watt." % w
    for s in range(10, 90, 5): out["s%d" % s] = "For %d seconds." % s if en else "Für %d Sekunden." % s
    for m in [*range(2, 31), 35, 40, 45, 50, 55, 60, 75, 90, 120]: out["m%d" % m] = "For %d minutes." % m if en else "Für %d Minuten." % m
    for h in range(1, 10): out["h%d" % h] = ("For %d and a half minutes." % h) if en else "Für %s Minuten." % ("anderthalb" if h == 1 else german(h) + "einhalb")
    for d in [*range(100, 1000, 100), 1000, *range(1100, 3000, 100), *range(3000, 10000, 500), *range(10000, 21000, 1000), 25000, 30000, 40000, 50000]:
        n = ("%d" % (d // 1000) if d % 1000 == 0 else "%.1f" % (d / 1000))
        if d < 1000: out["d%d" % d] = "For %d metres." % d if en else "Für %d Meter." % d
        elif d == 1000: out["d1000"] = "For one kilometre." if en else "Für einen Kilometer."
        else: out["d%d" % d] = "For %s kilometres." % n if en else "Für %s Kilometer." % n.replace(".", ",")
    for p in [*range(90, 140, 5), *range(140, 201), 205, 210]: out["p%d" % p] = "Pulse %d." % p if en else "Puls %d." % p
    for c in range(45, 135, 5): out["c%d" % c] = "Cadence %d." % c if en else "Trittfrequenz %d." % c
    for r in range(1, 25): out["r%d" % r] = "Resistance %d." % r if en else "Widerstand %d." % r
    for g in range(3, 21): out["g%d" % g] = "%d percent." % g if en else "%d Prozent." % g
    for n in range(1, 11): out["n%d" % n] = "Number %s." % english(n) if en else "Nummer %s." % german(n)
    return out


ONES = "null ein zwei drei vier fünf sechs sieben acht neun zehn elf zwölf dreizehn vierzehn fünfzehn sechzehn siebzehn achtzehn neunzehn".split()
TENS = "- - zwanzig dreißig vierzig fünfzig sechzig siebzig achtzig neunzig".split()
ONES_EN = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
TENS_EN = "- - twenty thirty forty fifty sixty seventy eighty ninety".split()


def german(n, inside=False):
    if n >= 100: return ONES[n // 100] + "hundert" + (german(n % 100) if n % 100 else "")
    if n >= 20: return (ONES[n % 10] + "und" if n % 10 else "") + TENS[n // 10]
    return "eins" if n == 1 and not inside else ONES[n]


def english(n):
    if n >= 100: return ONES_EN[n // 100] + " hundred" + (" " + english(n % 100) if n % 100 else "")
    if n >= 20: return TENS_EN[n // 10] + (" " + ONES_EN[n % 10] if n % 10 else "")
    return ONES_EN[n]


def spelled(text, lang):
    """Only letters, numbers as words: to compare, and to guess how long it takes to say."""
    text = text.lower().replace("%", " prozent" if lang.endswith("de") else " percent")
    text = text.replace("metre", "meter")
    if lang.endswith("de"): text = re.sub(r"(\d),(\d)", r"\1 komma \2", text)
    else: text = re.sub(r"(\d)\.(\d)", r"\1 point \2", text)
    text = re.sub(r"\d+", lambda m: " " + (german if lang.endswith("de") else english)(int(m[0])) + " " if int(m[0]) < 1000 else m[0], text)
    return re.sub(r"[^a-zäöüß]", "", text)


def order(all_pieces, seed=5):
    """Mixed so that like never follows like."""
    rng = random.Random(seed)
    heaps = {}
    for k in all_pieces: heaps.setdefault(k[0] if re.fullmatch(r"[a-z]\d+", k) else "song" if re.fullmatch(r"[a-z]+_\d+", k) else "text", []).append(k)
    for h in heaps.values(): rng.shuffle(h)
    size = {k: len(h) for k, h in heaps.items()}
    out, before = [], ""
    while any(heaps.values()):
        kind = max((k for k in heaps if heaps[k] and (k != before or sum(map(bool, heaps.values())) == 1)), key=lambda k: (len(heaps[k]) / size[k] - 0.5 / size[k], k))
        out.append(heaps[kind].pop())
        before = kind
    return out


def texts(lang, folder, only):
    """Writes the texts and, beside each, the keys in it."""
    p = pieces(lang)
    lots, now = [], []
    for k in order([k for k in p if not only or k in only]):
        if now and sum(len(p[x]) + 1 for x in now) + len(p[k]) > SIZE[lang[-2:]]:
            lots.append(now)
            now = []
        now.append(k)
    lots.append(now)
    first = len([f for f in os.listdir(folder) if re.fullmatch(lang + r"_\d+\.json", f)]) if only else 0
    for i, lot in enumerate(lots, first):
        open("%s/%s_%02d.txt" % (folder, lang, i), "w").write(STYLE[lang] + "\n".join(p[k] for k in lot))
        json.dump(lot, open("%s/%s_%02d.json" % (folder, lang, i), "w"))
    print(len(p), "pieces,", len(lots), "texts,", sum(len(p[k]) + 1 for lot in lots for k in lot) + len(lots) * len(STYLE[lang]), "characters")


def ask(what, body):
    r = urllib.request.Request(API + what, json.dumps(body).encode(), {"Authorization": "Bearer " + os.environ["MISTRAL_STUDIO_API_KEY"], "Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(r, timeout=120))


def readings(lang, folder):
    return sorted(f[:-5] for f in os.listdir(folder) if re.fullmatch(lang + r"_\d+\.json", f))


def speak(lang, folder):
    def one(f):
        if os.path.exists("%s/%s.mp3" % (folder, f)): return
        a = ask("audio/speech", {"model": MODEL, "voice_id": JANE, "input": open("%s/%s.txt" % (folder, f)).read(), "response_format": "mp3"})
        open("%s/%s.mp3" % (folder, f), "wb").write(base64.b64decode(a["audio_data"]))
    with ThreadPoolExecutor(5) as pool: list(pool.map(one, readings(lang, folder)))


def sound(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)


def save(path, x):
    with wave.open(path, "wb") as w:
        w.setparams((1, 2, RATE, 0, "NONE", ""))
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def cut(lang, folder):
    """Finds the pauses between the pieces: the choice in which every piece lasts about as long as its letters let expect."""
    p = pieces(lang)
    os.makedirs("%s/%s" % (folder, lang), exist_ok=True)
    hop = RATE // 100
    for f in readings(lang, folder):
        if not os.path.exists("%s/%s.mp3" % (folder, f)): continue
        lot = json.load(open("%s/%s.json" % (folder, f)))
        x = sound("%s/%s.mp3" % (folder, f))
        n = len(x) // hop
        loud = np.sqrt((x[:n * hop].reshape(n, hop) ** 2).mean(1))
        quiet = loud < max(np.percentile(loud, 90) * 0.035, 0.0012)
        gaps, a = [], None                       # pauses of at least 60 ms
        for i in range(n + 1):
            if i < n and quiet[i]: a = i if a is None else a
            elif a is not None:
                if i - a >= 6 or a == 0 or i == n: gaps.append((a, i))
                a = None
        if not gaps or gaps[0][0] > 0: gaps.insert(0, (0, 0))
        if gaps[-1][1] < n: gaps.append((n, n))
        want = np.array([len(spelled(p[k], lang)) + 4.0 for k in lot])
        spoken = sum(b[0] - a[1] for a, b in zip(gaps, gaps[1:]))
        want *= spoken / want.sum()
        best = {0: (0.0, None)}                   # gap -> cost and the gap before
        steps = []
        for w in want:
            new = {}
            for g, (cost, _) in best.items():
                for h in range(g + 1, len(gaps)):
                    long = gaps[h][0] - gaps[g][1]
                    if long > w * 2.2 + 30: break
                    c = cost + (long / w - 1.0) ** 2 * 4.0 - min(gaps[h][1] - gaps[h][0], 40) / 40.0
                    if h not in new or c < new[h][0]: new[h] = (c, g)
            steps.append(new)
            best = new
        last = len(gaps) - 1
        if last not in best:
            print(f, "does not fit:", len(lot), "pieces,", len(gaps), "pauses")
            continue
        ends = [last]
        for new in reversed(steps): ends.append(new[ends[-1]][1])
        ends.reverse()
        level = np.sqrt((x[np.repeat(~quiet, hop).nonzero()[0]] ** 2).mean())
        for k, g, h, w in zip(lot, ends, ends[1:], want):
            a, b = max(gaps[g][1] - 3, gaps[g][0]) * hop, min(gaps[h][0] + 7, gaps[h][1]) * hop
            y = x[a:b] * (0.13 / level)
            fade = np.linspace(0, 1, hop)
            y[:hop] *= fade
            y[-hop:] *= fade[::-1]
            save("%s/%s/%s.wav" % (folder, lang, k), np.tanh(y * 1.05))
            if not 0.6 < (gaps[h][0] - gaps[g][1]) / w < 1.6: print(f, k, "%.2f s, expected %.2f" % ((gaps[h][0] - gaps[g][1]) / 100, w / 100))
    print("missing:", [k for k in p if not os.path.exists("%s/%s/%s.wav" % (folder, lang, k))])


def check(lang, folder, only):
    """Each piece twice with a pause between, as very short ones are not understood otherwise."""
    p = pieces(lang)
    head = 'header = "Authorization: Bearer %s"\n' % os.environ["MISTRAL_STUDIO_API_KEY"]
    def one(k):
        x = sound("%s/%s/%s.wav" % (folder, lang, k))
        hush = np.zeros(RATE // 2, np.float32)
        t = "%s/%s_%s.check.wav" % (folder, lang, k.replace(" ", "_"))
        save(t, np.concatenate([hush, x, hush, x, hush]))
        for _ in range(3):
            r = subprocess.run(["curl", "-sS", "-m", "60", "-K", "-", API + "audio/transcriptions", "-F", "model=voxtral-mini-latest", "-F", "language=" + lang[-2:], "-F", "file=@" + t], input=head, capture_output=True, text=True)
            try: heard = json.loads(r.stdout)["text"]
            except (ValueError, KeyError): heard = "?? " + r.stdout[:80]; continue
            break
        os.remove(t)
        return k, heard
    bad = []
    with ThreadPoolExecutor(12) as pool:
        for k, heard in pool.map(one, [k for k in p if (not only or k in only) and os.path.exists("%s/%s/%s.wav" % (folder, lang, k))]):
            if spelled(p[k], lang) not in spelled(heard, lang):
                bad.append(k)
                print("%-14s %-28s heard: %s" % (k, p[k], heard))
    print(len(bad), "to look at:", " ".join(json.dumps(k) for k in bad))


def pack(lang, folder):
    """A line of JSON {key: [text, first byte, bytes]}, then the Ogg files one after the other."""
    p = pieces(lang)
    def ogg(k): return subprocess.run(["ffmpeg", "-v", "error", "-i", "%s/%s/%s.wav" % (folder, lang, k), "-ar", "32000", "-c:a", "libvorbis", "-q:a", "2", "-map_metadata", "-1", "-f", "ogg", "-"], capture_output=True, check=True).stdout
    with ThreadPoolExecutor(8) as pool: data = dict(zip(p, pool.map(ogg, p)))
    index, at = {}, 0
    for k in p:
        index[k] = [p[k], at, len(data[k])]
        at += len(data[k])
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "voice")
    os.makedirs(out, exist_ok=True)
    with open("%s/%s.voice" % (out, lang), "wb") as f:
        f.write(json.dumps(index, ensure_ascii=False, separators=(",", ":")).encode() + b"\n")
        for k in p: f.write(data[k])
    print(len(p), "pieces, %.1f MB" % (at / 1e6))


if __name__ == "__main__":
    if len(sys.argv) < 4: sys.exit(__doc__)
    what, lang, folder, only = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
    os.makedirs(folder, exist_ok=True)
    {"texts": lambda: texts(lang, folder, only), "speak": lambda: speak(lang, folder), "cut": lambda: cut(lang, folder), "check": lambda: check(lang, folder, only), "pack": lambda: pack(lang, folder)}[what]()

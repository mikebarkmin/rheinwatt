"""The drum and bass songs and their band. How it is written: see tools/compose.py, modern_part and rows.
A bar of 16 steps at the 88 beats of the legs is two bars of drum and bass at 176: kick on 0, snare on 2, 6, 10 and 14."""
STATION = dict(station="Tunnel 176", mhz=104.1, line="Drum and Bass unter der Stadt", colour="b6f03c")
K = "kick"; D = "drums"; T = "tones"; L = "lead"
BAND = dict(
    kits=["drumbass", "techno"], accent=["crash", "impact"], gain=1.5, filter=[5000, 10000, 15000, 18000], early=False,
    instruments={**{n: (K, s, "", d, 0) for n, s, d in (("kick", "bkick", 0), ("soft", "soft", -3))},
                 **{n: (D, s, "", d, 0) for n, s, d in (("bsnare", "bsnare", -.5), ("ghost", "bghost", 5), ("snare", "bsnare", -3), ("clapa", "clapa", -5), ("clapb", "clapb", -5), ("hata", "bhat", 2), ("hatb", "hata", 2), ("open", "bopen", 0), ("ride", "bride", 2), ("shake", "shake", 4), ("rim", "rim", -2), ("crash", "crash", -4), ("fall", "fall", -4), ("impact", "impact", -5))},
                 "back": (D, "back", "", -6, -1), "rise": (D, "rise", "", -5, -1),
                 "bass": ("bass", "deep", "", -2, .04), "growl": ("bass", "growl", "", -3, .05), "reese": ("bass", "reese", "", -3, .10),
                 "stab": (T, "stab", "", -5, .2), "pad": (T, "pad", "", -5, .6), "strings": (T, "strings", "", -6, .5), "choir": (T, "choir", "", -6, .5), "tines": (T, "tines", "", -5, .3), "piano": (T, "piano", "", -6, .3), "arp": (T, "pluck", "", -4, .2),
                 "super": (L, "super", "", -3, .16), "glass": (L, "glass", "", 2, .25), "pluck": (L, "pluck", "", 2, .2), "square": (L, "square", "", -3, .1), "lead2": (L, "super", "", -3, .16)},
    roles=dict(bass="reese", calm_bass="reese", sub="bass", chop="tines", hits="stab", arp="arp", calm_arp="tines", soft="pluck", voice="super", calm="glass", more="lead2"),
    loud=dict(bass=(-7, 0, 0, 0, 0), sub=(0, 0, -2, -2, -2), chop=(0, -4, -3, -3, -3), hits=(0, -4, -2, -2, -2), arp=(-2, -5, -4, -5, -4), pad=(0, -3, -4, -5, -4), voice=(0, -1, 0, 1, 0)),
    fast_bass="r--r-r--r--r-ra-",
    drums=[[("soft", "x---------x-----", -3, "CBS+"), ("shake", "x-x-x-x-x-x-x-x-", -6), ("rim", "--x-------x-----", -6)],
           [("kick", "X----x--X----X--", -1), ("bsnare", "--X---X---X---X-", -4), ("hat", "x-x-x-x-x-x-x-x-", -1), ("ghost", "-------x-x------/---x---x-------x", -2, "+")],
           [("kick", "X----X--X----X--/X--x-X--X----X--", 0), ("bsnare", "--X---X---X---X-", 0), ("hat", "XxXxXxXxXxXxXxXx", -1), ("ghost", "-------x-x-x---x/---x-x-x---x-x-x", 0), ("ride", "X-X-X-X-X-X-X-X-", -3, "CS")],
           [("kick", "X--X-X--X--X-X-x", 0), ("bsnare", "--X---X---X---X-", 1), ("hat", "XxxxXxxxXxxxXxxxXxxxXxxxXxxxXxxx", -2), ("ghost", "---x-x-x---x-x-x", 1), ("ride", "XxXxXxXxXxXxXxXx", -2), ("open", "-X---X---X---X--", -4, "CS")],
           [("kick", "X--X----X-X-----", 0), ("bsnare", "----X-------X---", 1), ("hat", "XxXxXxXxXxXxXxXx", 0), ("ghost", "-------x-x-----x", 1), ("ride", "X-X-X-X-X-X-X-X-", -2, "CS")]],
    rest=[("soft", "X-------X-------", -2), ("shake", "x-X-x-X-x-X-x-X-", -1), ("rim", "--x---x---x---x-", -3)],
    fills=[dict(bsnare="x-xxxxXXXXXX-XXX", kick="X---X---"), dict(bsnare="X--X--X--X--X-XX", ghost="-xx-xx-xx-xx-x--", kick="X-----X-"), dict(kick="X-XX-X--", bsnare="------XX", open="X-------"), dict(bsnare="X-X-XXXX", kick="X--X----", open="------X-"), dict(bsnare="--X-XX-X", ghost="-x-x--x-", kick="X--X--X-")],
    small=[dict(ghost="xxXX"), dict(bsnare="--xX")])
SONGS = [
    # a dark roller: the train under the city
    dict(name="Wehrhahnlinie", artist="Wattwerk Süd", art="tunnel", key="Fm", tune=65, form="VCVCBSCC", pad="choir", bass_by="reese", voice="square", soft="glass", early=True,
         V="Fm|Fm|Db|Eb", C="Db|Eb|Fm|Ab", B="Bbm|Fm|Db|Cm", arp="0---2---3---2---", stab="------X-------X-", hits="X--X------------", bass="r-----r---r--ra-", bass2="r--r--r---r-f-a-",
         v="0:6 r:2 4:6 r:2 | 2:6 r:2 0:8 | r:4 5:4 4:2 2:6 | 1:6 r:2 3:4 r:4",
         c="9:6 7:2 5:8 | 6:4 8:4 10:8 | 11:6 9:2 7:4 9:4 | 11:8 9:4 r:4",
         b="10:12 7:4 | 9:12 r:4 | 7:4 9:4 12:8 | 11:6 8:2 6:8"),
    # liquid: warm chords, a voice that floats
    dict(name="Nebel über Lank", artist="Lady Nabendynamo", art="river", key="Dm", tune=62, form="VCVBCSCC", pad="strings", bass_by="bass", voice="pluck", soft="glass", chop_by="piano", arp_by="tines",
         V="Dm9|Bbmaj7|Gm9|Am7", C="Bbmaj7|C|Dm9|Fmaj7", B="Gm7|Am7|Bbmaj7|C", arp="0-2-4-3-5-3-4-2-", stab="X-----x-----X---", hits="------X---------", bass="r-------r---f-a-", bass2="r-----r-o---f-a-",
         v="4:8 6:4 4:4 | 5:12 r:4 | 3:4 5:4 7:8 | 6:8 4:4 r:4",
         c="11:10 9:2 7:4 | 8:12 6:4 | 9:6 11:2 13:8 | 11:4 9:4 8:8",
         b="10:8 9:4 7:4 | 8:12 r:4 | 9:8 11:4 12:4 | 13:12 r:4"),
    # jump-up: cheeky, short, all elbows
    dict(name="Blitzampel", artist="DJ Unterlenker", art="lightning", key="Gm", tune=67, form="VVCVCBSC", pad="pad", bass_by="growl", voice="square", soft="pluck", chop_by="stab", early=True,
         V="Gm|Gm|Gm|F", C="Gm|Eb|Cm|Dm", B="Eb|F|Gm|Gm", arp="0-0---3-0-0---4-", stab="X-------X--X----", hits="--X---X---X---X-", bass="r-rr--o-r-rr--s-", bass2="rr-r--o-rr-r-fa-",
         v="0:2 r:2 0:2 r:2 2:4 r:4 | 0:2 r:2 0:2 r:2 4:4 r:4 | 0:2 r:2 0:2 r:2 2:2 4:6 | 3:4 1:4 r:8",
         c="7:2 r:2 7:2 r:2 9:4 11:4 | 12:4 11:2 9:2 7:8 | 10:2 r:2 10:2 r:2 12:4 10:4 | 11:4 8:4 6:8",
         b="9:12 7:4 | 8:12 10:4 | 11:12 9:4 | 7:8 r:8"),
    # bright and rushing, in major
    dict(name="Stromschnelle", artist="Wattwerk Süd", art="wave", key="E", tune=64, form="VCVCBSCC", pad="strings", bass_by="reese", voice="super", soft="pluck", seq_by="arp", arp_by="", low=52, seq="0-7-4-7-c-7-4-7-",
         V="E|C#m|A|B", C="A|B|C#m|G#m", B="F#m|A|E|B", arp="0-2-3-4-5-4-3-2-", stab="X-----X-----X---", hits="X-----X---X-----", bass="r---r-r---r-r-a-", bass2="r-r---r-r-r---a-",
         v="4:4 2:4 4:8 | 7:4 5:4 2:8 | 5:4 3:4 7:8 | 6:4 4:4 1:8",
         c="12:6 10:2 7:8 | 13:6 11:2 8:8 | 14:6 12:2 9:4 12:4 | 11:12 r:4",
         b="8:4 10:4 12:8 | 14:8 12:8 | 11:6 9:2 7:8 | 8:4 11:4 13:8"),
    # the jazz of the market halls before dawn
    dict(name="Großmarkt, vier Uhr", artist="Kadenz Kollektiv 90", art="record", key="C dorian", tune=60, form="VVCSVCBC", pad="strings", bass_by="bass", voice="glass", soft="pluck", chop_by="piano", swing=.14, swing16=True, early=True,
         V="Cm9|F7|Cm9|F7", C="Ebmaj7|Dm7|Gm7|Cm9", B="F7|Ebmaj7|Dm7|Gm7", arp="0--2--4--3--5-4-", stab="---X--x----X--x-", hits="X-----X--X------", bass="r--f--o-r--f-ta-", bass2="r--t--f-o--f-ta-",
         v="r:2 4:4 6:2 8:8 | 7:6 5:2 3:4 r:4 | r:2 4:4 6:2 9:6 8:2 | 7:4 9:4 5:4 r:4",
         c="11:6 9:2 13:8 | 12:6 10:2 8:8 | 11:6 8:2 10:4 13:4 | 11:4 9:4 7:4 r:4",
         b="10:4 12:4 14:8 | 13:6 11:2 9:8 | 8:4 10:4 12:8 | 13:4 11:4 8:4 r:4"),
    # wide and slow above very fast drums
    dict(name="Nachtflug", artist="Lady Nabendynamo", art="plane", key="Bm", tune=71, form="VCVCBCSC", pad="choir", bass_by="reese", voice="glass", soft="glass", echo=True,
         V="Bm|Bm|G|G", C="G|D|A|Em", B="Em|G|Bm|A", arp="0-3-2-4-3-5-4-2-", stab="X---------------", hits="X-------X-------", bass="r---------r---a-", bass2="r-------r-----a-",
         v="4:12 2:4 | 0:12 r:4 | 5:8 7:8 | 2:12 r:4",
         c="9:12 7:4 | 11:12 9:4 | 10:8 8:4 6:4 | 7:12 r:4",
         b="7:8 10:8 | 12:12 9:4 | 11:8 9:8 | 8:12 r:4"),
    # the darkest: one note, one neighbour, and the walls
    dict(name="Tunnelblick", artist="Frau Schlagloch", art="cyclist", key="E phrygian", tune=64, form="VVCVBVCS", pad="choir", bass_by="growl", voice="square", soft="glass", chop_by="stab", early=True,
         V="Em|Em|F|Em", C="Em|G|F|Em", B="Am|Am|F|F", arp="0-------3-------", stab="----------X-----", hits="X-----X-----X---", bass="r--r----r--r--r-", bass2="r--r--r-r--r--a-",
         v="0:3 0:3 r:2 1:2 0:6 | r:8 2:4 0:4 | 1:3 1:3 r:2 3:2 1:6 | 0:4 r:12",
         c="7:3 9:3 11:10 | 13:3 11:3 9:10 | 12:3 10:3 8:10 | 9:4 7:8 r:4",
         b="14:8 12:8 | 10:12 r:4 | 12:8 10:8 | 8:12 r:4"),
    # drops on a window
    dict(name="Regen in Ilverich", artist="Lady Nabendynamo", art="rain", key="Cm", tune=60, form="VCVCBCSC", pad="strings", bass_by="bass", voice="super", soft="glass", chop_by="piano", arp_by="tines",
         V="Cm|Ab|Eb|Bb", C="Ab|Bb|Gm|Cm", B="Fm|Cm|Ab|Gm", arp="0--3--2--4--3-2-", stab="X-------x--x----", hits="X---------X-----", bass="r-----f-o-----a-", bass2="r---f---o---f-a-",
         v="7:2 r:2 4:2 r:2 2:4 r:4 | 7:2 r:2 5:2 r:2 2:4 r:4 | 9:2 r:2 6:2 r:2 4:4 r:4 | 8:2 r:2 6:2 r:2 3:4 r:4",
         c="12:6 11:2 9:8 | 10:6 9:2 8:8 | 11:6 10:2 8:4 6:4 | 7:12 r:4",
         b="10:4 12:4 10:8 | 11:4 14:4 11:8 | 12:4 14:4 16:8 | 15:8 13:4 11:4"),
    # jump-up again, but proud: a chant over the crank
    dict(name="Vollgas ohne Motor", artist="DJ Unterlenker", art="gear", key="Bbm", tune=58, form="VCVCSBCC", pad="pad", bass_by="growl", voice="super", soft="square", chop_by="stab",
         V="Bbm|Bbm|Gb|Ab", C="Bbm|Db|Ab|Gb", B="Ebm|Gb|Bbm|Ab", arp="0-0-3-0-0-3-0-4-", stab="X--X--X-X--X--X-", hits="X-X---X-X-X-----", bass="r-r--r-rr-r--o--", bass2="r--r-r--r--r-oa-",
         v="0:1 r:1 0:1 r:1 4:4 3:2 2:2 r:4 | 0:1 r:1 0:1 r:1 2:4 r:8 | 5:1 r:1 5:1 r:1 7:4 5:2 2:2 r:4 | 6:4 3:4 1:4 r:4",
         c="11:4 r:2 11:2 9:4 7:4 | 13:4 r:2 13:2 11:4 9:4 | 13:4 r:2 13:2 10:4 8:4 | 12:8 9:8",
         b="14:6 12:2 10:8 | 12:6 14:2 16:8 | 14:6 11:2 9:8 | 10:8 13:8"),
    # still water in major sevenths
    dict(name="Vollmond am Latumer See", artist="Kadenz Kollektiv 90", art="moon", key="A", tune=57, form="VCVBCSVC", pad="strings", bass_by="bass", voice="glass", soft="pluck", arp_by="tines", echo=True,
         V="Amaj7|F#m7|Dmaj7|Esus4", C="Dmaj7|E|C#m7|F#m7", B="Bm7|C#m7|Dmaj7|E", arp="0-4-2-5-3-4-2-3-", stab="X-----------x---", hits="X---------------", bass="r---------f---a-", bass2="r-----r-----f-a-",
         v="6:10 4:2 2:4 | 4:10 2:2 0:4 | 5:10 3:2 7:4 | 8:12 r:4",
         c="9:4 10:4 14:8 | 13:6 11:2 8:8 | 11:4 13:4 9:8 | 12:6 11:2 9:8",
         b="8:4 10:4 12:8 | 11:4 13:4 15:8 | 14:4 12:4 16:8 | 15:8 13:4 11:4"),
    # an anthem for the last kilometre: rave piano, arms in the air
    dict(name="Flutlicht", artist="Die Flachlandbergziegen", art="speaker", key="D mixolydian", tune=62, form="VCVCBCSC", pad="strings", bass_by="reese", voice="super", soft="pluck", chop_by="piano", early=True,
         V="D|C|G|D", C="D|G|Am|C", B="Em|G|Am|C", arp="0-2-3-5-4-3-2-3-", stab="X--X--X-X--X--X-", hits="X--X--X---------", bass="r-----r-r-----a-", bass2="r--r--r-r--r--a-",
         v="0:4 2:4 4:6 r:2 | 6:4 3:4 1:6 r:2 | 3:4 5:4 7:6 r:2 | 4:4 2:4 0:6 r:2",
         c="11:4 r:2 11:2 9:4 11:4 | 12:4 r:2 12:2 10:8 | 13:4 r:2 13:2 11:4 8:4 | 10:4 8:4 6:4 r:4",
         b="8:6 10:2 12:8 | 14:6 12:2 10:8 | 11:6 13:2 15:8 | 13:8 10:8"),
    # smoky, three against four
    dict(name="Unter der Kö", artist="Kadenz Kollektiv 90", art="cassette", key="F# dorian", tune=66, form="VVCVCSBC", pad="pad", bass_by="bass", voice="pluck", soft="square", swing=.10, swing16=True, early=True,
         V="F#m7|B7|F#m7|E", C="E|C#m7|F#m7|B7", B="Amaj7|B7|C#m7|E", arp="0--3--2--4--3--5", stab="X--x--X--x--X---", hits="---X--X---------", bass="r--r--s-o--r--a-", bass2="r--s--o-r--f--a-",
         v="4:3 3:3 2:4 r:6 | 7:3 5:3 3:4 r:6 | 4:3 3:3 2:2 0:4 r:4 | 3:3 1:3 6:6 r:4",
         c="10:3 8:3 6:6 r:4 | 11:3 10:3 8:6 r:4 | 13:3 11:3 9:6 7:4 | 10:6 12:2 9:4 r:4",
         b="13:8 11:4 9:4 | 12:8 10:4 9:4 | 11:8 13:4 10:4 | 13:12 r:4"),
    # dreaming, with a sky full of small notes
    dict(name="Sternklar über Nierst", artist="Lady Nabendynamo", art="star", key="Eb", tune=63, form="VCVCBSCC", pad="strings", bass_by="reese", voice="super", soft="pluck", seq_by="glass", arp_by="", low=51, seq="0-7-c-e-g-e-c-7-",
         V="Ebmaj7|Gm7|Abmaj7|Bb", C="Abmaj7|Cm7|Bb|Gm7", B="Fm7|Abmaj7|Cm7|Bb", arp="0-2-4-5-3-5-4-2-", stab="X-------X-------", hits="X-----------X---", bass="r-------r-r---a-", bass2="r---r---r-r---a-",
         v="2:4 4:4 6:8 | 4:4 6:4 8:8 | 7:4 5:4 3:8 | 4:4 6:4 8:4 r:4",
         c="14:10 12:2 10:4 | 11:10 12:2 14:4 | 13:10 11:2 8:4 | 11:8 9:4 r:4",
         b="12:4 10:4 8:8 | 12:4 14:4 9:8 | 14:4 12:4 11:8 | 8:4 11:4 13:8"),
    # the river rises: a theme that comes down like a flood
    dict(name="Rheinpegel acht Meter", artist="Frau Schlagloch", art="bridge", key="C#m", tune=61, form="VCVCBCSC", pad="choir", bass_by="reese", voice="super", soft="square", chop_by="stab",
         V="C#m|A|C#m|B", C="C#m|B|A|G#m", B="F#m|F#m|A|B", arp="0--2--0--3--0-4-", stab="X-------X-X-----", hits="X-------X-------", bass="r-r-----r-r---a-", bass2="r-r---r-r-r---a-",
         v="r:8 4:4 2:4 | 0:8 r:8 | r:8 4:4 7:4 | 6:8 3:4 r:4",
         c="14:6 13:1 11:1 9:8 | 13:6 12:1 10:1 8:8 | 12:6 11:1 9:1 7:8 | 11:6 10:1 8:1 6:8",
         b="10:12 7:4 | 12:12 10:4 | 14:8 12:4 9:4 | 13:12 r:4"),
    # morning, dew, the long bend
    dict(name="Himmelgeister Bogen", artist="Die Flachlandbergziegen", art="tree", key="Bb", tune=58, form="VCVCSBCC", pad="pad", bass_by="bass", voice="pluck", soft="glass", chop_by="tines",
         V="Bb|Eb|Gm|F", C="Gm|F|Eb|Bb", B="Cm|Dm|Eb|F", arp="0-2-0-3-0-4-0-3-", stab="--X--X----X--X--", hits="X--X-----X------", bass="r--r--f-o-----a-", bass2="r--r--o-r--f--a-",
         v="4:3 2:3 0:4 r:6 | 5:3 3:3 0:4 r:6 | 7:3 5:3 2:4 r:6 | 6:3 4:3 1:4 r:6",
         c="9:6 7:2 12:8 | 11:6 8:2 13:8 | 12:6 10:2 14:8 | 11:6 9:2 7:8",
         b="8:12 10:4 | 9:12 11:4 | 10:12 12:4 | 11:8 13:8"),
    # the last train home, everybody sings
    dict(name="Letzte Bahn nach Krefeld", artist="Wattwerk Süd", art="tram", key="Am", tune=57, form="VCVCBCSC", pad="strings", bass_by="reese", voice="super", soft="pluck", chop_by="piano",
         V="Am|Em|F|C", C="F|C|G|Am", B="Dm|F|C|G", arp="0-3-2-3-4-3-2-3-", stab="X---X--X----X---", hits="X--X----X--X----", bass="r-----r--r--r-a-", bass2="r-r--r--r-r-f-a-",
         v="7:6 8:2 9:4 r:4 | 8:6 9:2 6:4 r:4 | 7:6 8:2 9:4 r:4 | 6:6 4:2 2:4 r:4",
         c="14:4 14:2 12:2 16:8 | 16:4 15:2 13:2 11:8 | 13:4 13:2 11:2 15:8 | 14:4 11:4 9:4 r:4",
         b="10:8 12:4 14:4 | 16:8 14:4 12:4 | 11:8 13:4 16:4 | 15:12 r:4"),
]

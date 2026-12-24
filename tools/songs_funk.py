"""The funk songs and their band. How it is written: see tools/compose.py, modern_part and rows.
A song can bring its own drums with `groove`; it names what differs from the band. Horns answer where the tune takes a breath."""
STATION = dict(station="Radio Kurbelwelle", mhz=107.3, line="Funk, Soul und runde Tritte", colour="ffb02e")
D = "drums"; T = "tones"; L = "lead"


def groove(kick, snare, hat, ghost="", more=(), kick2="", open_="", calm=None, rest=None):
    """The five efforts of a groove. kick and kick2 (pushing and more): "one/two" by turns; more: rows that join when it gets livelier."""
    none = "-" * 16; k2 = kick2 or kick; plain = snare.replace("o", "-"); ghost = ghost or none; hat = hat or none
    return dict(drums=[
        calm or [("kick", "x-------------x-/x---------x-----", -5, "CBS+"), ("stick", "----x-------x---" if snare[4] != "-" else "--------x-------", -3), ("pedal", "----x-------x---", -4), ("shake", "x-X-x-X-x-X-x-X-", -6, "CS")],
        [("kick", kick, -3), ("snare", plain, -4), ("ghost", ghost, -4, "CBS+"), ("hat", hat, -3.5)] + [(n, p, d - 4, w) for n, p, d, w in more],
        [("kick", k2, -1), ("snare", plain, -1), ("ghost", ghost, 0), ("hat", hat, -.5)] + ([("open", open_, -2)] if open_ else []) + [(n, p, d, w) for n, p, d, w in more],
        [("kick", "X-x-X--xX-x-X-x-/X-x-X-x-X--xX-x-", 0), ("snare", "--X---X---X---X-", 0), ("ghost", "---x-x-x---x-x-x", 0), ("hat", "XxxxXxxxXxxxXxxx", 0), ("open", "-X---X---X---X--", -5, "CS"), ("tamb", "X-X-X-X-X-X-X-X-", -4, "CBS"), ("clap", "--X---X---X---X-", -4, "CS")],
        [("kick", k2, 0), ("snare", plain, 0), ("ghost", ghost, 1), ("hat", hat, 1), ("open", "--------------X-", -2), ("tamb", "x-X-x-X-x-X-x-X-", -2, "CBS")] + [(n, p, d, w) for n, p, d, w in more]],
        rest=rest or [("kick", "X-------X-----x-", -3), ("stick", "----x-------x---", 0), ("conga", "x-xx-xx-x-xx-xx-", -1), ("shake", "xxXxxxXxxxXxxxXx", -1), ("hat", "x---x---x---x---", -3)])


POCKET = groove("X--x------x-----/X-x----x--x-----", "----X-------X---", "XxXxXxXxXxXxXxXx", "-------x-x-----x", [("tamb", "----x-------x---", -2, "CS"), ("conga", "--x--xx---x--xx-", -3, "+")], "X--x---x--x--x--/X-x----x--x-----", "--------------X-")
NASTY = groove("X--X------X--x--/X--X--x---X-----", "----X-------X--x", "X-xxX-xxX-xxX-xx", "--x----x-x----x-", [("cow", "X---X---X---X---", -4, "CS")], "X--X--x---X--X--/X--X--x-x-X-----", "------X---------")
SOUL = groove("X-----x-X-x-----/X-----x-X-----x-", "----X-------X---", "X-X-X-X-X-X-X-X-", "-------x-------x", [("tamb", "--x---x---x---x-", 0, "CBS+"), ("clap", "----x-------x---", -4, "C")], "X-x---x-X-x---x-", "")
MOTOR = groove("X-------X-------", "X---X---X---X---", "X-x-X-x-X-x-X-x-", "--------------xx", [("tamb", "X-X-X-X-X-X-X-X-", -2, "CBS+")], "X-----x-X-----x-", "")
DISCO = groove("X---X---X---X---", "----X-------X---", "x-x-x-x-x-x-x-x-", "", [("open", "--X---X---X---X-", -2, "VCBS"), ("clap", "----X-------X---", -3, "CS"), ("conga", "x--x--xx--x--xx-", -4, "+")], "X---X---X---X-x-", "")
LATIN = groove("X--x--X-X--x--X-", "------------X---", "x-x-x-x-x-x-x-x-", "", [("conga", "x-xXx-xxx-xXx-Xx", 0, "VCBS"), ("cow", "X-x-X-xxX-x-X-xx", -4, "CS"), ("stick", "X--X--X---X-X---", -1, "VCBS"), ("shake", "xxXxxxXxxxXxxxXx", -1, "CBS+")], "X--x--X-X--x--X-", "----------X-----",
               calm=[("kick", "x--x--x-x--x--x-", -7, "CBS+"), ("stick", "x--x--x---x-x---", -5), ("conga", "--x---x-x-x---xx", -7, "CBS+"), ("shake", "x-X-x-X-x-X-x-X-", -5)])
PARADE = groove("X--X--X-X--X-X--", "--------------x-", "", "", [("floor", "X-----X-X-----x-", -5, "VCBS"), ("snare", "X-xXx-Xxx-XxX-xx/X-xXx-XxX-X-Xxxx", -4, "VCBS"), ("tamb", "x-X-x-X-x-X-x-X-", -1, "CBS+")], "X--X--X-X--X-X--", "",
                calm=[("kick", "x--x--x-x-------", -6, "CBS+"), ("snare", "o-oxo-oxo-oxo-oo", -7), ("tamb", "--x---x---x---x-", -7, "CS")])
SWAMP = groove("X-------x-X-----/X-----x---X-----", "--------X-------", "X-x-X-x-X-x-X-xx", "---x--x-----x--x", [("cow", "----x-------x---", -5, "CS"), ("tamb", "--------x-------", 0, "CBS+")], "X--x----x-X--x--/X--x--x---X-----", "--------------X-",
               calm=[("kick", "x---------x-----", -5, "CBS+"), ("stick", "--------x-------", -3), ("pedal", "x---x---x---x---", -5), ("shake", "--x---x---x---x-", -6, "CS")])
BROKEN = groove("X--X----X-----x-/X-----X--X------", "----X--X-----X--", "xxXxxXxxXxxXxxXx", "-x--------x----x", [("rim", "--x-------x--x--", 0, "CBS+"), ("shake", "x-X-x-X-x-X-x-X-", -1, "CS")], "X--X----X-X---x-/X--x--X--X------", "----------X-----")

BAND = dict(
    kits=["funk", "rock", "techno"], accent=["crasha"], gain=1.5, filter=[9000, 13000, 17000, 18000], early=True,
    # name: (bus, sound, take, dB, seconds to fade; -1: lasts as long as the note)
    instruments={**{n: (D, n, "", d, 0) for n, d in (("kicka", -4), ("kickb", -4), ("snarea", -2), ("snareb", -2), ("ghosta", 4), ("ghostb", 4), ("stick", 0), ("hata", 2), ("hatb", 2), ("pedal", 1), ("half", -2), ("open", -4), ("crasha", -6), ("ride", -1), ("bell", -3), ("tomh", -3), ("tomm", -3), ("floor", -2), ("tamb", 4), ("clapa", -4), ("clapb", -4), ("congaa", 1), ("congab", 1), ("congac", 1), ("cow", -2), ("rim", 0), ("shake", 4))},
                 "soft": (D, "kicka", "", -7, 0), "kick": (D, "kicka", "", -4, 0), "snare": (D, "snarea", "", -3, 0), "impact": (D, "crashb", "", -8, 0), "crash": (D, "crasha", "", -7, 0), "fall": (D, "splash", "", -8, 0), "rise": (D, "back", "", -8, -1), "back": (D, "back", "", -7, -1),
                 "bass": ("bass", "slap", "", 1, .04), "finger": ("bass", "finger", "", 0, .06), "reese": ("bass", "finger", "", -1, .1),
                 "gtr": (T, "gtr", "", 0, .06), "clav": (T, "clav", "", -3, .06), "stab": (T, "horn", "", -11, .08), "horn": (T, "horn", "", -7, .07), "pad": (T, "organ", "", -10, .2), "organ": (T, "organ", "", -10, .2), "strings": (T, "strings", "", -8, .4), "tines": (T, "tines", "", -4, .3), "clean": (T, "clean", "", -4, .3), "piano": (T, "piano", "", -5, .25),
                 "sax": (L, "sax", "", -4, .10), "trumpet": (L, "horn", "", -4, .10), "keys": (L, "tines", "", 1, .25), "guitar": (L, "clean", "", 1, .25), "wah": (L, "clav", "", 0, .08), "lead2": (L, "horn", "", -6, .10)},
    roles=dict(bass="bass", calm_bass="finger", chop="gtr", hits="horn", arp="clav", calm_arp="tines", soft="keys", voice="sax", calm="guitar", more="lead2"),
    loud=dict(bass=(-4, -2.5, -.5, .5, 0), chop=(0, -4, -1, 0, 0), hits=(0, -4, -1, 1, 0), arp=(-3, -5, -3, -4, -2), pad=(1, -5, -5, -5, -4), voice=(0, -2, -.5, 2, .5)),
    fills=[dict(snare="X-xX-xXX", kick="X---X---"), dict(tomh="XX------", tomm="--XX----", floor="----XX-X", kick="X---X---"), dict(snare="X--X--X-", kick="-XX-XX--", open="------X-"), dict(snare="x-xx-xX-", floor="------XX", kick="X--X----"), dict(snare="X--X--XX", tomm="-x--x---", kick="X--X--X-")],
    small=[dict(snare="--xX"), dict(open="--X-"), dict(ghost="xx-x", snare="--X-"), {}], **POCKET)

RITA, ONKEL, LUFT, SENF, GISELA, SPEICHE = "Rita Ritzel & the Cranks", "Onkel Drehmoment", "Blaskapelle Luftdruck", "Die Mostertbrüder", "Gisela Gangschaltung", "Los Speichos"

SONGS = [
    # tight, two chords, the riff on the one
    dict(name="Runder Tritt", artist=RITA, art="gear", key="E dorian", tune=64, form="VCVCBSCC", pad="organ", swing16=True, swing=.16, groove=POCKET,
         V="Em7|A7|Em7|A7", C="G|A7|Em7|Em7|G|A7|Em7|D", B="Bm7|A7|G|A7",
         arp="0--2-0-3--2-0-2-", stab="--x-X--x--x-X---", hits="--------------x---------X-xX----", bass="r--o-r-.r--s-a-.", bass2="r--r-o-.r-rf-sa-",
         v="r:2 4:1 4:1 6:2 4:2 2:2 0:2 r:4 | r:2 2:1 2:1 3:2 2:2 0:4 r:4 | r:2 4:1 4:1 6:2 7:2 6:2 4:2 r:4 | 5:3 3:1 2:4 r:8 | r:2 4:1 4:1 6:2 4:2 2:2 0:2 r:4 | r:2 2:1 2:1 3:2 5:2 7:4 r:4 | r:2 7:1 7:1 9:2 7:2 6:2 4:2 r:4 | 5:2 3:2 2:2 3:6 r:4",
         c="9:3 9:3 11:6 r:4 | 10:3 9:3 7:2 r:8 | 7:3 9:3 11:4 9:2 7:4 | 6:4 4:4 r:8 | 9:3 9:3 11:4 13:6 | 12:3 10:3 9:2 r:8 | 11:2 9:2 7:4 r:2 7:2 9:4 | 8:4 10:4 r:8",
         b="4:6 6:2 8:8 | 7:6 5:2 3:8 | 6:4 9:4 11:8 | 10:6 9:2 7:8"),
    # sixties soul, tambourine and organ
    dict(name="Senf und Sonne", artist=SENF, art="sun", key="A mixolydian", tune=57, form="VVCVCBCS", pad="organ", groove=SOUL, chop_by="piano", soft="guitar",
         V="A7|A7|D|A7", C="D|Em7|A7|A7|D|Em7|G|G", B="Bm7|D|Em7|G",
         arp="0-2-3-2-0-2-3-2-", stab="--X---X---X---X-", hits="--------------xx--------X--X----", bass="r--rf-o-r--rt-f-", bass2="r-rrf-o-r-rrt-a-",
         v="4:2 r:2 4:2 5:2 7:4 r:4 | 6:2 5:2 4:2 2:4 r:6 | 3:2 r:2 3:2 5:2 7:4 r:4 | 6:2 4:2 2:2 0:4 r:6 | 4:2 r:2 4:2 5:2 7:4 r:4 | 6:2 7:2 9:2 7:4 r:6 | 10:3 7:3 5:2 3:4 r:4 | 4:3 2:3 0:4 r:6",
         c="7:4 10:4 12:6 r:2 | 11:3 10:3 8:4 r:6 | 9:4 7:2 9:2 11:6 r:2 | 9:3 7:3 4:2 r:8 | 7:4 10:4 12:4 14:4 | 13:3 11:3 10:4 r:6 | 10:4 8:4 13:6 r:2 | 12:2 10:2 8:4 r:8",
         b="8:6 7:2 5:8 | 7:6 5:2 3:8 | 6:4 8:4 11:8 | 10:4 8:4 6:8"),
    # a street parade over the market
    dict(name="Carlsplatz", artist=LUFT, art="houses", key="F mixolydian", tune=65, form="VCVCSBCC", pad="organ", groove=PARADE, voice="trumpet", soft="trumpet", chop_by="piano", swing16=True, swing=.22,
         V="F7|F7|Bb|F7", C="Bb|F7|Cm7|F7|Bb|F7|Eb|Cm7", B="Eb|Bb|Cm7|F7",
         arp="0-2-3-0-2-3-0-2-", stab="X--X--X---X-X---", hits="------------X-X-------------X--X", bass="r-----f-o-f-r-a-", bass2="r--r--f-o--o-fa-",
         v="0:2 2:2 4:2 r:1 4:1 5:2 4:2 r:4 | 6:2 5:2 4:2 r:1 2:1 0:4 r:4 | 5:2 5:2 7:2 r:1 7:1 5:2 3:2 r:4 | 4:2 2:2 1:2 0:6 r:4 | 0:2 2:2 4:2 r:1 4:1 7:4 r:4 | 9:2 7:2 6:2 r:1 4:1 2:4 r:4 | 7:2 7:2 5:2 r:1 5:1 3:2 5:2 r:4 | 4:2 2:2 1:2 0:6 r:4",
         c="7:2 r:2 7:2 10:2 7:4 r:4 | 9:2 r:2 9:2 7:2 4:4 r:4 | 8:2 r:2 8:2 10:2 11:4 r:4 | 9:2 8:2 7:6 r:6 | 7:2 r:2 10:2 12:2 10:4 r:4 | 11:2 r:2 9:2 7:2 9:4 r:4 | 10:3 8:3 6:4 r:6 | 8:2 10:2 11:6 r:6",
         b="6:3 8:3 10:6 r:4 | 10:3 7:3 5:6 r:4 | 8:3 6:3 4:2 6:2 8:4 r:2 | 9:3 7:3 9:2 11:8"),
    # strings and octaves under the mirror ball
    dict(name="Kö bei Nacht", artist=GISELA, art="neon", key="F", tune=53, form="VCVCBCSC", pad="strings", groove=DISCO, voice="sax", soft="keys",
         V="Dm7|Dm7|Gm7|C7", C="Bbmaj7|C7|Am7|Dm7|Bbmaj7|C7|F|F", B="Gm7|Am7|Bbmaj7|C7",
         arp="0-2-3-4-3-2-3-4-", stab="--x-x-X---x-x-X-", hits="------------------------X-x-X---", bass="r-o-r-o-r-o-r-a-", bass2="r-oor-oor-oor-a-",
         v="5:3 4:3 2:4 r:6 | 2:2 4:2 5:2 7:6 r:4 | 8:3 7:3 5:4 r:6 | 6:2 4:2 3:2 1:6 r:4 | 5:3 4:3 2:4 r:6 | 2:2 4:2 5:2 9:6 r:4 | 8:3 10:3 8:2 7:4 r:4 | 6:3 8:3 4:6 r:4",
         c="9:4 10:2 12:6 r:4 | 11:3 10:3 8:4 r:6 | 9:4 8:2 11:6 r:4 | 9:3 7:3 5:4 r:6 | 9:4 10:2 14:6 r:4 | 13:3 11:3 10:4 r:6 | 9:2 11:2 14:8 r:4 | 11:4 9:4 r:8",
         b="8:6 10:2 12:8 | 11:6 9:2 8:8 | 7:6 9:2 10:8 | 11:4 13:4 15:8"),
    # fairground boogie, everything hops
    dict(name="Rheinkirmes", artist=RITA, art="star", key="D mixolydian", tune=62, form="VCVCSBCC", pad="organ", groove=NASTY, swing16=True, swing=.30, soft="wah",
         V="D7|D7|C|G", C="G|D7|C|D7|G|D7|Am7|C", B="Em7|G|Am7|C",
         arp="0-0-2-0-3-0-2-3-", stab="---x--X----x--X-", hits="--------------X---------X-xX--x-", bass="r-.rr-o-r-.rs-o-", bass2="r-orr-o-r-orf-a-",
         v="0:1 r:1 0:1 2:2 r:1 4:2 2:2 0:2 r:4 | 6:3 4:3 2:2 r:8 | 6:1 r:1 6:1 8:2 r:1 6:2 3:2 1:2 r:4 | 3:3 5:3 7:2 r:8 | 0:1 r:1 0:1 2:2 r:1 4:2 2:2 0:2 r:4 | 6:3 7:3 9:2 r:8 | 10:1 r:1 10:1 8:2 r:1 6:2 8:2 6:2 r:4 | 5:3 3:3 0:4 r:6",
         c="10:3 10:1 r:2 10:2 12:4 r:4 | 11:3 9:3 7:4 r:6 | 8:3 8:1 r:2 8:2 10:4 r:4 | 9:3 7:3 4:4 r:6 | 10:3 10:1 r:2 12:2 14:4 r:4 | 13:3 11:3 9:4 r:6 | 11:2 10:2 8:2 11:6 r:4 | 10:4 8:4 r:8",
         b="8:4 7:4 5:8 | 7:4 10:4 12:8 | 11:4 10:4 8:8 | 10:4 8:4 13:8"),
    # minor and warm, congas in front
    dict(name="Flammkuchen", artist=SPEICHE, art="palm", key="Gm", tune=55, form="VCVCBSCC", pad="organ", groove=LATIN, chop_by="piano", soft="guitar", voice="trumpet",
         V="Gm7|Cm7|Gm7|Cm7", C="Ebmaj7|F|Gm7|Gm7|Ebmaj7|F|Bb|Dm7", B="Cm7|F|Bb|Ebmaj7",
         arp="0--3--2-4--3--2-", stab="X--X--X---X-X---", hits="------------------------X--X--X-", bass="r-----f-----o-r-", bass2="r--r--f-r--r--o-",
         v="r:3 7:3 7:2 9:2 7:2 r:4 | r:3 7:3 5:2 3:4 r:4 | r:3 7:3 7:2 9:2 11:2 r:4 | 10:3 9:3 7:2 r:8 | r:3 11:3 11:2 9:2 7:2 r:4 | r:3 10:3 9:2 7:4 r:4 | r:3 9:3 7:2 6:2 4:2 r:4 | 5:3 3:3 7:2 r:8",
         c="12:3 11:3 9:2 11:4 r:4 | 10:3 13:3 10:2 8:4 r:4 | 11:3 9:3 7:2 9:4 r:4 | 7:2 6:2 4:4 r:8 | 12:3 14:3 12:2 11:4 r:4 | 13:3 10:3 13:2 15:4 r:4 | 13:3 11:3 9:2 11:4 r:4 | 10:3 8:3 11:4 r:6",
         b="10:6 9:2 7:8 | 8:6 10:2 13:8 | 13:6 11:2 9:8 | 11:4 9:4 7:8"),
    # sand between the chainrings
    dict(name="Freibad Lörick", artist=SPEICHE, art="wave", key="Bb", tune=58, form="VVCVCBCS", pad="strings", groove=dict(LATIN, rest=SOUL["rest"]), voice="guitar", soft="keys",
         V="Bbmaj7|Gm7|Cm7|F7", C="Ebmaj7|F7|Dm7|Gm7|Ebmaj7|F7|Bbmaj7|Bbmaj7", B="Cm7|Dm7|Ebmaj7|F7",
         arp="0-3-2-4-3-2-4-3-", stab="--x---x---x--x--", hits="--------------------------X-x---", bass="r--r--o---f-r---", bass2="r--r--o-r-f-o-a-",
         v="4:2 4:2 r:2 2:2 4:4 r:4 | 5:2 4:2 r:2 2:2 0:4 r:4 | 1:2 3:2 r:2 5:2 7:4 r:4 | 6:3 4:3 3:2 1:4 r:4 | 4:2 4:2 r:2 6:2 9:4 r:4 | 7:2 5:2 r:2 4:2 2:4 r:4 | 3:2 5:2 r:2 7:2 8:4 r:4 | 6:3 8:3 4:4 r:6",
         c="9:3 7:3 10:6 r:4 | 11:3 10:3 8:6 r:4 | 9:3 8:3 6:6 r:4 | 7:2 5:2 4:4 r:8 | 9:3 10:3 12:6 r:4 | 13:3 11:3 10:6 r:4 | 11:3 9:3 7:2 9:4 r:4 | 7:8 r:8",
         b="8:4 7:4 5:8 | 6:4 8:4 9:8 | 10:4 9:4 7:8 | 8:4 10:4 11:8"),
    # cartwheels: boogie in minor with handclaps
    dict(name="Radschläger", artist=GISELA, art="cyclist", key="Bm", tune=59, form="VCVCBSCC", pad="strings", groove=DISCO, soft="wah", voice="sax",
         V="Bm7|Bm7|Em7|Em7", C="G|A|Bm7|D|G|A|F#m7|Bm7", B="Em7|F#m7|G|A",
         arp="0-0-3-0-2-0-3-2-", stab="x-X-x-X-x-X-xxX-", hits="--------------X---------X--X--X-", bass="r--rr-o-r--rs-o-", bass2="r-o-r-o-r-orr-a-",
         v="0:2 0:2 r:1 0:1 2:2 4:4 r:4 | 6:2 4:2 r:1 4:1 2:2 0:4 r:4 | 3:2 3:2 r:1 3:1 5:2 7:4 r:4 | 5:2 3:2 r:1 2:1 3:2 0:4 r:4 | 7:2 7:2 r:1 7:1 6:2 4:4 r:4 | 6:2 4:2 r:1 6:1 7:2 9:4 r:4 | 10:2 9:2 r:1 7:1 9:2 7:4 r:4 | 5:2 7:2 3:4 r:8",
         c="9:4 11:2 12:2 9:4 r:4 | 10:4 8:2 10:2 8:4 r:4 | 9:4 7:2 9:2 11:4 r:4 | 9:3 11:3 13:4 r:6 | 14:4 12:2 11:2 9:4 r:4 | 13:4 10:2 8:2 10:4 r:4 | 11:4 10:2 8:2 6:4 r:4 | 7:3 4:3 7:4 r:6",
         b="10:3 9:3 7:2 5:8 | 11:3 10:3 8:2 6:8 | 12:3 9:3 11:2 7:8 | 13:3 10:3 8:2 10:8"),
    # slow, greasy and late
    dict(name="Reibekuchen um Mitternacht", artist=ONKEL, art="moon", key="C dorian", tune=60, form="VVCVCSBC", pad="organ", groove=SWAMP, swing16=True, swing=.24, soft="wah", voice="guitar", hits_by="horn",
         V="Cm7|Cm7|Cm7|F7", C="Eb|F7|Cm7|Cm7|Eb|F7|Gm7|Bb", B="Gm7|F7|Eb|Bb",
         arp="0-----2-3---2-0-", stab="----x-------X---", hits="x-------------------------X-x---", bass="r--.--rs-.r---s-", bass2="r--.r-rs-.r-f-a-",
         v="r:6 4:1 6:1 7:2 6:2 4:4 | r:6 4:1 3:1 2:2 0:6 | r:6 4:1 6:1 7:2 9:2 7:4 | r:4 7:2 5:2 3:4 r:4 | r:6 4:1 6:1 7:2 6:2 4:4 | r:6 2:1 3:1 4:2 6:6 | r:6 9:1 7:1 6:2 4:2 2:4 | r:4 2:2 3:2 0:4 r:4",
         c="9:6 8:2 6:4 r:4 | 7:6 5:2 9:4 r:4 | 11:4 9:2 7:2 6:4 r:4 | 4:2 6:2 7:4 r:8 | 9:6 11:2 13:4 r:4 | 12:6 10:2 9:4 r:4 | 11:4 10:2 8:2 6:4 r:4 | 8:4 10:4 r:8",
         b="11:8 10:4 8:4 | 9:8 7:4 5:4 | 6:8 9:4 11:4 | 10:12 8:4"),
    # Sunday morning: a choir made of organ and brass
    dict(name="Himmelgeist", artist=LUFT, art="lighthouse", key="G", tune=55, form="VCVCBCSC", pad="organ", groove=SOUL, swing=.28, chop_by="piano", arp_by="piano", soft="trumpet", voice="trumpet",
         V="G|C|G|D7|G|C|Am7|D7", C="C|G|D7|Em7|C|G|Am7|D7", B="Em7|Bm7|C|D7",
         arp="0-2-3-2-0-2-3-4-", stab="X-----X-X-----X-", hits="----------------------------X-X-", bass="r---f---r-t-f-a-", bass2="r-r-t-t-f-f-o-a-",
         v="4:4 2:2 4:2 7:6 r:2 | 5:4 7:2 5:2 3:6 r:2 | 4:4 2:2 4:2 9:6 r:2 | 8:4 6:4 r:8 | 11:4 9:2 7:2 9:6 r:2 | 10:4 9:2 7:2 5:6 r:2 | 8:4 7:2 5:2 3:4 r:4 | 4:4 6:4 r:8",
         c="10:4 12:4 14:6 r:2 | 11:4 9:4 7:6 r:2 | 8:4 10:4 11:6 r:2 | 9:4 7:4 r:8 | 10:4 12:4 14:4 16:4 | 16:6 14:2 11:6 r:2 | 12:4 10:4 8:6 r:2 | 10:4 13:4 r:8",
         b="9:8 7:8 | 8:8 11:8 | 10:6 12:2 14:8 | 13:6 11:2 10:8"),
    # the meanest riff of the station: tune, clavinet and bass in one
    dict(name="Kettenfett", artist=RITA, art="chain", key="Em", tune=52, form="VVCVCBSC", pad="organ", groove=NASTY, soft="wah", voice="sax",
         V="Em7|Em7|Am7|Em7", C="C|D|Em7|Em7|C|D|G|Bm7", B="Am7|Em7|C|D",
         arp="0-0-3-2-0-0-3-4-", stab="----x--X------x-", hits="----------------------------X-X-", bass="r-r.sr-.f-s-r-a-", bass2="r-rrr-o-r-rrs-a-",
         v="7:1 r:1 7:1 r:1 6:1 7:1 r:2 4:2 6:2 r:4 | 7:1 r:1 7:1 r:1 9:1 7:1 r:2 6:2 4:2 r:4 | 10:1 r:1 10:1 r:1 9:1 10:1 r:2 7:2 9:2 r:4 | 7:2 6:2 4:4 r:8 | 7:1 r:1 7:1 r:1 6:1 7:1 r:2 4:2 6:2 r:4 | 7:1 r:1 7:1 r:1 9:1 7:1 r:2 6:2 4:2 r:4 | 12:1 r:1 12:1 r:1 10:1 9:1 r:2 7:2 5:2 r:4 | 4:2 6:2 7:4 r:8",
         c="12:3 14:3 12:2 9:4 r:4 | 13:3 15:3 13:2 10:4 r:4 | 14:3 13:3 11:4 r:6 | 9:2 11:2 7:4 r:8 | 12:3 14:3 16:2 14:4 r:4 | 15:3 17:3 15:2 13:4 r:4 | 16:3 13:3 11:4 r:6 | 13:2 11:2 10:4 r:8",
         b="10:6 12:2 14:8 | 13:6 11:2 9:8 | 12:6 9:2 7:8 | 8:4 10:4 13:8"),
    # the last tram home, round and round the circle of fifths
    dict(name="Linie 709", artist=GISELA, art="tram", key="Cm", tune=60, form="VCVCSBCC", pad="strings", groove=DISCO, soft="keys", voice="sax", arp_by="tines",
         V="Cm7|Fm7|Bb7|Ebmaj7", C="Abmaj7|Bb|Cm7|Cm7|Abmaj7|Bb|Gm7|Cm7", B="Fm7|Gm7|Abmaj7|Bb",
         arp="0-2-4-2-3-2-4-3-", stab="--X---X---X-x-X-", hits="--------------------------X-X-X-", bass="r-o-r-o-f-o-r-a-", bass2="r-oor-oof-oor-a-",
         v="4:2 r:1 4:1 r:2 2:2 0:4 r:4 | 5:2 r:1 5:1 r:2 3:2 2:4 r:4 | 3:2 r:1 3:1 r:2 5:2 6:4 r:4 | 4:4 2:4 r:8 | 7:2 r:1 7:1 r:2 6:2 4:4 r:4 | 7:2 r:1 7:1 r:2 9:2 10:4 r:4 | 8:2 r:1 8:1 r:2 6:2 5:4 r:4 | 6:4 9:4 r:8",
         c="11:6 12:2 11:4 9:4 | 10:6 8:2 6:4 r:4 | 11:6 9:2 7:4 9:4 | 7:2 6:2 4:4 r:8 | 11:6 12:2 14:4 12:4 | 13:6 10:2 8:4 r:4 | 10:6 8:2 6:4 8:4 | 7:8 r:8",
         b="12:4 10:4 9:4 7:4 | 11:4 10:4 8:4 6:4 | 9:4 11:4 12:8 | 10:4 12:4 13:8"),
    # a grin in D major, the snare on every beat
    dict(name="Frühstück in Büderich", artist=SENF, art="heart", key="D", tune=62, form="VVCVCBCC", pad="strings", groove=MOTOR, voice="trumpet", soft="guitar", chop_by="piano",
         V="D|Bm7|G|A7", C="G|A7|D|Bm7|G|A7|D|D", B="Em7|F#m7|G|A7",
         arp="0-2-0-3-0-2-0-4-", stab="----X-------X---", hits="--------------------------x-X-x-", bass="r---r-f-o---f-a-", bass2="r-r-f-f-o-o-f-a-",
         v="r:2 4:2 4:2 5:2 4:2 2:4 r:2 | r:2 4:2 5:2 4:2 2:2 0:4 r:2 | r:2 3:2 5:2 7:2 5:2 3:4 r:2 | r:2 4:2 3:2 1:6 r:4 | r:2 4:2 4:2 5:2 7:2 9:4 r:2 | r:2 9:2 7:2 5:2 4:2 5:4 r:2 | r:2 7:2 5:2 3:2 5:2 7:4 r:2 | 8:4 6:4 4:4 r:4",
         c="10:3 7:3 9:2 10:4 r:4 | 11:3 10:3 8:2 6:4 r:4 | 9:3 8:3 7:2 4:4 r:4 | 5:2 7:2 9:4 r:8 | 10:3 7:3 9:2 12:4 r:4 | 11:3 13:3 11:2 10:4 r:4 | 9:4 11:4 14:4 r:4 | 11:4 9:4 r:8",
         b="8:2 8:2 7:2 5:2 3:8 | 9:2 9:2 8:2 6:2 4:8 | 10:2 10:2 9:2 7:2 5:8 | 11:4 10:4 8:8"),
    # nothing falls where you expect it
    dict(name="Kopfsteinpflaster", artist=RITA, art="road", key="F dorian", tune=53, form="VCVCBCSC", pad="organ", groove=BROKEN, soft="keys", voice="sax",
         V="Fm7|Fm7|Bb7|Bb7", C="Ab|Bb7|Cm7|Fm7|Ab|Bb7|Eb|Cm7", B="Gm7|Cm7|Fm7|Bb7",
         arp="0--2--3-0--3--2-", stab="---X--x----X--x-", hits="------------------------X----X--", bass="r--r----o--s--f-", bass2="r--r--o--r-s--a-",
         v="4:1 r:2 4:1 r:2 6:2 7:1 r:1 6:2 r:4 | 4:1 r:2 2:1 r:2 4:2 0:1 r:1 2:2 r:4 | 5:1 r:2 5:1 r:2 7:2 9:1 r:1 7:2 r:4 | 10:3 9:3 7:2 r:8 | 7:1 r:2 7:1 r:2 9:2 11:1 r:1 9:2 r:4 | 7:1 r:2 6:1 r:2 4:2 6:1 r:1 4:2 r:4 | 5:1 r:2 3:1 r:2 5:2 7:1 r:1 9:2 r:4 | 7:3 5:3 3:2 r:8",
         c="11:5 9:3 13:4 r:4 | 12:5 10:3 9:4 r:4 | 11:5 10:3 8:4 r:4 | 7:2 9:2 11:4 r:8 | 11:5 13:3 16:4 r:4 | 14:5 12:3 10:4 r:4 | 13:5 10:3 8:4 r:4 | 10:2 8:2 11:4 r:8",
         b="8:5 10:3 12:8 | 11:5 10:3 8:8 | 9:5 11:3 14:8 | 12:5 10:3 9:8"),
    # country boots in the vegetable field
    dict(name="Kappes am Deich", artist=ONKEL, art="tree", key="G mixolydian", tune=55, form="VCVSCBCC", pad="organ", groove=POCKET, swing16=True, swing=.20, voice="guitar", soft="guitar", hits_by="horn",
         V="G7|G7|C|G7|G7|G7|F|C", C="C|F|G7|G7|C|F|Dm7|G7", B="Am7|C|F|G7",
         arp="0-3-0-2-0-3-2-0-", stab="--X-----x-X-----", hits="------------x-x-----------------", bass="r--rt-f-r--rs-f-", bass2="r-rrt-f-o-orf-a-",
         v="7:2 9:2 11:2 9:1 7:1 r:2 6:2 r:4 | 4:2 6:2 7:4 r:8 | 7:2 9:2 10:2 9:1 7:1 r:2 5:2 r:4 | 4:2 2:2 0:4 r:8 | 7:2 9:2 11:2 13:1 11:1 r:2 9:2 r:4 | 7:2 6:2 4:4 r:8 | 8:2 10:2 13:2 10:1 8:1 r:2 6:2 r:4 | 5:2 7:2 3:4 r:8",
         c="10:2 r:2 12:2 r:2 14:4 r:4 | 13:2 r:2 10:2 r:2 8:4 r:4 | 9:2 r:2 11:2 r:2 14:4 r:4 | 13:2 11:2 9:4 r:8 | 12:2 r:2 14:2 r:2 17:4 r:4 | 15:2 r:2 13:2 r:2 10:4 r:4 | 11:2 r:2 13:2 r:2 15:4 r:4 | 13:2 11:2 7:4 r:8",
         b="8:3 10:3 12:6 r:4 | 10:3 12:3 14:6 r:4 | 13:3 10:3 8:6 r:4 | 9:3 11:3 13:6 r:4"),
    # arms around shoulders, everybody sings
    dict(name="Letzte Runde", artist=SENF, art="record", key="C mixolydian", tune=60, form="VVCVCSBC", pad="organ", groove=SWAMP, swing16=True, swing=.18, voice="sax", soft="keys", chop_by="piano", arp_by="clean",
         V="C7|Am7|Dm7|Gm7", C="F|C7|Dm7|Am7|F|C7|Gm7|Gm7", B="Am7|Dm7|Bb|Gm7",
         arp="0-2-3-4-3-2-3-2-", stab="----X-------X--x", hits="----------------------------X--X", bass="r-----r-f---r-a-", bass2="r--r--f-r--r--a-",
         v="r:2 2:2 4:2 5:2 4:6 r:2 | r:2 2:2 4:2 5:2 7:6 r:2 | r:2 8:2 7:2 5:2 3:6 r:2 | r:2 4:2 3:2 1:6 r:4 | r:2 4:2 7:2 8:2 9:6 r:2 | r:2 9:2 7:2 5:2 4:6 r:2 | r:2 5:2 7:2 8:2 5:6 r:2 | r:2 4:2 6:2 3:6 r:4",
         c="10:4 10:2 9:2 7:4 5:4 | 7:4 9:4 4:4 r:4 | 8:4 8:2 7:2 5:4 3:4 | 5:4 7:4 r:8 | 10:4 10:2 12:2 10:4 7:4 | 9:4 11:4 9:4 r:4 | 10:4 10:2 8:2 6:4 8:4 | 11:6 10:2 r:8",
         b="9:8 7:4 5:4 | 8:8 10:4 12:4 | 10:8 8:4 6:4 | 8:6 10:2 11:8"),
]

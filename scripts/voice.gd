class_name Voice extends AudioStreamPlayer
## Says the important things aloud. Every sentence is put together from recordings in voice/en.voice and voice/de.voice,
## made by tools/make_voice.py: a line of JSON {key: [text, first byte, bytes]}, then one Ogg file after the other.

const LANGUAGES := {"en": "English", "de": "Deutsch"}
const BREATH := 0.10                 # seconds between two pieces
const SAME := {"easy, spin": "easy", "1 minute": "hard", "2 minutes": "hard", "4 minutes": "hard"}     # steps that are called differently aloud

var book := ""                       # what the names of the files begin with, see host.gd
var on := true
var loud := 0.7                      # the volume of the game is on the bus, this only tells whether there is any
var language := "en":
	set(v):
		if v == language or not v in recorded(): return
		language = v
		quiet()
		_index = {}
var said := []                      # the last sentences, for the tests
var _index := {}
var _from := 0                       # where the recordings begin in the file
var _waiting: Array[PackedStringArray] = []
var _pieces := PackedStringArray()   # still to come of this sentence
var _pause := 0.0


func _ready() -> void:
	volume_db = 2.0
	set_process(false)


## Says the pieces with these keys, after what is being said now. Pieces that do not exist are left out.
func say(keys: PackedStringArray) -> void:
	if not on or loud < 0.01: return
	_open()
	var known := PackedStringArray()
	for k in keys: if _index.has(k): known.append(k)
	if known.is_empty(): return
	said.append(text_of(known))
	if said.size() > 60: said.pop_front()
	if _waiting.size() >= 2: _waiting.pop_front()          # old news
	_waiting.append(known)
	set_process(true)


func quiet() -> void:
	_waiting.clear()
	_pieces.clear()
	stop()
	set_process(false)


func text_of(keys: PackedStringArray) -> String:
	_open()
	var out := PackedStringArray()
	for k in keys: if _index.has(k): out.append(_index[k][0])
	return " ".join(out)


func has_piece(key: String) -> bool:
	_open()
	return _index.has(key)


func _process(dt: float) -> void:
	if playing: return
	_pause -= dt
	if _pause > 0.0: return
	if _pieces.is_empty():
		if _waiting.is_empty():
			set_process(false)
			return
		_pieces = _waiting.pop_front()
	stream = recording(_pieces[0])
	_pieces.remove_at(0)
	_pause = BREATH if not _pieces.is_empty() else 0.5
	if stream: play()


## The languages that there are recordings for.
static func recorded() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in LANGUAGES: if FileAccess.file_exists("res://voice/%s.voice" % id): out.append(id)
	return out


func _path() -> String:
	return "res://voice/%s%s.voice" % [book, language]


func _open() -> void:
	if not _index.is_empty(): return
	var f := FileAccess.open(_path(), FileAccess.READ)
	if f == null: return
	_index = JSON.parse_string(f.get_line())
	_from = f.get_position()


func recording(key: String) -> AudioStreamOggVorbis:
	_open()
	var f := FileAccess.open(_path(), FileAccess.READ)
	if f == null or not _index.has(key): return null
	f.seek(_from + int(_index[key][1]))
	return AudioStreamOggVorbis.load_from_buffer(f.get_buffer(int(_index[key][2])))


# ---- the keys of numbers: the nearest one that is recorded ----

## The name of a step of a workout.
static func step_name(name: String) -> String:
	var n := name.to_lower()
	return "step" if n.begins_with("step ") else SAME.get(n, n)


## "2/3" is number two, "3/3" the last one.
static func turn(tag: String) -> String:
	if not "/" in tag: return ""
	var i := tag.get_slice("/", 0).to_int()
	return "last" if i == tag.get_slice("/", 1).to_int() and i > 1 else "n%d" % i


static func watts(w: float) -> String:
	return "w%d" % clampi(roundi(w / 5.0) * 5, 40, 600)


static func time(seconds: float) -> String:
	if seconds < 87.5: return "s%d" % (maxi(roundi(seconds / 5.0), 2) * 5)
	var halves := roundi(seconds / 30.0)
	if halves < 20: return "h%d" % (halves / 2) if halves % 2 == 1 else "m%d" % (halves / 2)
	var m := roundi(seconds / 60.0)
	return "m%d" % (m if m <= 30 else mini(roundi(m / 5.0) * 5, 60) if m < 68 else 75 if m < 83 else 90 if m < 105 else 120)


static func far(metres: float) -> String:
	var step := 100 if metres < 2950.0 else 500 if metres < 9750.0 else 1000 if metres < 20500.0 else 5000 if metres < 32500.0 else 10000
	var m := clampi(roundi(metres / step) * step, 100, 50000)
	return "d%d" % (m if m != 35000 else 30000)


static func pulse(beats: float) -> String:
	return "p%d" % (clampi(roundi(beats / 5.0) * 5, 90, 210) if beats < 139.5 or beats > 200.5 else roundi(beats))


static func cadence(rpm: float) -> String:
	return "c%d" % clampi(roundi(rpm / 5.0) * 5, 45, 130)


static func resistance(level: int) -> String:
	return "r%d" % level


static func grade(share: float) -> String:
	return "g%d" % clampi(roundi(share * 100.0), 3, 20)

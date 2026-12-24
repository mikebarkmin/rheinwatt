class_name Mpris extends Node
## Another music player on this computer, for example Spotify: shows what it plays and lets it go on, stop and skip.
## On Linux all of them can be reached over the session bus (MPRIS); `busctl`, a part of systemd, does the talking.
## It is asked in a thread, so that the game never waits for it.

const BASE := "org.mpris.MediaPlayer2."
const PLACE := "/org/mpris/MediaPlayer2"
const EVERY := 1.5                  # seconds between two looks
const QUIET := 0.35                 # of its volume while a cue is spoken

var on := false                     # whether somebody wants to know
var id := ""                        # its name on the bus, "" when there is none
var title := ""
var artist := ""
var called := ""                    # "Spotify"
var playing := false
var cover: Texture2D                # or null
var looked := false                 # at least once

var _thread := Thread.new()
var _wake := Semaphore.new()
var _lock := Mutex.new()
var _jobs: Array[Callable] = []
var _over := false
var _wait := 0.0
var _art := ""
var _volume := -1.0                 # -1: it cannot be set
var _ducked := -1.0                 # the volume it had before
var _web := HTTPRequest.new()


static func possible() -> bool:
	return OS.get_name() == "Linux" and (FileAccess.file_exists("/usr/bin/busctl") or FileAccess.file_exists("/bin/busctl"))


func _ready() -> void:
	_web.body_size_limit = 4000000
	_web.timeout = 10.0
	_web.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		if code == 200: _picture(body))
	add_child(_web)


func _exit_tree() -> void:
	duck(false)
	if not _thread.is_started(): return
	_over = true
	_wake.post()
	_thread.wait_to_finish()


func _process(dt: float) -> void:
	_wait -= dt
	if not on or _wait > 0.0: return
	_wait = EVERY
	_do(_look.bind(id))


func play_pause() -> void: _tell("PlayPause")
func next() -> void: _tell("Next")
func back() -> void: _tell("Previous")
func play() -> void: _tell("Play")
func pause() -> void: if playing: _tell("Pause")


## Quieter while somebody speaks.
func duck(yes: bool) -> void:
	if yes == (_ducked >= 0.0): return
	if yes:
		if id == "" or not playing or _volume < 0.05: return
		_ducked = _volume
		_do(_loud.bind(id, _volume * QUIET))
	else:
		_do(_loud.bind(id, _ducked))
		_ducked = -1.0


func _tell(what: String) -> void:
	_do(func() -> void:
		var who := id if id != "" else _choose(_names(), "")
		if who == "": return
		_ask(["call", who, PLACE, BASE + "Player", what])
		OS.delay_msec(250)
		_look(who))


# --- in the thread

func _do(job: Callable) -> void:
	if not possible(): return
	if not _thread.is_started(): _thread.start(_work)
	_lock.lock()
	if _jobs.size() < 6: _jobs.append(job)
	_lock.unlock()
	_wake.post()


func _work() -> void:
	while true:
		_wake.wait()
		_lock.lock()
		var job: Callable = _jobs.pop_front() if not _jobs.is_empty() else Callable()
		_lock.unlock()
		if job.is_valid(): job.call()
		elif _over: return


## What the bus answers, or null.
func _ask(what: Array) -> Variant:
	var out := []
	if OS.execute("busctl", PackedStringArray(["--user", "--json=short", "--timeout=2"] + what), out) != 0: return null
	var answer: Variant = JSON.parse_string(out[0]) if out[0].strip_edges() != "" else null
	return answer.data if answer is Dictionary and answer.has("data") else null


func _names() -> Array:
	var all: Variant = _ask(["call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ListNames"])
	if all == null: return []
	return all[0].filter(func(n: String) -> bool: return n.begins_with(BASE) and not n.ends_with(".playerctld"))


func _state(who: String) -> Dictionary:
	var got: Variant = _ask(["call", who, PLACE, "org.freedesktop.DBus.Properties", "GetAll", "s", BASE + "Player"])
	return got[0] if got != null and got[0] is Dictionary else {}


## The one that plays, else the one from before, else Spotify, else any.
func _choose(all: Array, before: String) -> String:
	if all.size() < 2: return all[0] if not all.is_empty() else ""
	if before in all and _plays(_state(before)): return before
	for n: String in all: if _plays(_state(n)): return n
	if before in all: return before
	for n: String in all: if "spotify" in n.to_lower(): return n
	return all[0]


static func _plays(s: Dictionary) -> bool:
	return s.has("PlaybackStatus") and s.PlaybackStatus.data == "Playing"


func _look(before: String) -> void:
	var who := _choose(_names(), before)
	var s := _state(who) if who != "" else {}
	var name_ := ""
	if who != "":
		var said: Variant = _ask(["get-property", who, PLACE, BASE.trim_suffix("."), "Identity"])
		name_ = said if said is String else who.trim_prefix(BASE).get_slice(".", 0).capitalize()
	_seen.call_deferred(who, name_, s)


func _loud(who: String, much: float) -> void:
	if who != "": _ask(["set-property", who, PLACE, BASE + "Player", "Volume", "d", "%.3f" % much])


# --- and what comes of it

func _seen(who: String, name_: String, s: Dictionary) -> void:
	looked = true
	id = who
	called = name_
	playing = _plays(s)
	if _ducked < 0.0: _volume = float(s.Volume.data) if s.has("Volume") else -1.0
	var about: Dictionary = s.Metadata.data if s.has("Metadata") and s.Metadata.data is Dictionary else {}
	title = str(_part(about, "xesam:title"))
	var who_sings: Variant = _part(about, "xesam:artist")
	artist = ", ".join(PackedStringArray(who_sings)) if who_sings is Array else str(who_sings)
	var art := str(_part(about, "mpris:artUrl"))
	if art == _art: return
	_art = art
	cover = null
	_web.cancel_request()
	if art.begins_with("file://"): _picture(FileAccess.get_file_as_bytes(art.trim_prefix("file://").uri_decode()))
	elif art.begins_with("https://"): _web.request(art)


static func _part(about: Dictionary, what: String) -> Variant:
	return about[what].data if about.has(what) and about[what] is Dictionary and about[what].has("data") else ""


func _picture(data: PackedByteArray) -> void:
	if data.size() < 12: return
	var i := Image.new()
	var bad := i.load_png_from_buffer(data) if data[0] == 0x89 else i.load_webp_from_buffer(data) if data[0] == 0x52 else i.load_jpg_from_buffer(data) if data[0] == 0xff else FAILED
	if bad != OK or i.is_empty(): return
	i.resize(320, 320, Image.INTERPOLATE_LANCZOS)
	cover = ImageTexture.create_from_image(i)

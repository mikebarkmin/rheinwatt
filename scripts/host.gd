class_name Host extends Voice
## The host of the radio: greets when a station is tuned in, says what is on now and then, and has a word for the ride. Only when nobody
## else speaks and nothing hard is going on; when the coach begins, the host stops. The recordings are in voice/host_de.voice and
## host_en.voice; the English ones have no names of songs.

const GAP := 50.0                   # seconds between two remarks
const SETTLE := 3.0                 # after a new song or station, so that nothing is said while somebody is still choosing
const TURNS := ["now", "next"]

var _station := ""
var _song := ""
var _since := 0.0                   # seconds since the song or station changed
var _quiet := GAP                   # since the last remark
var _fresh := false                 # this station or song has not been announced
var _greet := false
var _songs := 0
var _told := {}                     # remarks of this ride
var _hard := false                  # there was something hard


func _init() -> void:
	book = "host_"


## Every frame. channel: the station, "" when there is nothing to say. coach: somebody else speaks.
func step(dt: float, channel: String, music: Music, workout: Workout, coach: bool, racing: bool, seconds: float, sky: Dictionary) -> void:
	if channel == "" or channel == Radio.AUX or not music.on:
		if _station != "": quiet()
		_station = ""
		return
	if coach and is_processing(): quiet()
	if seconds < 5.0: _told.clear()
	_since += dt
	_quiet = 0.0 if is_processing() else _quiet + dt
	if channel != _station:
		_station = channel
		_song = music.song.name
		_greet = true
		_since = 0.0
	elif music.song.name != _song:
		_song = music.song.name
		_songs += 1
		_fresh = _songs % 2 == 0 or not workout.active()
		_since = 0.0
	if coach or racing or is_processing() or _since < SETTLE: return
	var remark := _remark(workout, seconds, sky)
	if remark != "" and _quiet > 8.0:
		_told[remark] = true
		say([remark])
	elif _greet:
		_greet = false
		say(["hello", channel] if not _told.has("hello") and seconds < 60.0 else [channel])
		_told["hello"] = true
	elif _fresh and _since < 40.0 and _calm(workout) and _quiet > GAP:
		_fresh = false
		var title := "%s_%d" % [channel, music.number]
		if has_piece(title): say([TURNS[_songs / 2 % 2], title, music.song.artist])


## No hard part, and none in the next seconds.
func _calm(workout: Workout) -> bool:
	return not workout.active() or workout.steps[workout.index][2] < 0.86 and workout.left() > 12.0


## Something about the ride, each once.
func _remark(workout: Workout, seconds: float, sky: Dictionary) -> String:
	var due := []
	if workout.active():
		var here: float = workout.steps[workout.index][2]
		_hard = _hard and workout.index > 0 or here >= 0.86
		var next: float = workout.steps[workout.index + 1][2] if workout.index + 1 < workout.steps.size() else 0.0
		if here < 0.86 and next >= 0.95 and workout.left() < 20.0 and workout.left() > 9.0: due.append("hard soon")
		if not _calm(workout): return "" if due.is_empty() or _told.has(due[0]) else due[0]
		var more := false
		for i in range(workout.index + 1, workout.steps.size()): if workout.steps[i][2] >= 0.86: more = true
		if _hard and not more and workout.gone > 8.0: due.append("after")
		if workout.elapsed > workout.total * 0.5 and workout.elapsed < workout.total * 0.65: due.append("half")
		var left := workout.total - workout.elapsed
		if left < 170.0 and left > 60.0: due.append("nearly")
	if seconds > 3600.0 and seconds < 3900.0: due.append("hour")
	if seconds > 400.0 and _quiet > GAP * 3.0:
		var date := Time.get_date_dict_from_system()
		if sky.get("lights", false) and date.month == 12 and date.day >= 18 and date.day <= 27: due.append("christmas")
		elif sky.get("falls", 0) == 1: due.append("rain")
		elif sky.get("falls", 0) == 2: due.append("snow")
	for r: String in due: if not _told.has(r): return r
	return ""

class_name Polar extends Node
## Reads the rider's workouts of any sport, and how well they slept, from Polar Flow (Polar AccessLink, https://www.polar.com/accesslink-api/).
## It only ever reads. The rider makes the key at admin.polaraccesslink.com and logs in on Polar's own page in the browser; the game
## never sees that password. Key and permission stay in user://polar.cfg on this computer, readable for this user only.
signal changed                             # status or data are new

const FILE := "user://polar.cfg"
const PORT := 8723
const CALLBACK := "http://localhost:8723/polar"
const ADMIN := "https://admin.polaraccesslink.com"
const PATIENCE := 300.0                    # seconds to log in
const EVERY := 900                         # seconds between two looks
const RESTING := 60.0                      # beats a minute, for the estimate of the load
const NIGHTS := ["", "very poor", "poor", "compromised", "OK", "good", "very good"]

var login := "https://flow.polar.com/oauth2/authorization"      # other addresses only in the test
var tokens := "https://polarremote.com/v2/oauth2/token"
var data := "https://www.polaraccesslink.com/v3"
var browse := func(url: String) -> void: OS.shell_open(url)

var who := ""
var status := ""
var busy := false
var night := {}                            # {date, status 1..6}
var synced := 0
var client := ""
var _secret := ""
var _token := ""
var _user := ""
var _door := TCPServer.new()
var _state := ""
var _until := 0.0
var _file := ConfigFile.new()


func open(rider: String) -> void:
	_door.stop()
	who = rider
	_file.clear()
	_file.load(FILE)
	client = Keep.value(_file, who, "client", "")
	_secret = Keep.value(_file, who, "secret", "")
	_token = Keep.value(_file, who, "token", "")
	_user = Keep.value(_file, who, "user", "")
	night = Keep.value(_file, who, "night", {})
	synced = Keep.value(_file, who, "synced", 0)
	_say("Connected" if connected() else "Not connected")


func connected() -> bool:
	return _token != ""


func _keep() -> void:
	for v: Array in [["client", client], ["secret", _secret], ["token", _token], ["user", _user], ["night", night], ["synced", synced]]: _file.set_value(who, v[0], v[1])
	if not FileAccess.file_exists(FILE): FileAccess.open(FILE, FileAccess.WRITE).close()
	FileAccess.set_unix_permissions(FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	_file.save(FILE)
	FileAccess.set_unix_permissions(FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)


func _say(text: String) -> void:
	status = text
	changed.emit()


## Opens Polar's page in the browser and waits for it to send the rider back.
func connect_to(id: String, secret: String) -> void:
	client = id.strip_edges()
	if secret.strip_edges() != "": _secret = secret.strip_edges()
	if client == "" or _secret == "":
		_say("Enter both parts of the key first")
		return
	_keep()
	_door.stop()
	if _door.listen(PORT, "127.0.0.1") != OK:
		_say(Lang.t("Port %d is in use by another program", PORT))
		return
	_state = Crypto.new().generate_random_bytes(16).hex_encode()
	_until = Time.get_ticks_msec() / 1000.0 + PATIENCE
	_say("Log in on the page that has opened in your browser")
	browse.call("%s?response_type=code&scope=accesslink.read_all&client_id=%s&redirect_uri=%s&state=%s" % [login, client.uri_encode(), CALLBACK.uri_encode(), _state])


func _process(_dt: float) -> void:
	if not _door.is_listening(): return
	if Time.get_ticks_msec() / 1000.0 > _until:
		_door.stop()
		_say("Nobody logged in. Try again")
		return
	if _door.is_connection_available(): _welcome(_door.take_connection())


func _welcome(peer: StreamPeerTCP) -> void:
	var text := ""
	for i in 100:                                 # the first line of a browser's request is enough
		peer.poll()
		var n := peer.get_available_bytes()
		if n > 0: text += peer.get_utf8_string(n)
		if "\r\n" in text or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED: break
		await get_tree().process_frame
	var asked := text.get_slice(" ", 1)
	var given := {}
	for pair in asked.get_slice("?", 1).split("&"): given[pair.get_slice("=", 0)] = pair.get_slice("=", 1).uri_decode()
	var ours: bool = asked.begins_with("/polar?") and given.get("state", "") == _state and _state != ""
	var good: bool = ours and given.get("code", "") != ""
	var page := "<!doctype html><meta charset=utf-8><title>Rheinwatt</title><body style='font:20px sans-serif;background:#1a1c45;color:#fff;padding:3em'>%s" % Lang.t("Done. You can go back to Rheinwatt." if good else "Polar gave no permission. Go back to Rheinwatt and try again." if ours else "Nothing here.")
	peer.put_data(("HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["200 OK" if ours else "404 Not Found", page.to_utf8_buffer().size()]).to_utf8_buffer() + page.to_utf8_buffer())
	await get_tree().create_timer(0.3).timeout
	peer.disconnect_from_host()
	if not ours: return
	_door.stop()
	_state = ""
	if not good:
		_say("Polar gave no permission")
		return
	_say("Connecting…")
	var rider := who
	var got := await _ask(tokens, HTTPClient.METHOD_POST, ["Authorization: Basic " + Marshalls.utf8_to_base64(client + ":" + _secret), "Content-Type: application/x-www-form-urlencoded"],
		"grant_type=authorization_code&code=%s&redirect_uri=%s" % [str(given.code).uri_encode(), CALLBACK.uri_encode()])
	if who != rider: return
	if got[0] != 200 or not got[1] is Dictionary or str(got[1].get("access_token", "")) == "":
		_say("Polar did not accept the key. Check both parts" if got[0] in [400, 401] else _trouble(got[0]))
		return
	_token = got[1].access_token
	_user = str(int(got[1].x_user_id)) if got[1].get("x_user_id") is float else str(got[1].get("x_user_id", ""))
	# Polar wants an own name for everybody: a random one tells it nothing
	var known := await _ask(data + "/users", HTTPClient.METHOD_POST, _bearer() + ["Content-Type: application/json"], JSON.stringify({"member-id": "rheinwatt-" + Crypto.new().generate_random_bytes(8).hex_encode()}))
	if who != rider: return
	if not known[0] in [200, 201, 409]:           # 409: registered before
		_token = ""
		_say("Polar asks you to accept its terms first, in Polar Flow" if known[0] == 403 else _trouble(known[0]))
		return
	_keep()
	_say("Connected. Workouts that you synchronise from now on appear here")


## The rider is deleted: signs off at Polar without waiting for the answer, and keeps nothing.
func leave() -> void:
	_door.stop()
	if connected() and _user != "": _ask(data + "/users/" + _user, HTTPClient.METHOD_DELETE, _bearer(), "")
	if _file.has_section(who): _file.erase_section(who)
	if FileAccess.file_exists(FILE): _file.save(FILE)


func forget() -> void:
	_door.stop()
	if connected() and _user != "": await _ask(data + "/users/" + _user, HTTPClient.METHOD_DELETE, _bearer(), "")
	_token = ""
	_user = ""
	_secret = ""
	client = ""
	night = {}
	synced = 0
	if _file.has_section(who): _file.erase_section(who)
	_file.save(FILE)
	_say("Not connected")


func _bearer() -> Array:
	return ["Authorization: Bearer " + _token, "Accept: application/json"]


## [HTTP status or 0, parsed answer].
func _ask(url: String, how: int, headers: Array, body := "") -> Array:
	var r := HTTPRequest.new()
	r.timeout = 20.0
	add_child(r)
	var out := [0, null]
	if r.request(url, PackedStringArray(headers), how, body) == OK:
		var back: Array = await r.request_completed
		if back[0] == HTTPRequest.RESULT_SUCCESS:
			var text: String = (back[3] as PackedByteArray).get_string_from_utf8()
			out = [back[1], JSON.parse_string(text) if text.strip_edges() != "" else null]
	r.queue_free()
	return out


func _trouble(code: int) -> String:
	return "Polar cannot be reached" if code == 0 else "Polar asks for a pause. Try again later" if code == 429 else Lang.t("Polar answered with error %d", code)


func due() -> bool:
	return connected() and not busy and int(Time.get_unix_time_from_system()) - synced > EVERY


## Fetches what is new and puts it into the logbook. threshold: heart rate where zone 5 begins.
func sync(book: Logbook, threshold: float) -> void:
	if not connected() or busy: return
	busy = true
	_say("Looking for new workouts…")
	var rider := who
	var got := await _ask(data + "/exercises", HTTPClient.METHOD_GET, _bearer())
	var slept := await _ask(data + "/users/nightly-recharge", HTTPClient.METHOD_GET, _bearer()) if got[0] in [200, 204] else [0, null]
	busy = false
	if who != rider or book.who != rider: return
	if got[0] in [401, 403]:
		_token = ""
		_keep()
		_say("Polar no longer gives permission. Connect again")
		return
	if not got[0] in [200, 204]:
		_say(_trouble(got[0]))
		return
	var list: Array = got[1] if got[1] is Array else []
	var fresh := 0
	for e: Variant in list:
		if e is Dictionary and book.add_workout(from_exercise(e, threshold)): fresh += 1
	if slept[0] == 200 and slept[1] is Dictionary:
		for n: Variant in slept[1].get("recharges", []):
			if n is Dictionary and str(n.get("date", "")) >= str(night.get("date", "")): night = {date = str(n.get("date", "")), status = int(n.get("nightly_recharge_status", 0))}
	synced = int(Time.get_unix_time_from_system())
	_keep()
	_say(Lang.t("Connected   ·   nothing new") if fresh == 0 else Lang.t("Connected   ·   one new workout") if fresh == 1 else Lang.t("Connected   ·   %d new workouts", fresh))


## How restful last night was, 1 to 6, or 0 if nobody knows.
func last_night() -> int:
	var today := Time.get_date_string_from_system()
	return clampi(int(night.get("status", 0)), 0, 6) if night.get("date", "") == today else 0


## An exercise of Polar as an entry of the logbook. Empty if it makes no sense.
static func from_exercise(e: Dictionary, threshold: float) -> Dictionary:
	var start := str(e.get("start_time", ""))
	var seconds := seconds_of(str(e.get("duration", "")))
	if start.length() < 19 or seconds < 120.0: return {}
	var pulse: Dictionary = e.heart_rate if e.get("heart_rate") is Dictionary else {}
	var heart := float(pulse.get("average", 0.0) if pulse.get("average") != null else 0.0)
	var sport := str(e.get("detailed_sport_info", "")) if e.get("detailed_sport_info") else str(e.get("sport", "OTHER"))
	var far: Variant = e.get("distance")
	return {when = int(Time.get_unix_time_from_datetime_string(start.left(19))) - int(float(e.get("start_time_utc_offset", 0))) * 60, seconds = int(seconds),
		metres = float(far) if far is float or far is int else 0.0, climb = 0.0, even = 0.0, ftp = 0.0, real = false, plan = "", best = {},
		load = load_of(seconds, heart, threshold), sport = sport.replace("_", " ").capitalize(), polar = str(e.get("id", ""))}


## An estimate on the scale of the logbook: an hour with the pulse at the threshold is 100. Without a pulse, an easy workout.
static func load_of(seconds: float, heart: float, threshold: float) -> float:
	var hard := clampf((heart - RESTING) / maxf(threshold - RESTING, 30.0), 0.3, 1.15) if heart > 0.0 else 0.6
	return hard * hard * seconds / 36.0


static func seconds_of(iso: String) -> float:
	var r := RegEx.create_from_string("^P(?:(\\d+)D)?T?(?:(\\d+)H)?(?:(\\d+)M)?(?:([\\d.]+)S)?$").search(iso)
	return 0.0 if r == null else r.get_string(1).to_float() * 86400.0 + r.get_string(2).to_float() * 3600.0 + r.get_string(3).to_float() * 60.0 + r.get_string(4).to_float()

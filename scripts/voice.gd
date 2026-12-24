class_name Voice extends RefCounted
## Says the important things aloud, with the speech of the operating system (on Linux: speech-dispatcher). Silent where there is none.

var on := true
var loud := 0.7
var said := []                      # the last sentences, for the tests
var _voice := ""
var _asked := false


func say(text: String) -> void:
	if not on or loud < 0.01 or text == "": return
	said.append(text)
	if said.size() > 60: said.pop_front()
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH): return
	if not _asked:
		_asked = true
		var list := DisplayServer.tts_get_voices_for_language("en")
		if not list.is_empty(): _voice = list[0]
	if _voice != "": DisplayServer.tts_speak(text, _voice, roundi(loud * 100.0), 1.0, 1.05)


func quiet() -> void:
	if _voice != "": DisplayServer.tts_stop()


static func time(seconds: float) -> String:
	var s := roundi(seconds)
	if s < 90: return "%d seconds" % s
	return "%d minutes" % roundi(s / 60.0) if s % 60 < 10 or s % 60 > 50 or s > 600 else "%d and a half minutes" % (s / 60) if absi(s % 60 - 30) < 12 else "%d minutes %d" % [s / 60, s % 60]

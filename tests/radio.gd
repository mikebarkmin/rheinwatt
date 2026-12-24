extends SceneTree
## The radio and the other music player. Run:  godot --headless --path . -s tests/radio.gd

var failed := 0


func _init() -> void:
	_run.call_deferred()


func _check(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: failed += 1


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var radio: Radio = main.ui.radio
	var songs := {}
	var artists := {}
	var bad := []
	for id in Music.genres():
		var about: Dictionary = radio.stations[id]
		main.music.genre = id
		for i: int in about.songs.size():
			var s: Dictionary = main.music.plan.songs[i]
			if about.songs[i] != [s.name, s.artist] or s.name in songs or s.artist.length() < 3: bad.append("%s: %s" % [id, s.name])
			if artists.get(s.artist, id) != id: bad.append(s.artist)
			songs[s.name] = true
			artists[s.artist] = id
			if radio.cover(id, i) == null: bad.append("no cover for " + s.name)
		if about.mhz < Radio.LOW or about.mhz > Radio.HIGH or not Radio.LINES.has(id): bad.append(about.station)
	_check(bad.is_empty(), "%d stations with %d songs of %d artists, each with a cover %s" % [radio.stations.size(), songs.size(), artists.size(), bad.slice(0, 6)])
	main.set_music("rock")
	main._show_music()
	_check(radio.channel == "rock" and main.music.genre == "rock", "the radio is tuned to rock")
	radio.open(true)
	radio.step(1)
	main._show_music()
	_check(radio.channel == "techno" and main.music.genre == "techno", "one step to the right is techno")
	_check(radio._title.text == main.music.song.name and radio._artist.text == main.music.song.artist, "title and artist: %s, %s" % [radio._title.text, radio._artist.text])
	radio.wanted.emit(3)
	main._show_music()
	_check(main.music.number == 3 and radio._title.text == main.music.song.name, "a click on a cover plays that song")
	radio.pressed.emit("next")
	radio.pressed.emit("back")
	_check(main.music.number == 3, "one on and one back is the same song")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_LEFT
	radio._input(key)
	_check(main.channel == "rock", "the arrows tune")
	key.keycode = KEY_ESCAPE
	radio._input(key)
	_check(not radio.visible, "and Escape closes it")
	main.set_music("nonsense")
	_check(main.channel == "" and main.music.genre == "", "an unknown station is silence")
	# another player, without a real one
	var m: Mpris = main.other
	main.channel = Radio.AUX
	m._seen("org.mpris.MediaPlayer2.test", "Test", {PlaybackStatus = {type = "s", data = "Playing"}, Metadata = {type = "a{sv}", data = {"xesam:title": {type = "s", data = "A song"}, "xesam:artist": {type = "as", data = ["One", "Two"]}}}})
	main._show_music()
	_check(m.playing and m.title == "A song" and m.artist == "One, Two" and radio._small_title.text == "A song", "another player says what it plays")
	m._seen("", "", {})
	_check(not m.playing and m.title == "" and m.id == "", "and when it is gone")
	main.channel = ""
	main.queue_free()
	await process_frame
	quit(1 if failed else 0)

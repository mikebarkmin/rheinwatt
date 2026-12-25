extends Node3D
## Ties everything together: menu -> ride -> pause / finish.

enum State {MENU, RIDE, PAUSE, FINISH, FLY}
const VIEWS := ["third", "first", "side", "overview"]
const ROAM := "roam"               # stands for a file name in the list of routes
const SETTINGS := "user://settings.cfg"
const REST_AFTER := 4.0              # seconds without pedalling until the ride pauses
const MY_RIDES := "res://my_rides/"          # written by tools/polar_rides.py; private, not in git

var profile_index := 0
var profiles: Array = []
var state := State.MENU
var view := "third"
var route: Route
var route_path := ""
var roam_from := ""
var engine := RideEngine.new()
var recorder := Recorder.new()
var sensors := Sensors.new()
var calibration := preload("res://scripts/gr7_calibration.gd").new()
var world := World.new()
var rider := Cyclist.new()
var group := preload("res://scripts/pace_group.gd").new()
var cam := Camera3D.new()
var ui := UI.new()
var fly := Fly.new()
var before_fly := State.MENU
var crank := 0.0
var lean := 0.0
var glide := Glide.new()          # the line it takes on the road
var clock := 0.0
var shown_distance := 0.0     # smooth between physics steps
var snap_camera := true
var camera_room := 1.0          # how far back the camera may stand, 1 where no house is in its way
var cue_text := ""
var hill_cue := ""            # the last one that asked for more or less resistance
var cue_until := 0.0
var cue_block := 0.0          # no new cue before this distance
var tile_wait := 0.0
var sound := Sound.new()
var surface := 0              # under the wheels, see Track.surface
var rough := 0.0              # how much that shakes, softened
var rush := 0.0               # how fast it feels: the view opens with speed
var listen_wait := 0.0
var ghost := Ghost.new()
var life := Life.new()
var stretches := Stretches.new()
var workout := Workout.new()
var logbook := Logbook.new()
var explorer := Explorer.new()
var secrets := Secrets.new()
var polar := Polar.new()
var daily := Daily.new()
var race := Race.new()
var plan := Plan.new()
var voice := Voice.new()
var music := Music.new()
var channel := ""                   # of the radio: a style of music, AUX or ""
var host := Host.new()
var other := Mpris.new()           # the player behind AUX
var tasting := 0.0                 # seconds that the music still plays in the menu, after a change
var music_step := -1               # of the workout
var push := 0.0                    # share of the FTP, softened
var tour_km := 20
var effort := ""                   # how hard to ride the route, see Tours.EFFORTS; "": as the rider likes
var resting := false               # nobody pedals: clock and workout wait
var still := 0.0
var drinks := 0
var too_high := 0.0                # seconds with the pulse above the rider's limit
var unfinished := {}
var chase := Chase.new()
var hunted: Life.Mover             # the tram that is chased
var notices := []                 # [text, seconds, sound] that wait for their turn
var records_at := 0
var seen_before := {}
var graphics := Graphics.new()
var album := Album.new()
var by_hand := patient_window()
var album_seen := 0
var wall := Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0      # when the computer's own clock began
var saved_ride := {}               # the last one, in short
var patient := false               # routes load bit by bit behind a curtain, so that the window stays alive
var loading := false
var busy := false                  # about to load
var eager := false                 # the ride begins as soon as the route is there
var _picturing := false
var fresh_route := false           # nobody has ridden on it yet
var last := {}                     # the rider's last ride, to do it once more
var efforts := {}                 # window -> [best before this ride, best of this ride, second of it, told]


func _ready() -> void:
	life.sound = sound
	life.loaded = world.chunks
	ui.progress_page.polar = polar
	ui.race = race
	graphics.world = world
	for n in [polar, race, sensors, world, rider, group, cam, ui, fly, sound, ghost, life, secrets]:
		add_child(n)
	secrets.height = world._land_height
	secrets.found.connect(_found_secret)
	cam.near = 0.03
	cam.far = 8000              # the Rheinturm shows from all over the city
	cam.make_current()
	add_child(graphics)
	add_child(album)
	graphics.stepped_down.connect(func(to: String) -> void:
		tell(Lang.t("The picture was jerky   graphics are now: %s", Graphics.LEVELS[to].to_lower() if Lang.current() == "en" else Lang.t(Graphics.LEVELS[to])), 5.0)
		_save_settings())
	ui.graphics_pick.item_selected.connect(func(i: int) -> void: graphics.set_mode(ui.graphics_pick.get_item_metadata(i)))
	ui.rate_pick.item_selected.connect(func(i: int) -> void: graphics.rate = ui.rate_pick.get_item_metadata(i))
	ui.route_picked.connect(_open_track)
	ui.place_entered.connect(choose_place)
	ui.suggest = func(text: String) -> PackedStringArray:
		var net := Streets.shared()
		return net.suggest(text, 6) if net != null else PackedStringArray()
	ui.again_button.pressed.connect(ride_again)
	ui.full.toggled.connect(set_full_screen)
	ui.first_button.pressed.connect(open_first_steps.bind(true))
	ui.first_steps.language_picked.connect(func(id: String) -> void:
		set_language(id)
		ui.first_steps.show_step(0))
	ui.first_steps.sensors_wanted.connect(ui.sensor_menu.open)
	ui.first_steps.closed.connect(_leave_first_steps)
	ui.sensor_menu.changed.connect(func() -> void: ui.first_steps.tell(sensors))
	ui.steered.connect(steer)
	ui.turned_back.connect(turn_back)
	ui.choose_pace.pressed.connect(group.cycle)
	ui.follow.pressed.connect(_follow)
	ui.sprint.pressed.connect(_sprint)
	ui.bike_picked.connect(set_bike)
	ui.figure_picked.connect(set_figure)
	ui.outfit_button.pressed.connect(func() -> void: ui.wardrobe.open(rider.outfit, rider.who))
	ui.wardrobe.changed.connect(set_outfit)
	ui.wardrobe.closed.connect(_leave_wardrobe)
	ui.real_toggled.connect(world.set_real)
	ui.start_pressed.connect(_start_wanted)
	ui.restart_pressed.connect(_restart_wanted)
	ui.resume_pressed.connect(resume)
	ui.pause_pressed.connect(toggle_pause)
	ui.end_pressed.connect(end_ride)
	ui.save_wanted.connect(_save_again)
	ui.pictures_button.pressed.connect(func() -> void:
		DirAccess.make_dir_recursive_absolute(Album.FOLDER)
		OS.shell_open(ProjectSettings.globalize_path(Album.FOLDER)))
	ui.menu_pressed.connect(_patiently.bind(to_menu))
	ui.view_pressed.connect(next_view)
	ui.fly_pressed.connect(toggle_fly)
	fly.left.connect(toggle_fly)
	ui.ftp_accepted.connect(_accept_ftp)
	ui.race_wanted.connect(_race)
	race.over.connect(_raced)
	ui.streets.explorer = explorer
	ui.progress_button.pressed.connect(func() -> void: 
		ui.progress_page.open(logbook, ui.weight.value, _older().size())
		if polar.due(): _sync_polar())
	polar.changed.connect(ui.progress_page.flow_news)
	ui.progress_page.sync_wanted.connect(_sync_polar)
	ui.progress_page.plan = plan
	ui.progress_page.plan_wanted.connect(func() -> void: ui.plan_page.open(plan, logbook, ui.ftp.value))
	ui.progress_page.rides_wanted.connect(func() -> void: ui.ride_page.open(logbook, ui.zones))
	ui.plan_page.changed.connect(_refresh_daily)
	ui.plan_page.closed.connect(func() -> void:
		if ui.progress_page.visible:
			ui.progress_page.refresh(-1)
			ui.progress_page.done.grab_focus())
	ui.ride_page.closed.connect(func() -> void: (ui.look_button if state == State.FINISH else ui.progress_page.done).grab_focus())
	ui.look_wanted.connect(func() -> void: ui.ride_page.open(logbook, ui.zones))
	ui.own_button.pressed.connect(func() -> void: ui.workout_page.open(ui.workouts.get_selected_metadata(), ui.ftp.value))
	ui.workout_page.closed.connect(ui.own_button.grab_focus)
	ui.workout_page.saved.connect(func(id: String) -> void:
		ui.fill_workouts(id)
		if id != "": set_effort(""))
	ui.explorer_button.visible = Streets.shared() != null
	ui.explorer_button.pressed.connect(func() -> void: ui.explorer_page.open(explorer, _city_place() if world.town else Vector2.ZERO))
	ui.progress_page.picked.connect(func(id: String) -> void:
		set_effort("")
		ui.choose_workout(id)
		_tell_route())
	ui.progress_page.take_old.connect(func() -> void:
		logbook.take(_older(), ui.ftp.value, explorer)
		ui.progress_page.refresh(0))
	ui.progress_page.closed.connect(ui.progress_button.grab_focus)
	ui.explorer_page.closed.connect(ui.explorer_button.grab_focus)
	ui.explorer_page.go.connect(choose_place)
	ui.routes_button.pressed.connect(func() -> void: ui.routes_page.open(ui.all_routes(), route_path, tour_km, route))
	ui.routes_page.time_for = _time_for
	ui.routes_page.basis = _time_basis
	ui.routes_page.closed.connect(ui.routes_button.grab_focus)
	ui.routes_page.chosen.connect(choose_route)
	ui.routes_page.deleted.connect(_route_gone)
	group.greeted.connect(_group_sound)
	ui.seasons.item_selected.connect(func(i: int) -> void: set_season(ui.seasons.get_item_metadata(i)))
	ui.times.item_selected.connect(func(i: int) -> void: set_time(ui.times.get_item_metadata(i)))
	ui.volume.value_changed.connect(func(v: float) -> void:
		sound.volume = v / 100.0
		voice.loud = v / 100.0
		host.loud = v / 100.0)
	ui.radio.host.toggled.connect(func(yes: bool) -> void:
		host.on = yes
		if not yes: host.quiet())
	add_child(voice)
	add_child(host)
	add_child(music)
	add_child(other)
	ui.radio.tuned.connect(func(to: String) -> void: set_music(to, true))
	ui.radio.wanted.connect(func(song: int) -> void: music.want(song))
	ui.radio.pressed.connect(func(what: String) -> void:
		if channel == Radio.AUX: other.call({next = "next", back = "back", play = "play_pause"}[what])
		elif what == "next": music.skip()
		elif what == "back": music.back())
	ui.radio.loudness.value_changed.connect(func(v: float) -> void:
		music.loud = v / 100.0
		tasting = maxf(tasting, 6.0))
	ui.language.item_selected.connect(func(i: int) -> void: set_language(ui.language.get_item_metadata(i)))
	ui.spoken.toggled.connect(func(yes: bool) -> void:
		voice.on = yes
		if not yes: voice.quiet())
	ui.tongue.item_selected.connect(func(i: int) -> void:
		voice.language = ui.tongue.get_item_metadata(i)
		voice.say(["threshold", "n1", "w200", "m12"]))
	ui.power_changed.connect(func(w): sensors.sim_power = w)
	if Streets.shared():
		ui.add_route(ROAM, "Free roam: Düsseldorf, Meerbusch, Ratingen")
		for id: String in Tours.all(): ui.add_route(Tours.PATH + id, "Tour: " + Tours.all()[id].name)
	for folder in ["res://routes/", "res://", MY_RIDES, "user://routes/", "user://my_rides/"]:
		if not DirAccess.dir_exists_absolute(folder): continue
		if folder == "user://my_rides/" and DirAccess.dir_exists_absolute(MY_RIDES): continue      # the same ones, see tools/install_app.sh
		for f in DirAccess.get_files_at(folder):
			if f.get_extension().to_lower() == "gpx":
				var label := f.get_basename().capitalize() if folder == "res://routes/" else f.get_basename().replace("_", " ")
				ui.add_route(folder + f, label)
	ui.riders.item_selected.connect(_switch_profile)
	ui.add_rider.pressed.connect(_add_profile)
	ui.rider_name.text_submitted.connect(func(_text): _add_profile())
	ui.rename_rider.pressed.connect(_rename_profile)
	ui.own_name.text_submitted.connect(func(_text): _rename_profile())
	ui.delete_rider.pressed.connect(func() -> void:
		ui.goodbye.dialog_text = Lang.t("Delete %s?\n\nFTP, sensors, outfit, best times, plan and the connection to Polar are erased for good.\nThe logbook and the explorer map go into the bin of your computer. The files of the recorded rides stay.", Lang.t(profiles[profile_index].name))
		ui.goodbye.popup_centered()
		ui.goodbye.get_cancel_button().grab_focus())
	ui.goodbye.confirmed.connect(_delete_profile)
	ui.sensor_menu.setup(sensors)
	ui.sensor_menu.changed.connect(_save_settings)
	ui.zones_changed.connect(_save_settings)
	ui.length_picked.connect(func(km: int) -> void:
		tour_km = km
		choose_route(route_path))
	ui.effort_picked.connect(set_effort)
	ui.workouts.item_selected.connect(func(_i: int) -> void: set_effort("" if ui.workouts.get_selected_metadata() != "" else effort))
	ui.turn_wanted.connect(turn_workout)
	ui.rescue.confirmed.connect(_go_on)
	ui.rescue.canceled.connect(_only_save)
	var first := not FileAccess.file_exists(SETTINGS) and not FileAccess.file_exists(SETTINGS + ".bak")
	patient = DisplayServer.get_name() != "headless"
	_load_settings()
	if route == null and Streets.shared():
		tour_km = 10
		load_route(Tours.PATH + "home")
	if route == null: load_route("res://routes/rolling_hills.gpx")
	patient = false
	ui.show_page("menu")
	_look_for_left_over()
	get_window().min_size = Vector2i(800, 500)
	get_window().files_dropped.connect(func(files: PackedStringArray) -> void:
		if state == State.MENU and files[0].get_extension().to_lower() == "gpx": _open_track(files[0]))
	if first and by_hand: open_first_steps()


## Somebody is there who can answer: not a test, and not one of the tools that take pictures.
static func patient_window() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().is_empty()


func open_first_steps(again := false) -> void:
	ui.first_steps.tell(sensors)
	ui.first_steps.open(ui.weight.value, ui.ftp.value if again else 0.0)


func _leave_first_steps() -> void:
	ui.weight.value = ui.first_steps.weight.value
	ui.ftp.value = ui.first_steps.ftp.value
	if ui.zones.power == UI.DEFAULT_ZONES.power: ui.zones.power = UI.zones_of(ui.ftp.value)
	_save_settings()
	_tell_route()
	ui.show_tab(0)
	if ui.start_button.is_visible_in_tree(): ui.start_button.grab_focus()


## Does something that loads a route, without standing still: the land comes in while the pictures go on.
func _patiently(what: Callable) -> void:
	ui.show_loading(true)
	busy = true
	for i in 2: await get_tree().process_frame          # so that the curtain is seen
	patient = true
	what.call()
	patient = false
	busy = false
	if loading: return
	ui.show_loading(false)
	if eager: start_ride()


## A track from somewhere on the computer: the game keeps a copy, so that it is still there next time. Returns where.
func _bring(path: String) -> String:
	if path == ROAM or path.begins_with(Tours.PATH) or path.begins_with("res://") or path.begins_with("user://"): return path
	for e: Array in ui.all_routes(): if ProjectSettings.globalize_path(e[0]) == path: return e[0]
	if Route.read_gpx(path).size() < 2: return path            # loading it will say what is wrong
	var bytes := FileAccess.get_file_as_bytes(path)
	var name := path.get_file().get_basename()
	var n := 1
	while true:
		var to: String = ui.routes_page.OWN + name + ("" if n == 1 else " %d" % n) + ".gpx"
		if not FileAccess.file_exists(to): return to if Keep.store(to, bytes) else path
		if FileAccess.get_file_as_bytes(to) == bytes: return to
		n += 1
	return path


## On the page with the routes a new one is only shown, elsewhere it is taken at once.
func _open_track(path: String) -> void:
	if path == ROAM or path.begins_with(Tours.PATH) or not ui.routes_page.visible:
		choose_route(_bring(path))
		return
	var to := _bring(path)
	if Route.read_gpx(to).size() < 2:
		ui.routes_page.say("This file has no track with at least two points.")
		return
	ui.add_route(to, to.get_file().get_basename().replace("_", " "))
	ui.add_route(route_path, route.name)                     # selects the old one again
	ui.routes_page.open(ui.all_routes(), to, tour_km)


func _route_gone(path: String) -> void:
	ui.drop_route(path)
	if route_path != path:
		ui.add_route(route_path, route.name)                 # selects it again
		_offer_again()
		return
	_save_settings()
	await choose_route(Tours.PATH + "home" if Streets.shared() else "res://routes/rolling_hills.gpx")
	_save_settings()


func choose_route(path: String) -> void:
	await _patiently(load_route.bind(path))
	_offer_again()


func choose_place(from: String) -> void:
	await _patiently(load_roam.bind(from))


## The button: rides at once, or as soon as the land is there.
func _start_wanted() -> void:
	if not loading and not busy and route is Roam and ui.start_at.text != roam_from: await _patiently(load_roam.bind(ui.start_at.text))
	if loading or busy:
		eager = true
		ui.start_button.text = "One moment…"
	else: start_ride()


func _restart_wanted() -> void:
	if route is not Roam or fresh_route:
		start_ride()
		return
	_save_ride()
	eager = true
	await _patiently(load_roam.bind(roam_from))


func _load_on() -> void:
	if not world.hurry(shown_distance, 30.0): return
	loading = false
	snap_camera = true
	ui.show_loading(false)
	if eager: start_ride()


## What the next ride would be, or the last one was.
func _choice() -> Dictionary:
	return {route = route_path, from = roam_from if route is Roam else "", km = tour_km if route_path.begins_with(Tours.PATH) else 0, effort = effort if route is not Roam else "", workout = ui.workouts.get_selected_metadata()}


func _offer_again() -> void:
	var there: bool = not last.is_empty() and last != _choice() and (last.route == ROAM or last.route.begins_with(Tours.PATH) or FileAccess.file_exists(last.route))
	ui.again_button.visible = there
	if not there: return
	var parts := []
	for i in ui.routes.item_count: if ui.routes.get_item_metadata(i) == last.route: parts.append(Lang.t(ui.routes.get_item_text(i)).get_slice(": ", 0 if last.route == ROAM else 1))
	if parts.is_empty(): parts.append(last.route.get_file().get_basename())
	if last.from != "" and last.from.length() < 30: parts.append(last.from)
	if last.km > 0: parts.append(Lang.t("%d km", last.km))
	if last.effort != "": parts.append(Lang.t(Tours.EFFORTS[last.effort][0]))
	elif last.workout != "" and not Workout.entry(last.workout).is_empty(): parts.append(Lang.t(Workout.entry(last.workout)[0]))
	ui.again_button.text = Lang.t("Like last time") + "\n" + ", ".join(parts)


func ride_again() -> void:
	tour_km = last.km if last.km > 0 else tour_km
	ui.choose_workout(last.workout)
	set_effort(last.effort)
	roam_from = last.from
	await choose_route(last.route)
	_start_wanted()


func set_full_screen(on: bool) -> void:
	get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED
	ui.full.set_pressed_no_signal(on)


## A tour in another length, the closest one there is.
func set_length(km: int) -> void:
	tour_km = km
	if route_path.begins_with(Tours.PATH): load_route(route_path)


## The interface in another language. The voice goes with it, but can be changed back by itself.
func set_language(id: String) -> void:
	Lang.use(id)
	UI.select(ui.language, id)
	if id in Voice.recorded():
		voice.language = id
		UI.select(ui.tongue, id)
	ui.sensor_menu.refresh()
	_refresh_daily()
	_tell_route()


func set_effort(id: String) -> void:
	effort = id if Tours.EFFORTS.has(id) else ""
	if effort != "": UI.select(ui.workouts, "")
	UI.select(ui.efforts, effort)
	_tell_route()
	_offer_again()


## Seconds this rider needs for a route, with the effort that is chosen in the menu.
func _time_for(r: Route) -> float:
	return Tours.time(r, effort, ui.ftp.value, ui.weight.value + rider.kit.mass, rider.kit)


## What that time counts on, in words.
func _time_basis() -> String:
	if effort != "": return Lang.t("Time for the effort “%s” at your FTP of %d W", [Lang.t(Tours.EFFORTS[effort][0]), int(ui.ftp.value)])
	return Lang.t("Time at an even %d W, %d %% of your FTP", [roundi(ui.ftp.value * Tours.EVEN), roundi(Tours.EVEN * 100.0)])


## Distance, climbing and time of the chosen route.
func _tell_route() -> void:
	if route == null or route is Roam: return
	var time := _time_for(route)
	var id := route_path.trim_prefix(Tours.PATH)
	ui.route_info.text = Lang.t("%.1f km   ·   %d m climbing   ·   about %s", [route.length / 1000.0, roundi(route.ascent), UI.hours(time)])
	if route_path.begins_with(Tours.PATH): ui.route_info.text += "\n" + Lang.t(Tours.all()[id].text)
	var chosen := Workout.new(ui.workouts.get_selected_metadata(), int(ui.ftp.value))
	if effort == "" and chosen.active() and chosen.total > time * 1.05: ui.route_info.text += Lang.t("\nShorter than the workout, which takes %d min", roundi(chosen.total / 60.0))
	if effort != "": ui.route_info.text += "\n" + Lang.t(Tours.EFFORTS[effort][1])
	if route.warning != "": ui.route_info.text += "\n" + Lang.t(route.warning)


## Free roam from a street, district, map link or "lat, lon".
func load_roam(from: String) -> void:
	if from.strip_edges().to_lower().trim_suffix("!") in ["helau", "alaaf"]:
		ui.start_at.text = roam_from
		if from.strip_edges().to_lower().begins_with("a"): ui.route_info.text = "Wrong city. Here they shout something else."
		else:
			ui.route_info.text = "Helau! The ride begins with confetti."
			secrets.helau()
		return
	var net := Streets.shared()
	var node := net.find(from) if from.strip_edges() != "" else net.start_near(Streets.project(51.2383, 6.7322))
	if node < 0:
		ui.show_error(Lang.t("“%s” is not on the map of Düsseldorf, Meerbusch and Ratingen.", from))
		if route is Roam:
			return
		from = ""
		node = net.start_near(Streets.project(51.2383, 6.7322))
	roam_from = from
	ui.start_at.text = from
	ui.set_roam(null)
	world.real = true
	_take_route(Roam.new(net, node, net.found), ROAM)
	ui.show_lengths([], 0)
	var where := world.place_at(0.0)
	if ui.route_info.text.find("not on the map") < 0:
		ui.route_info.text = Lang.t("Start: %s\nPress Enter after typing another place.", ", ".join([where[2], where[0], where[1]].filter(func(t): return t != "")))


func steer(step: int) -> void:
	if race.on:
		cue_text = "The way is set until the race is over"
		cue_until = clock + 2.0
		return
	if route is Roam and state == State.RIDE:
		route.steer(engine.distance, step)
		_route_changed()


func turn_back() -> void:
	if race.on:
		cue_text = "The way is set until the race is over"
		cue_until = clock + 2.0
		return
	if route is Roam and state == State.RIDE:
		var problem: String = route.turn_back(engine.distance)
		if problem != "":
			cue_text = problem
			cue_until = clock + 3.0
		_route_changed()


func _route_changed() -> void:
	if route.changed < INF:
		group.detour(route.changed - engine.distance)
		world.repave(route.changed)
		route.changed = INF


func load_route(path: String) -> void:
	if path == ROAM:
		load_roam(roam_from)
		return
	if path.begins_with(Tours.PATH):
		var id := path.trim_prefix(Tours.PATH)
		if Streets.shared() == null or not Tours.all().has(id): return
		var km := Tours.closest(id, tour_km)
		var t := Tours.load_tour(id, km)
		if t == null: return
		ui.set_roam(null)
		world.real = true
		_take_route(t, path)
		ui.show_lengths(Tours.lengths(id), km)
		_tell_route()
		return
	var r := Route.new()
	var problem := r.load_gpx(path)
	if problem != "":
		if route != null:
			ui.add_route(route_path, route.name)   # selects the old one again
		ui.show_error("%s: %s" % [path.get_file(), Lang.t(problem)])
		return
	ui.set_roam(null)
	world.real = ui.real.button_pressed
	_take_route(r, path)
	ui.show_lengths([], 0)
	_tell_route()


func _take_route(r: Route, path: String) -> void:
	route = r
	glide = Glide.new()
	route_path = path
	ui.add_route(path, r.name)
	if r is Roam:
		ui.set_roam(r)
	else:
		ui.show_route(r)
	engine.reset()
	shown_distance = 0.0
	if patient: ui.show_loading(true)
	world.load_route(r)
	fresh_route = true
	loading = patient
	if not patient:
		world.finish_loading(0.0)
		ui.show_loading(false)
	snap_camera = true


func set_bike(id: String) -> void:
	set_rider(id if BikeKit.BIKES.has(id) else rider.bike, rider.who)


func set_figure(id: String) -> void:
	set_rider(rider.bike, id if RiderKit.RIDERS.has(id) else rider.who)


## What the rider wears: any part of RiderKit.outfit, the rest is the team kit.
func set_outfit(wear: Dictionary) -> void:
	set_rider(rider.bike, rider.who, wear)


func _leave_wardrobe() -> void:
	ui.outfit_button.grab_focus()
	snap_camera = true
	_save_settings()


func set_rider(bike: String, who: String, wear := rider.outfit) -> void:
	wear = RiderKit.outfit(wear)
	if bike == rider.bike and who == rider.who and wear == rider.outfit:
		return
	rider.free()
	rider = Cyclist.new(bike, who, wear)
	add_child(rider)
	ui.show_bike(bike)
	UI.select(ui.figures, who)


func set_season(mode: String) -> void:
	world.set_weather(mode)
	sound.rain = world.weather.look.much if world.weather.look.falls == 1 else 0.0
	UI.select(ui.seasons, world.weather.mode)


## Tunes the radio. By hand: another player starts when it is chosen and stops when something else is.
func set_music(to: String, by_hand := false) -> void:
	if to == Radio.AUX and not Mpris.possible() or to not in ui.radio.order: to = ""
	if by_hand and channel == Radio.AUX and to != channel: other.pause()
	if by_hand and to == Radio.AUX: other.play()
	channel = to
	music.genre = "" if to == Radio.AUX else to
	tasting = 16.0


func _show_music() -> void:
	other.on = channel == Radio.AUX or ui.radio.visible
	other.duck(channel == Radio.AUX and state == State.RIDE and voice.is_processing())
	if ui.radio.visible: tasting = maxf(tasting, 1.0)
	if channel == Radio.AUX: ui.radio.show_now(channel, other.title, other.artist, other.cover, -1, other.playing, other.called if other.id != "" else "")
	elif channel == "": ui.radio.show_now("", "", "", null, -1, false)
	else: ui.radio.show_now(channel, music.song.name, music.song.artist, ui.radio.cover(channel, music.number), music.number, music.on)
	ui.station.text = "" if channel == "" else other.called if channel == Radio.AUX else ui.radio.stations[channel].station


func set_time(mode: String) -> void:
	world.daylight.set_mode(mode)
	world.set_haze()
	sound.night = world.daylight.look.lamps > 0.8
	UI.select(ui.times, world.daylight.mode)


func _sync_polar() -> void:
	polar.sync(logbook, float(ui.zones.heart[3]))


func _older() -> PackedStringArray:
	return PackedStringArray() if logbook.asked_old else Logbook.nameless()


## One thing after the other in the red strip.
func tell(text: String, seconds := 5.0, what := "") -> void:
	notices.append([text, seconds, what])


func _next_notice() -> void:
	if clock < cue_until or notices.is_empty() or state != State.RIDE:
		return
	var n: Array = notices.pop_front()
	cue_text = n[0]
	cue_until = clock + n[1]
	cue_block = maxf(cue_block, engine.distance + 40.0)
	if n[2] != "":
		sound.play(n[2], 0.7)


func _accept_ftp() -> void:
	var own: bool = ui.zones.power == UI.DEFAULT_ZONES.power or ui.zones.power == UI.zones_of(ui.ftp.value)
	ui.ftp.value = workout.result
	if own:                       # zones that nobody has set by hand follow
		ui.zones.power = UI.zones_of(ui.ftp.value)
	group.ftp = int(ui.ftp.value)
	workout.result = 0
	ui.accept_button.visible = false
	_save_settings()


func _group_sound() -> void:
	if state == State.RIDE and group.stage == group.Stage.MEETING:
		sound.play("best" if group.result_time > 0.0 and group.victory else "hello", 0.6)


func _leave() -> void:
	group.following = false
	sensors.set_erg(0)


func _follow() -> void:
	if state != State.RIDE or group.racing:
		return
	if workout.active():
		cue_text = "First finish the workout"
		cue_until = clock + 2.0
		return
	if group.stage == group.Stage.ALONE:
		group.appear(group.CALLED)
	elif group.stage != group.Stage.MEETING:
		return
	elif group.following:
		_leave()
		group.part()
	elif not sensors.is_lost("power"):
		group.following = true
		group.result_time = 0.0
		sensors.set_erg(group.target())
	tile_wait = 0.0


func _can_sprint() -> bool:
	return route.length - engine.distance > 40.0 and not sensors.is_lost("power")


func _sprint() -> void:
	if state != State.RIDE or group.stage != group.Stage.MEETING or not (group.racing or _can_sprint()):
		return
	_leave()
	group.sprint()
	tile_wait = 0.0


func start_ride() -> void:
	_leave()
	group.reset(int(ui.ftp.value))
	race.stop()
	_end_chase()
	_save_ride()
	loading = false
	eager = false
	if route is Roam and state != State.MENU and not fresh_route:
		load_roam(roam_from)      # back to the start with an open choice of ways
	last = _choice()
	_save_settings()
	fresh_route = false
	calibration.reset()
	engine.reset()
	engine.mass = ui.weight.value + rider.kit.mass
	engine.air = rider.kit.get("air", 1.0)
	recorder = Recorder.new()
	album.reset()
	album_seen = 0
	ghost.load_best(route, _key(), rider)
	stretches.reset(_key())
	if effort != "" and route is not Roam: workout = Workout.over(route, effort, int(ui.ftp.value), engine.mass)
	else: workout = Workout.new(ui.workouts.get_selected_metadata(), int(ui.ftp.value))
	workout.zones = ui.zones.heart
	resting = false
	still = 0.0
	drinks = 0
	too_high = 0.0
	group.quiet = workout.active()
	workout.advice = _lever
	_refresh_daily()
	seen_before = {marks = 0, bridges = 0, fresh = 0.0, stretch = 0, won = 0, met = 0}
	explorer.reset()
	notices.clear()
	efforts.clear()
	for w: int in Logbook.WINDOWS: efforts[w] = [logbook.record(w), 0.0, 0, false, 0.0]
	shown_distance = 0.0
	cue_text = ""
	cue_block = 0.0
	if state == State.MENU:
		if route is Roam and ui.start_at.text != roam_from:
			load_roam(ui.start_at.text)
		sensors.connect_devices()
	ui.slider.max_value = maxf(500, ceilf(group.ftp * 1.75 / 5) * 5)
	ui.slider.value = sensors.sim_power
	world.finish_loading(0.0)
	state = State.RIDE
	snap_camera = true
	ui.show_page("ride")
	if workout.active():
		var learnt := 1.0 if workout.id in ["ramp", "twenty"] else logbook.level(workout.id, ui.ftp.value)
		workout.ease = learnt
		if absf(learnt - 1.0) > 0.005: tell(Lang.t("%s at %d %%   because of how the last one went", [workout.label, roundi(learnt * 100.0)]), 6.0)
		_announce()


func toggle_pause() -> void:
	if state == State.PAUSE:
		resume()
	elif state == State.RIDE:
		calibration.reset()
		_leave()
		state = State.PAUSE
		_show_result("Paused", "")
		ui.show_page("pause")


func resume() -> void:
	still = 0.0
	state = State.RIDE
	ui.show_page("ride")


func finish() -> void:
	_leave()
	state = State.FINISH
	var before := ghost.keep(route, _key(), recorder.track, recorder.seconds)
	var title := "Finished!"
	if before > 0.0 and recorder.seconds < before:
		title = Lang.t("New best!   %s faster", UI.gap(before - recorder.seconds))
		sound.play("best", 0.8)
	var saved := _save_ride()
	_keep_picture()
	_show_result(title, saved)
	if before > 0.0 and recorder.seconds >= before:
		ui.dialog_text.text += Lang.t("\nYour best on this route  %s   (%s ahead)", [UI.clock(before), UI.gap(recorder.seconds - before)])
	ui.show_page("finish")


## From the pause: the ride is over although the route is not.
func end_ride() -> void:
	if state != State.PAUSE: return
	state = State.FINISH
	var saved := _save_ride()
	_keep_picture()
	_show_result("Ride ended", saved)
	ui.show_page("finish")


## Where a picture is worth it: at a landmark, best at a new one, by the river, and once in any case.
func _look_around(dt: float) -> void:
	var score := 1.0
	var text := ""
	var at := Vector3.ZERO
	if world.town:
		var seen: int = explorer.passed.size()
		if seen > album_seen:
			var id: String = explorer.passed.keys()[-1]
			var p := Explorer.spot(id) - route.origin
			at = Vector3(p.x, rider.position.y, p.y) - rider.position
			text = Lang.t(Explorer.STAMPS.get(id, ""))
			score = 4.0
		album_seen = seen
		if score < 2.0 and life.river > 0.6:
			score = 3.0
			text = Lang.t("By the Rhine")
	if text == "" and world.town:
		var where := world.place_at(shown_distance)
		text = ", ".join([where[2], where[0]].filter(func(t: String) -> bool: return t != ""))
	album.step(dt, score, text, rider.global_transform, at, view == "first")


func _keep_picture() -> void:
	if album.best and recorder.file != "": album.save(album.best, recorder.file.get_basename())


## A picture of what is seen now, without the display.
func take_picture() -> void:
	if _picturing: return                 # pressed twice: the second would remember a hidden display
	_picturing = true
	var shown := ui.visible
	ui.visible = false
	fly.show_display(false)
	for i in 2: await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	ui.visible = shown
	fly.show_display(state == State.FLY)
	_picturing = false
	if picture == null or picture.is_empty(): return
	album.save(picture, "picture " + Time.get_datetime_string_from_system().replace(":", "-"))
	sound.play("beep", 0.4)
	cue_text = "Picture saved   (F12)"
	cue_until = clock + 2.0


func to_menu() -> void:
	_leave()
	group.hide()
	race.stop()
	_end_chase()
	ghost.hide()
	_save_ride()
	if route is Roam:
		load_roam(roam_from)
	engine.reset()
	shown_distance = 0.0
	if patient: loading = true
	else: world.finish_loading(0.0)
	state = State.MENU
	snap_camera = true
	ui.show_page("menu")
	_offer_again()


func _save_ride() -> String:
	var path := recorder.save()
	if path != "":
		var ride := Logbook.digest(recorder.points, recorder.began, ui.ftp.value, recorder.real, workout.id if workout.elapsed > 0.7 * workout.total or workout.result > 0 else "")
		ride.merge({file = recorder.file, route = route.name if route is not Roam else "Free roam", did = workout.id, ease = workout.ease, turned = workout.turned, went = workout.went(), ratings = workout.ratings})
		logbook.add(ride)
		saved_ride = ride
		explorer.save()
	ui.save_button.visible = recorder.failed
	recorder = Recorder.new() if path != "" and state != State.FINISH else recorder
	return path


func _save_again() -> void:
	var path := _save_ride()
	if path != "": _keep_picture()
	_show_result(ui.dialog_title.text, path)


func _show_result(title: String, saved: String) -> void:
	ui.dialog_title.text = title
	var short: Dictionary = saved_ride if saved != "" else Logbook.digest(recorder.points, recorder.began, ui.ftp.value, recorder.real)
	var facts := [["Distance", Lang.t("%.2f km", (minf(engine.distance, route.length) + recorder.base) / 1000.0)], ["Time", UI.clock(recorder.seconds)],
		["Average speed", Lang.t("%.1f km/h", (engine.distance + recorder.base) / maxf(recorder.seconds, 0.1) * 3.6)], ["Average power", Lang.t("%d W", roundi(recorder.mean_power()))],
		["Work", Lang.t("%d kJ", roundi(recorder.work / 1000.0))], ["Climbing", Lang.t("%d m", roundi(short.climb))]]
	if recorder.mean_heart() > 0: facts.append(["Average pulse", Lang.t("%d bpm", roundi(recorder.mean_heart()))])
	if short.load > 0.0: facts.append(["Load", str(roundi(short.load))])
	var special := []
	var lines := []
	if explorer.fresh > 50.0 or explorer.fresh_stamps > 0:
		special.append(Lang.t("New streets  %.1f km%s", [explorer.fresh / 1000.0, Lang.t("   ·   new landmarks  %d", explorer.fresh_stamps) if explorer.fresh_stamps > 0 else ""]))
	for w: int in efforts:
		if recorder.real and efforts[w][0] > 0.0 and efforts[w][1] > efforts[w][0]:
			special.append(Lang.t("Record over %s   %d W   (+%d)", [Logbook.WINDOWS[w], roundi(efforts[w][1]), maxi(roundi(efforts[w][1] - efforts[w][0]), 1)]))
	if race.result != "": special.append(Lang.t("Race") + "   " + race.result.replace("  ·  ", "   ·   "))
	if group.met > 0:
		lines.append(Lang.t("Met other riders  once" if group.met == 1 else "Met other riders  %d times", [] if group.met == 1 else [group.met]) + (Lang.t("   ·   sprints won  %d of %d", [group.won, group.sprints]) if group.sprints > 0 else ""))
	if stretches.done > 0:
		lines.append(Lang.t("Timed stretches  %d", stretches.done))
	ui.accept_button.visible = workout.result > 0 and recorder.real
	if workout.result > 0:
		special.append(Lang.t("FTP test   %d W%s   (now %d W)", [workout.result, "" if recorder.real else " with simulated power, so it does not count", roundi(ui.ftp.value)]))
		ui.accept_button.text = Lang.t("Use %d W as my FTP", workout.result)
	if workout.id != "" and workout.elapsed > 1.0:
		lines.append(Lang.t("%s   ·   %d %% on target%s", [workout.label, roundi(100.0 * workout.hit / workout.elapsed), "" if workout.active() else "   ·   done"]))
	if not workout.ratings.is_empty():
		var by := [0, 0, 0]
		for r: Dictionary in workout.ratings: by[r.grade] += 1
		var words := []
		for k: int in [2, 1, 0]: if by[k] > 0: words.append("%d %s" % [by[k], Lang.t(Workout.WORDS[k])])
		lines.append(Lang.t("Intervals") + "   " + ", ".join(words))
	_refresh_daily()
	lines.append(daily.line())
	if not recorder.real: lines.append(Lang.t("Simulated power: it counts as time and distance only."))
	if saved != "":
		lines.append(Lang.t("Saved, also as FIT for Strava and others"))
	elif recorder.failed:
		special.push_front(Lang.t("The ride could not be saved. Is the disk full? Make room and try again."))
	ui.dialog_text.text = "\n".join(lines)
	var seen := album.best if state == State.FINISH else null
	ui.show_facts(facts, special, ImageTexture.create_from_image(seen) if seen else null, album.caption)


func next_view() -> void:
	view = VIEWS[(VIEWS.find(view) + 1) % VIEWS.size()]
	snap_camera = true


## Fly mode: leaves the bicycle where it is and looks at the map from the air. A ride is paused meanwhile.
func toggle_fly() -> void:
	if state == State.FLY:
		fly.stop()
		world.focus = null
		world.finish_loading(shown_distance)
		state = before_fly
		snap_camera = true
		ui.visible = true
		ui.show_page({State.MENU: "menu", State.PAUSE: "pause", State.FINISH: "finish"}[state])
		return
	if state == State.RIDE:
		toggle_pause()
	if state == State.MENU and Streets.shared() and not (route.in_city and world.real):
		load_roam(roam_from)              # the city is what there is to see
	before_fly = state
	state = State.FLY
	ui.visible = false
	var here := route.at(shown_distance)
	fly.start(here + Vector3(route.origin.x, 0, route.origin.y), -rider.global_basis.z)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_F3 and not ui.page_open():
		toggle_fly()
		return
	if event.pressed and not event.echo and event.keycode == KEY_F12:
		take_picture()
		return
	if event.pressed and not event.echo and event.keycode == KEY_F11:
		set_full_screen(get_window().mode != Window.MODE_FULLSCREEN)
		return
	if state == State.FLY:
		return
	if event.pressed and not event.echo and event.keycode == KEY_T and not ui.page_open():
		ui.radio.open(true)
		return
	if not event.pressed or state == State.MENU:
		return
	match event.keycode:
		KEY_SPACE, KEY_ESCAPE:
			if not event.echo:
				toggle_pause()
		KEY_M:
			if not event.echo:
				ui.volume.value = 0.0 if ui.volume.value > 0.0 else 70.0
				cue_text = "Sound off   (M)" if ui.volume.value == 0.0 else "Sound on   (M)"
				cue_until = clock + 1.5
		KEY_L:
			if not event.echo:
				var modes := Daylight.MODES.keys()
				set_time(modes[(modes.find(world.daylight.mode) + 1) % modes.size()])
				cue_text = Daylight.MODES[world.daylight.mode] + "   (L)"
				cue_until = clock + 1.5
		KEY_K:
			if not event.echo:
				var modes := Weather.MODES.keys()
				set_season(modes[(modes.find(world.weather.mode) + 1) % modes.size()])
				cue_text = Weather.MODES[world.weather.mode] + "   (K)"
				cue_until = clock + 1.5
		KEY_N:
			if not event.echo:
				if event.shift_pressed or channel == "": ui.radio.step(1)
				else: ui.radio.pressed.emit("next")
		KEY_V:
			if not event.echo:
				next_view()
		KEY_R:
			if not event.echo and state == State.RIDE:
				group.cycle()
		KEY_F:
			if not event.echo:
				_follow()
		KEY_S:
			if not event.echo:
				_sprint()
		KEY_UP:
			if not group.following:
				ui.slider.value += 10
		KEY_DOWN:
			if not group.following:
				ui.slider.value -= 10
		KEY_E:
			if not event.echo:
				_race()
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
			turn_workout(1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			turn_workout(-1)
		KEY_LEFT:
			steer(-1)
		KEY_RIGHT:
			steer(1)
		KEY_B:
			if not event.echo:
				turn_back()


## A game controller: A and B choose and go back, as everywhere; the rest is for the ride.
func _unhandled_input(event: InputEvent) -> void:
	if event is not InputEventJoypadButton or not event.pressed or state not in [State.RIDE, State.PAUSE] or ui.radio.visible: return
	if event.button_index in [JOY_BUTTON_START, JOY_BUTTON_B]:
		toggle_pause()
		return
	if state != State.RIDE: return
	match event.button_index:
		JOY_BUTTON_LEFT_SHOULDER: steer(-1)
		JOY_BUTTON_RIGHT_SHOULDER: steer(1)
		JOY_BUTTON_X: next_view()
		JOY_BUTTON_Y: _follow()
		JOY_BUTTON_BACK: ui.radio.open(true)
		JOY_BUTTON_DPAD_UP: if not group.following: ui.slider.value += 10
		JOY_BUTTON_DPAD_DOWN: if not group.following: ui.slider.value -= 10
		JOY_BUTTON_DPAD_LEFT: turn_workout(-1)
		JOY_BUTTON_DPAD_RIGHT: turn_workout(1)


func _physics_process(dt: float) -> void:
	if state != State.RIDE:
		return
	if (group.following or group.racing) and sensors.is_lost("power"):
		_leave()
		group.racing = false
		group.result = "Power signal lost"
		group.result_time = 5.0
	_watch_rest(dt)
	if resting:                       # rolls out, and then everything waits
		engine.limit = 0.0
		if engine.speed > 0.0: engine.step(0.0, 0.0, dt)
		_ahead()
		return
	calibration.observe(sensors)
	surface = _surface_at(engine.distance)
	engine.crr = RideEngine.CRR + RideEngine.ROUGH[surface] * float(rider.kit.get("rough", 1.0))
	engine.limit = route.bend_limit(engine.distance, engine.speed)
	engine.shelter = maxf(group.shelter(), race.shelter(engine.distance))
	engine.step(sensors.power, route.grade_at(engine.distance), dt)
	recorder.add(dt, engine, route, sensors)
	if recorder.due(): recorder.keep_safe(_about())
	_care(dt)
	_train(dt)
	_time_stretches()
	_explore()
	_watch_records()
	_watch_daily(dt)
	_run_race(dt)
	var count := ceili(group.countdown) if group.racing and not group.lining_up else 0
	group.step(route, engine, dt)
	if group.racing and not group.lining_up and count > ceili(group.countdown):
		sound.play("beep" if group.countdown > 0.0 else "go", 0.7)
	_ahead()


func _ahead() -> void:
	if route is Roam:
		route.plan(engine.distance)
		route.changed = INF       # only longer, nothing to build again
	elif engine.distance >= route.length - 6.0:   # the finish gate
		finish()


## A closed lid in the middle of a ride: the clock on the wall has gone on, that of the computer has not.
func _watch_sleep() -> void:
	var now := Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0
	var gone := now - wall
	wall = now
	if gone < 20.0 or gone > 1e8 or loading or state != State.RIDE: return
	toggle_pause()
	ui.dialog_text.text = Lang.t("The computer was asleep; the ride has waited for you.") + "\n" + ui.dialog_text.text


func _process(dt: float) -> void:
	dt = minf(dt, 0.25)
	clock += dt
	_watch_sleep()
	if state == State.RIDE:
		shown_distance = engine.distance + engine.speed * (Engine.get_physics_interpolation_fraction() - 1.0) / Engine.physics_ticks_per_second
		crank = fmod(crank + sensors.cadence / 60.0 * TAU * dt, TAU)
	elif state == State.MENU:
		crank = fmod(crank + 0.9 * TAU * dt, TAU)
	if state == State.FLY:
		fly.move(dt)
		world.focus = fly.pos
	if loading: _load_on()
	else: world.update(shown_distance, cam.position)
	if state == State.MENU and by_hand and not loading and world.town and Engine.get_process_frames() % 12 == 0: world.warm_up()
	if state == State.RIDE:
		if by_hand: graphics.watch(dt)
		_look_around(dt)
	_place_rider(dt)
	if state == State.FLY:
		fly.world_state = Lang.t("%d of %d pieces of land loading", [world.jobs.size(), world.chunks.size() + world.jobs.size()]) if not world.jobs.is_empty() else "land complete"
		fly.show_from(cam, route.origin, dt)
		world.clear_leaves(1.0)
	else:
		_place_camera(dt)
	world.shift_credit(UI.MENU_WIDE if (ui.menu.visible or ui.wardrobe.visible) and ui.visible else 100.0 if ui.ride.visible and ui.visible else 0.0, not ui.covered())
	_next_notice()
	_make_sound(dt)
	_make_music(dt)
	_show_music()
	host.language = voice.language
	host.step(dt, channel if state == State.RIDE and not resting else "", music, workout, voice.is_processing(), race.on or group.racing, recorder.seconds, world.weather.look)
	world.daylight.update(dt, rider.position, rider.basis.orthonormalized(), rider.front_lamp, route.origin, state in [State.RIDE, State.PAUSE])
	life.night = world.daylight.look.lamps > 0.8
	life.weather = world.weather.look
	life.dim = world.daylight.look.lamps
	world.weather.update(dt, rider.position if state != State.FLY else cam.position, route.origin, world.town != null)
	if state != State.PAUSE:
		life.update(dt, Streets.shared() if world.town else null, route, shown_distance, state == State.RIDE, fly.pos if state == State.FLY else null)
		secrets.update(dt, life.net, route, shown_distance, state == State.RIDE, world.weather.look, world.daylight.look.lamps, life)
	sound.river = life.river
	if ghost.visible:
		ghost.place(route, recorder.seconds, shown_distance)
	if group.visible:
		group.place(route, shown_distance, engine.speed)
	if race.visible:
		race.place(route, shown_distance, engine.distance, engine.speed, dt if state == State.RIDE else 0.0)
	tile_wait -= dt
	if state == State.RIDE and tile_wait <= 0.0:
		tile_wait = 0.1
		_update_display()
	if by_hand: graphics.pace(dt, _scene())


## What there is to see, for the number of pictures. Loading goes on with every picture, so it gets all of them.
func _scene() -> String:
	if ui.hidden_world() and not loading and not busy: return "page"
	if state in [State.RIDE, State.FLY] or loading or busy or ui.curtain.visible or ui.wardrobe.visible: return "ride"
	return "still" if state in [State.PAUSE, State.FINISH] and not ui.radio.visible else "menu"


func _train(dt: float) -> void:
	if not workout.active() or sensors.is_lost("power"):
		return
	var was := workout.index
	var rated := workout.ratings.size()
	var event := workout.step(dt, sensors.power, sensors.cadence, sensors.heart if not sensors.is_lost("hr") else 0.0, engine.distance)
	if workout.index != was:
		_end_chase()
	if workout.ratings.size() > rated:
		var r: Dictionary = workout.ratings[-1]
		tell(Lang.t("%s   %d W for %d   %d rpm ±%d", [Lang.t(Workout.WORDS[r.grade]).capitalize(), roundi(r.watts), r.target, roundi(r.cadence), roundi(r.sway)]), 5.0)
		voice.say([["uneven", "well", "very"][r.grade]])
	if workout.index != was and workout.active() and workout.hard(workout.index):
		_begin_chase()
	_hunt(dt)
	match event:
		"tick": sound.play("beep", 0.6)
		"step":
			sound.play("go", 0.7)
			_announce()
		"end":
			sound.play("best", 0.8)
			sensors.set_erg(0)
			group.quiet = false
			tell("Workout done   ride on as you like", 8.0)
			voice.say(["done", "ridden"])
	if workout.result > 0 and not workout.told:
		workout.told = true
		tell(Lang.t("Test done   %d W%s", [workout.result, "   pause to take it over as your FTP" if recorder.real else " with simulated power"]), 12.0, "best")
	if workout.active() and sensors.erg_target != workout.target():
		sensors.set_erg(workout.target())


func _city_place() -> Vector2:
	var p := route.at(engine.distance)
	return Vector2(p.x, p.z) + route.origin


func _time_stretches() -> void:
	if not world.town:
		return
	stretches.step(_city_place(), engine.distance, recorder.seconds)
	while not stretches.news.is_empty():
		var n: Array = stretches.news.pop_front()
		if n[0] == "end":
			var better: bool = n[3] == 0.0 or n[2] < n[3]
			tell("%s   %s   %s" % [n[1], UI.gap(n[2]), Lang.t("first time") if n[3] == 0.0 else Lang.t("new best, %s faster", UI.gap(n[3] - n[2])) if better else Lang.t("%s behind your best", UI.gap(n[2] - n[3]))], 7.0, "best" if better else "go")


## A hard interval begins: a tram, where one can run ahead, or else one of the three.
func _begin_chase() -> void:
	var s: Array = workout.steps[workout.index]
	var far := clampf(float(s[1]) * 0.55, 30.0, 110.0)
	hunted = life.hunt_tram(route, engine.distance, far + 25.0) if world.town and s[1] >= 60 else null
	if hunted: far += 25.0
	else: group.chase(2 if s[2] >= 1.2 else 1 if s[2] >= 1.0 else 0, far)
	chase.start(far, float(workout.target()), float(s[1]))


func _hunt(dt: float) -> void:
	if not chase.on: return
	var got := chase.step(dt, sensors.power)
	if hunted and (hunted.gone or hunted.lead < 0.0):      # the rails turn off: somebody else is ahead there
		hunted = null
		group.chase(1, chase.gap)
	if hunted: hunted.lead = chase.gap + 1.0
	elif group.stage == group.Stage.CHASE: group.gaps[group.selected] = maxf(chase.gap, 1.6)
	ui.quarry = "%s  %d m" % [Lang.t("Tram") if hunted else group.NAMES[group.selected], roundi(chase.gap)]
	if got:
		tell(Lang.t("Caught %s!", ("the tram" if hunted else group.NAMES[group.selected])), 4.0, "best")
		_end_chase()


func _end_chase() -> void:
	if chase.on and chase.gap > 1.0 and state == State.RIDE: tell(Lang.t("%s got away by %d m", ["The tram" if hunted else group.NAMES[group.selected], roundi(chase.gap)]), 4.0)
	if hunted:
		hunted.lead = -1.0
		hunted = null
	group.end_chase(chase.caught)
	chase.on = false
	ui.quarry = ""


## The resistance level for a power, on a bike whose lever nobody but the rider can move.
func _lever(watts: int) -> String:
	var l := _level(watts)
	return Lang.t("level %d", l) if l > 0 else ""


## 0 if it is not known.
func _level(watts: int) -> int:
	if not sensors.gr7 or sensors.erg_mode() != "Manual target": return 0
	var rpm := clampf(roundf(sensors.cadence / 5.0) * 5.0, 70.0, 100.0) if sensors.cadence > 60.0 else 85.0
	var l := calibration.suggest(sensors.bike_id, watts, rpm)
	return 0 if l.is_empty() else l[0]


func _race() -> void:
	if state != State.RIDE: return
	if race.on:
		race.stop()
		group.quiet = workout.active()
		return
	if workout.active() or group.racing or group.following or sensors.is_lost("power"): return
	if not race.can(route, engine.distance):
		tell("Too close to the finish for a race", 3.0)
		return
	group.stage = group.Stage.ALONE
	group.crew.clear()
	group.quiet = true
	race.start(route, engine, group.ftp * float(group.memory.race().form))


func _run_race(dt: float) -> void:
	if race.on and sensors.is_lost("power"):
		_race()
		tell("Power signal lost   the race is off", 4.0)
	var before := ceili(race.countdown)
	race.step(route, engine, dt)
	if race.on and before > ceili(race.countdown):
		sound.play("beep" if race.countdown > 0.0 else "go", 0.7)


func _raced(place: int) -> void:
	group.memory.raced(place, race.riders.size() + 1)
	group.quiet = workout.active()
	group.ahead = 600.0
	sound.play("best" if place <= 3 else "go", 0.8)
	_count("race", 1.0)


func _refresh_daily() -> void:
	daily.save()
	daily.open(_key(), Logbook.day_of(int(Time.get_unix_time_from_system())), Streets.shared() != null)
	ui.daily_line.text = daily.line()
	var today := Logbook.day_of(int(Time.get_unix_time_from_system()))
	var o := plan.at(today, logbook, today)
	if plan.on and not plan.over(today): ui.daily_line.text += "\n" + Lang.t("Plan:  %s", Workout.entry(o.workout)[0] if not o.is_empty() else "a day off")


func _count(what: String, amount: float) -> void:
	if daily.add(what, amount):
		tell(Lang.t("Today's task done   %s%s", [daily.task[1], Lang.t("   %d days in a row", daily.streak) if daily.streak > 1 else ""]), 7.0, "best")


func _watch_daily(dt: float) -> void:
	if daily.finished: return
	var now := {marks = explorer.passed.size(), bridges = explorer.passed.keys().filter(func(id: String) -> bool: return Landmarks.BRIDGES.has(id)).size(), fresh = explorer.fresh, stretch = stretches.done, won = group.won, met = group.met}
	for k: String in now:
		if now[k] > seen_before.get(k, 0): _count("sprint" if k == "won" else k, now[k] - seen_before.get(k, 0))
	seen_before = now
	if engine.speed < 1.0: return
	_count("ride", dt)
	if sensors.power >= ui.zones.power[0] and sensors.power < ui.zones.power[1]: _count("zone2", dt)
	if sensors.cadence >= 90.0: _count("spin", dt)
	if world.town and life.river > 0.5: _count("river", dt)


func _explore() -> void:
	if not world.town:
		return
	explorer.step(Streets.shared(), _city_place())
	while not explorer.news.is_empty():
		var n: Array = explorer.news.pop_front()
		if n[0] == "stamp":
			tell(Lang.t("New landmark   %s   %d of %d", [n[1], n[2], Explorer.STAMPS.size()]), 6.0, "best")
			if Guide.FACTS.has(n[3]): tell(Guide.about(n[3]), 8.0)
		else:
			tell(Lang.t("%s   %d %% of the streets ridden", [n[1], n[2]]) if n[2] < 100 else Lang.t("%s   every street ridden!", n[1]), 6.0, "best")


func _found_secret(id: String) -> void:
	if id.begins_with("gnome") and id != "gnomes": tell(Lang.t("A cycling garden gnome!   %d of %d", [secrets.gnomes_found(), Secrets.GNOMES.size()]), 6.0, "best")
	else: tell(Lang.t("Secret found   %s   %d of %d", [Secrets.LIST[id].name, secrets.count(), Secrets.LIST.size()]), 7.0, "best")
	explorer.save()


## Tells about a new best power once it is over.
func _watch_records() -> void:
	var now := recorder.points.size()
	if not recorder.real or now == records_at:
		return
	records_at = now
	for w: int in efforts:
		var e: Array = efforts[w]
		e[4] += recorder.points[-1][2] - (recorder.points[now - 1 - w][2] if now > w else 0)
		if now >= w and e[4] / w > e[1]:
			e[1] = e[4] / w
			e[2] = now
		if e[0] > 0.0 and e[1] >= e[0] + 1.0 and not e[3] and now - e[2] > 6:
			e[3] = true
			tell(Lang.t("New %s record   %d W   +%d", [Logbook.WINDOWS[w], roundi(e[1]), roundi(e[1] - e[0])]), 6.0, "best")


func _surface_at(d: float) -> int:
	var land: Variant = world._land_at(d)
	if land == null:
		return 0
	var i: int = int(d / Route.STEP) - land.first
	return clampi(land.surface[i], 0, 2) if i >= 0 and i < land.surface.size() else 0


func _make_sound(dt: float) -> void:
	var riding := state == State.RIDE
	listen_wait -= dt
	if listen_wait <= 0.0:
		listen_wait = 1.0
		var net := Streets.shared()
		if net and world.town:
			var p := fly.pos if state == State.FLY else route.at(shown_distance) + Vector3(route.origin.x, 0, route.origin.y)
			sound.listen(net, Vector2(p.x, p.z))
		else:
			sound.urban = 0.0
			sound.woods = 0.4
	sound.update(dt, riding, engine.speed, sensors.cadence, surface, engine.shelter / group.SHELTER, engine.braking)


## Watts and cadence make the music: the watts say how wild it is, the cadence how fast. In a workout these are the prescribed ones, so that
## the rider can follow the music (a plan made easier keeps its wild parts); otherwise those of the rider. It builds up to a hard interval, a sprint or a race.
func _make_music(dt: float) -> void:
	tasting = maxf(tasting - dt, 0.0)
	if state != State.RIDE:
		music.effort = 0.85
		music.update(dt, state == State.MENU and tasting > 0.0, 2, 88.0)
		push = 0.0
		return
	var energy := 0
	var soon := INF
	var then := 0
	var cadence: float = sensors.cadence
	if sensors.is_lost("cadence") and sensors.power > 20.0: cadence = 85.0      # nobody measures it
	var part := workout.index if workout.active() else -1
	var racing: bool = race.on or group.racing
	var count: float = race.countdown if race.on else group.countdown
	if racing: part = 1000 if count > 0.0 else 1001
	if workout.active() and not racing:
		var s: Array = workout.steps[workout.index]
		push = 1.05 if workout.testing() and workout.id == "twenty" else lerpf(s[2], s[3], clampf(workout.gone / s[1], 0.0, 1.0))
		energy = Music.level_for(push)
		soon = workout.left()
		cadence = _asked_cadence(workout.index, push)
		music.next_cadence = 0.0
		if workout.index + 1 < workout.steps.size():
			var share: float = workout.steps[workout.index + 1][2]
			then = Music.level_for(share)
			music.next_cadence = _asked_cadence(workout.index + 1, share)
	else:
		music.next_cadence = 0.0
		var share: float = sensors.power / ui.ftp.value
		push = 1.05 if racing and part != music_step and count <= 0.0 else lerpf(push, share, 1.0 - exp(-dt / (4.0 if share > push else 7.0)))
		energy = Music.level_for(push, music.level)
		if racing:
			soon = count if count > 0.0 else INF
			then = 3
			if count > 0.0: energy = mini(energy, 1)
		elif push > 0.6 and route.mean_grade(engine.distance, engine.distance + 40.0) > 0.035: energy = mini(energy + 1, 3)
	music.effort = push
	music.update(dt, not resting, energy, cadence, soon, then, voice.is_processing() or host.is_processing())
	if part != music_step:
		music_step = part
		music.hit()


## The cadence a step of the workout asks for; one that suits the watts when it does not say.
func _asked_cadence(index: int, share: float) -> float:
	var more: Dictionary = workout.steps[index][5]
	return (more.rpm[0] + more.rpm[1]) / 2.0 if more.has("rpm") else clampf(remap(share, 0.5, 1.0, 84.0, 92.0), 82.0, 95.0)


func _place_rider(dt: float) -> void:
	var d := shown_distance
	var way := glide.step(route, d)
	rider.transform = Transform3D(Basis.looking_at(way.dir), way.pos + Vector3.UP * 0.015)
	# lean into bends, and rock gently with the pedals
	lean = lerpf(lean, clampf(atan(way.bend * engine.speed * engine.speed / 9.81), -0.45, 0.45), 1.0 - exp(-dt * 4.0))
	var rock := sin(crank) * 0.018 if sensors.cadence > 0.0 or state == State.MENU else 0.0
	rider.rotate_object_local(Vector3.BACK, lean + rock)
	rider.pose(crank, fmod(d, rider.kit.wheel * TAU) / rider.kit.wheel)
	rider.set_first_person(view == "first" and state != State.MENU and state != State.FLY)


## Up and down, and to the side: what stones and gravel do to the view.
func _shake() -> Vector2:
	if state != State.RIDE or not ui.shaking.button_pressed:
		return Vector2.ZERO
	var t := clock
	return rough * Vector2(sin(t * 71.0) + 0.7 * sin(t * 97.0 + 1.0) + 0.5 * sin(t * 43.0), sin(t * 59.0 + 2.0) + 0.6 * sin(t * 83.0)) * 0.5


func _place_camera(dt: float) -> void:
	rough = lerpf(rough, [0.0006, 0.0034, 0.0046][surface] * clampf(engine.speed / 6.0, 0.0, 1.3), 1.0 - exp(-dt * 5.0))
	rush = lerpf(rush, smoothstep(5.0, 17.0, engine.speed) if state != State.MENU else 0.0, 1.0 - exp(-dt * 1.5))
	var b := rider.global_transform
	b.basis = Basis.looking_at(-b.basis.z)     # without the leaning
	var from: Vector3
	var to: Vector3
	var fov := 58.0
	if state == State.MENU and ui.wardrobe.visible:
		var eye: Array[Vector3] = ui.wardrobe.camera(dt)
		from = b * eye[0]
		to = b * eye[1]
		fov = 44.0
	elif state == State.MENU:
		var a := sin(clock * 0.15) * 0.35
		from = b * Vector3(2.9 * cos(a) - 0.9, 1.15, -3.4 + 1.5 * sin(a))
		to = b * Vector3(-0.55, 1.0, 0.75)
		fov = 44.0
	elif view == "first":
		# the head sways a little against the pedal stroke
		var sway := 0.006 * sin(crank) if sensors.cadence > 0.0 else 0.0
		from = b * Vector3(sway, 1.50 + absf(sway) * 0.6, -0.17)
		to = b * Vector3(0, -0.77, -4.2)
		fov = 78.0 + 8.0 * rush
		var shake := _shake()
		from += b.basis * Vector3(shake.y * 0.4, shake.x, 0.0)
		to += b.basis * Vector3(shake.y * 2.0, -shake.x * 3.0, 0.0)
	elif view == "side":
		from = b * Vector3(3.4, 1.1, -2.6)
		to = b * Vector3(0, 0.72, -0.05)
		fov = 44.0
	elif view == "overview":
		from = b.origin + b.basis.z * 45.0 + Vector3.UP * 38.0
		to = b.origin - b.basis.z * 25.0
	else:
		from = b * Vector3(0.75, 2.15, 3.5)
		to = b * Vector3(-0.1, 0.72, -3.0)
		fov += 7.0 * rush
		var eye := b * Vector3(0, 1.5, 0)          # comes closer where the corner of a house would stand between
		var free := 1.0
		for x: float in [-0.4, 0.0, 0.4]: free = minf(free, world.free_way(b * Vector3(x, 1.0, 0.3), from + (from - eye).normalized() * 0.4))
		free = clampf(free * 1.1 - 0.12, 0.3, 1.0)
		camera_room = free if snap_camera else lerpf(camera_room, free, 1.0 - exp(-dt * (24.0 if free < camera_room else 1.6)))
		from = eye.lerp(from, camera_room)
	# The overview never needs cockpit-scale depth precision near the lens.
	cam.near = 3.0 if view == "overview" and state != State.MENU else 0.03
	cam.fov = fov
	var goal := Transform3D(Basis.IDENTITY, from).looking_at(to)
	# the position is rigid (it moves with the bike); only turning is smoothed
	var soft := 1.0 if snap_camera or view == "first" or state == State.MENU else 1.0 - exp(-dt * 6.0)
	cam.transform = Transform3D(cam.basis.orthonormalized().slerp(goal.basis, soft), from)
	snap_camera = false
	world.clear_leaves(4.6 if view == "third" else 1.0)


func _update_display() -> void:
	var g := route.grade_at(engine.distance)
	var lost_power := sensors.is_lost("power")
	ui.workout = workout if workout.active() else null
	ui.watts = sensors.power
	ui.slipstream = engine.shelter
	ui.show_pace(group, sensors.erg_mode(), _can_sprint())
	if lost_power and group.stage == group.Stage.MEETING:
		ui.follow.disabled = true
	ui.set_tile("power", "--" if lost_power else str(roundi(sensors.power)))
	ui.set_tile("cadence", "--" if sensors.is_lost("cadence") else str(roundi(sensors.cadence)))
	ui.tiles.heart[0].get_parent().get_parent().visible = sensors.heart > 0 or not sensors.sources.hr in ["sim", "off"]
	ui.set_tile("heart", str(roundi(sensors.heart)) if sensors.heart > 0 and not sensors.is_lost("hr") else "--")
	ui.set_tile("speed", Lang.t("%.1f", (engine.speed * 3.6)))
	ui.set_tile("gradient", Lang.t("%.1f", (g * 100.0)), Route.grade_color(g))
	var notes := []
	for metric in Sensors.METRICS:
		var key: String = sensors.sources[metric]
		if sensors.devices.has(key) and sensors.is_lost(metric):
			var text: String = sensors.status.get(key, "Searching…")
			if text.begins_with("Connected"):
				text = Lang.t("No signal · %s", sensors.devices[key].label)
			notes.append("%s: %s" % [Lang.t(Sensors.METRICS[metric]), Lang.status(text)])
	if sensors.gr7 and sensors.resistance:
		notes.append(Lang.t("Resistance  %d / 11", sensors.resistance))
	ui.sensor_status.visible = not notes.is_empty()
	ui.sensor_status.text = "\n".join(notes)
	ui.progress.text = Lang.t("%.2f%s km   ·   %s", [(engine.distance + recorder.base) / 1000.0, "" if route is Roam else Lang.t(" / %.1f", (route.length / 1000.0)), UI.clock(recorder.seconds)])
	if ghost.is_there():
		var off := recorder.seconds - ghost.time_at(engine.distance)
		ui.progress.text += Lang.t("   ·   your best  %s %s", [UI.gap(absf(off)), "ahead" if off > 0.0 else "behind"])
	if world.town:
		var on := stretches.current(_city_place(), engine.distance, recorder.seconds)
		if not on.is_empty():
			ui.progress.text += "   ·   %s  %s%s" % [on[0], UI.gap(on[1]), Lang.t("  (best %s)", UI.gap(on[2])) if on[2] > 0.0 else ""]
	rider.show_on_computer(Lang.t("%.1f", (engine.speed * 3.6)), "--" if lost_power else str(roundi(sensors.power)))
	ui.profile.set_progress(engine.distance)
	ui.map.set_progress(engine.distance)
	if route is Roam:
		ui.streets.set_progress(engine.distance)
		var j: Dictionary = route.next_junction(engine.distance)
		var far: float = j.arc - engine.distance if not j.is_empty() else INF
		ui.set_turns(j if far < 260.0 else {}, far)
	ui.set_place(world.place_at(engine.distance))
	_update_cue()


## Easier or harder, + and -.
func turn_workout(way: int) -> void:
	if state != State.RIDE or not workout.turn(way): return
	sensors.set_erg(workout.target())
	cue_text = Lang.t("%d %% of the plan   %d W   (+ / -)", [roundi(workout.ease * 100.0), workout.target()])
	cue_until = clock + 2.5
	tile_wait = 0.0


func _announce() -> void:
	var s: Array = workout.steps[workout.index]
	var keys := PackedStringArray([Voice.step_name(s[0]), Voice.turn(s[4])])
	if workout.target() > 0: keys.append(Voice.watts(workout.target()))
	keys.append(Voice.time(s[1]) if not workout.by_place else Voice.far(s[5].end - engine.distance))
	var rpm := workout.rpm_goal()
	if rpm != Vector2i.ZERO: keys.append(Voice.cadence((rpm.x + rpm.y) / 2.0))
	var pulse := workout.pulse_goal()
	if pulse != Vector2i.ZERO: keys.append(Voice.pulse((pulse.x + pulse.y) / 2.0))
	if workout.target() > 0: keys.append(Voice.resistance(_level(workout.target())))
	voice.say(keys)


## Whoever stops pedalling to drink or to open the door does not lose the average. Rolling downhill is riding.
func _watch_rest(dt: float) -> void:
	var idle: bool = sensors.power <= 0.0 and sensors.cadence <= 0.0 and sensors.sources.power != "sim"
	if not idle or not ui.auto_rest.button_pressed or race.on or group.racing:
		if resting: voice.say(["going on"])
		resting = false
		still = 0.0
		return
	if not resting and route.grade_at(engine.distance) < -0.015 and engine.speed > 3.0: return
	still += dt
	if not resting and still >= REST_AFTER:
		resting = true
		calibration.reset()
		voice.say(["paused"])
		recorder.keep_safe(_about())


## Drinking, and a pulse above the rider's own limit.
func _care(dt: float) -> void:
	var due := int(recorder.seconds / 900.0)
	if due > drinks:
		drinks = due
		if ui.drink.button_pressed:
			tell(Lang.t("%d minutes   time for a drink", (due * 15)), 7.0, "hello")
			voice.say(["drink"])
	var limit := int(ui.pulse_limit.value)
	too_high = too_high + dt if limit > 0 and sensors.heart > limit and not sensors.is_lost("hr") else minf(too_high, 0.0)
	if too_high > 6.0:
		too_high = -60.0
		tell(Lang.t("Pulse %d   above your limit of %d   ease off", [roundi(sensors.heart), limit]), 8.0, "go")
		voice.say([Voice.pulse(sensors.heart), "ease off"])
	elif too_high < 0.0: too_high = minf(too_high + dt, 0.0)


## All that is needed to go on with this ride after a crash.
func _about() -> Dictionary:
	var ll := route.lat_lon(engine.distance)
	return {rider = _key(), route = route_path, km = tour_km, effort = effort, distance = engine.distance, place = "%.6f, %.6f" % [ll.x, ll.y], metres = recorder.metres(),
		ftp = ui.ftp.value, plan = workout.id, index = workout.index, gone = workout.gone, elapsed = workout.elapsed, hit = workout.hit, ease = workout.ease, turned = workout.turned, drinks = drinks}


func _look_for_left_over() -> void:
	unfinished = Recorder.left_over()
	if unfinished.is_empty(): return
	if unfinished.seconds < 60.0 or not profiles.any(func(p: Dictionary) -> bool: return Riders.key(p) == unfinished.rider):
		_only_save()
		return
	ui.rescue.dialog_text = Lang.t("The last ride of %s ended without being saved:\n%.1f km in %s.\n\nDo you want to go on with it?", [_name_of(unfinished.rider), unfinished.metres / 1000.0, UI.clock(unfinished.seconds)])
	ui.rescue.popup_centered()


## Saves the ride that was cut off, for whoever rode it.
func _only_save() -> void:
	if unfinished.is_empty(): return
	var r := Recorder.take_up(unfinished)
	var path := r.save()
	if path != "":
		var book := Logbook.new()
		book.open(str(unfinished.rider))
		var ride := Logbook.digest(r.points, r.began, unfinished.get("ftp", 200.0), r.real)
		ride.merge({file = r.file, route = "Cut off"})
		book.add(ride)
		if book.who == logbook.who: logbook.open(logbook.who)
		ui.show_error(Lang.t("Your last ride was cut off. It is saved: %.1f km.", (unfinished.metres / 1000.0)))
	Recorder.forget()
	unfinished = {}


func _go_on() -> void:
	var u := unfinished
	unfinished = {}
	for i in profiles.size(): if Riders.key(profiles[i]) == u.rider and i != profile_index: _switch_profile(i)
	var old := Recorder.take_up(u)
	tour_km = u.km
	effort = u.effort if Tours.EFFORTS.has(u.effort) else ""
	UI.select(ui.efforts, effort)
	ui.choose_workout(u.plan if effort == "" else "")
	if u.route == ROAM:
		load_roam(u.place)
		old.base = u.metres
	elif u.route.begins_with(Tours.PATH) or FileAccess.file_exists(u.route): load_route(u.route)
	else:                               # the file is gone: at least nothing is lost
		unfinished = u
		_only_save()
		return
	start_ride()
	recorder = old
	if u.route != ROAM:
		engine.distance = minf(u.distance, route.length - 60.0)
		shown_distance = engine.distance
		world.finish_loading(engine.distance)
	if workout.id == u.plan and u.index < workout.steps.size() and workout.id != "":
		for k: String in ["index", "gone", "elapsed", "hit", "ease", "turned"]: workout.set(k, u[k])
	drinks = u.drinks
	records_at = recorder.points.size()
	for w: int in efforts:
		for i in range(maxi(records_at - w, 0), records_at): efforts[w][4] += recorder.points[i][2]
	var best := Logbook.bests(PackedFloat32Array(recorder.points.map(func(p: Array) -> float: return p[2])))
	for w: int in best:
		efforts[w][1] = best[w]
		efforts[w][3] = best[w] >= efforts[w][0] + 1.0
	notices.clear()
	toggle_pause()


## The spin bike's resistance is manual, so announce when to change it.
func _update_cue() -> void:
	var d := engine.distance
	if resting:
		ui.set_cue("Paused   pedal to go on" if not sensors.is_lost("power") else "No signal from the power meter   the ride waits")
		return
	var closed: float = route.closed_ahead(d) if route is Roam else INF
	if closed < INF:
		cue_text = Lang.t("Road closed in %d m   you turn round there", (roundi(closed / 10.0) * 10)) if closed > 15.0 else "Road closed   turning round"
		cue_until = clock + 0.5
		ui.set_cue(cue_text)
		return
	var ahead := route.mean_grade(d + 40.0, d + 120.0)
	var change := ahead - route.mean_grade(d - 10.0, d + 20.0)
	if d > cue_block and absf(change) > 0.025 and d + 120.0 < route.length:
		var what := "Climb" if ahead > 0.015 else ("Descent" if ahead < -0.015 else "Flat")
		var lever := _lever(_hill_watts(ahead)) if not workout.active() else ""
		cue_text = Lang.t("%s ahead  %+.0f %%   add resistance" if change > 0 else "%s ahead  %+.0f %%   reduce resistance", [what, ahead * 100.0])
		if lever != "": cue_text += ": %s" % lever
		hill_cue = cue_text
		if ahead > 0.03: voice.say(["ahead", Voice.grade(ahead), Voice.resistance(_level(_hill_watts(ahead)) if lever != "" else 0)])
		cue_until = clock + 6.0
		cue_block = d + 130.0
	ui.set_cue(cue_text if clock < cue_until and not (workout.active() and cue_text == hill_cue and sensors.erg_mode() != "Manual target") and not group.following and not group.racing else "")


## What the legs should give on such a grade when nothing else is planned: 65 % of the FTP on the flat, up to 95 % uphill.
func _hill_watts(grade: float) -> int:
	return roundi(ui.ftp.value * clampf(0.65 + grade * 5.0, 0.45, 0.95) / 5.0) * 5


func _add_profile() -> void:
	var title := ui.rider_name.text.replace("[", "(").replace("]", ")").strip_edges()      # settings files put names in brackets
	if title.is_empty():
		ui.rider_name.grab_focus()
		return
	ui.rider_name.clear()
	for i in profiles.size():
		if profiles[i].name.nocasecmp_to(title) == 0:
			_switch_profile(i)
			return
	profiles.append({"name": title, "key": Riders.new_key(title, profiles)})
	ui.riders.add_item(title)
	_switch_profile(profiles.size() - 1)


func _key() -> String:
	return Riders.key(profiles[profile_index])


func _name_of(key: String) -> String:
	for p: Dictionary in profiles: if Riders.key(p) == key: return p.name
	return key


func _rename_profile() -> void:
	var title := ui.own_name.text.replace("[", "(").replace("]", ")").strip_edges()
	var now: Dictionary = profiles[profile_index]
	if title in ["", now.name, Lang.t(now.name)]: return
	for i in profiles.size():
		if i != profile_index and profiles[i].name.nocasecmp_to(title) == 0:
			ui.say_rider(Lang.t("There is already a rider called %s", title))
			return
	now.key = Riders.key(now)                                # their files keep the name they began with
	now.name = title
	ui.riders.set_item_text(profile_index, title)
	logbook.title = title
	ui.show_rider(title, profiles.size() == 1)
	_save_settings()


func _delete_profile() -> void:
	if profiles.size() < 2: return
	var gone := profile_index
	var who := _key()
	polar.leave()
	profiles.remove_at(gone)
	ui.riders.remove_item(gone)
	Riders.forget(who)
	_apply_profile(mini(gone, profiles.size() - 1))
	stretches.reset(_key())
	_save_settings()


func _switch_profile(index: int) -> void:
	_store_profile()
	_apply_profile(index)
	_save_settings()


func _apply_profile(index: int) -> void:
	profile_index = index
	var who := _key()
	logbook.open(who)
	logbook.title = profiles[index].name
	ui.show_rider(profiles[index].name, profiles.size() == 1)
	explorer.open(who)
	secrets.have = explorer.secrets
	group.memory.open(who)
	plan.open(who)
	_refresh_daily()
	polar.open(who)
	ui.riders.select(index)
	var data: Dictionary = profiles[index]
	for k: String in ["ftp", "weight", "pulse_limit", "sim_power"]: if data.has(k) and data[k] is not float and data[k] is not int: data.erase(k)
	for k: String in ["devices", "sources", "zones", "outfit", "last"]: if data.has(k) and data[k] is not Dictionary: data.erase(k)
	if data.has("zones") and not _good_zones(data.zones): data.erase("zones")
	if data.has("sources"): data.sources = Sensors.DEFAULTS.merged(data.sources, true)
	sensors.load_profile(data)
	ui.sensor_menu.refresh()
	ui.zones = data.get("zones", UI.DEFAULT_ZONES).duplicate(true)
	ui.ftp.value = data.get("ftp", 200)
	ui.weight.value = data.get("weight", 75.0)
	ui.pulse_limit.value = data.get("pulse_limit", 0)
	var bike: String = str(data.get("bike", "road"))
	var figure: String = str(data.get("figure", "woman"))
	ui.show_bike(bike if BikeKit.BIKES.has(bike) else rider.bike)
	set_rider(bike if BikeKit.BIKES.has(bike) else rider.bike, figure if RiderKit.RIDERS.has(figure) else rider.who, RiderKit.outfit(data.get("outfit")))
	sensors.sim_power = data.get("sim_power", 180.0)
	last = data.get("last", {})
	for k: String in ["route", "from", "effort", "workout"]: if last.get(k) is not String: last = {}
	if last.get("km") is not int or not Tours.EFFORTS.has(last.effort) and last.effort != "": last = {}
	_offer_again()


## Four rising numbers for power and for pulse.
static func _good_zones(zones: Dictionary) -> bool:
	for k: String in UI.DEFAULT_ZONES:
		if zones.get(k) is not Array or zones[k].size() != 4: return false
		var before := 0.0
		for v: Variant in zones[k]:
			if v is not int and v is not float or not v > before: return false
			before = v
	return true


func _store_profile() -> void:
	profiles[profile_index] = {
		"name": profiles[profile_index].name, "key": _key(), "devices": sensors.devices.duplicate(true),
		"sources": sensors.sources.duplicate(),
		"ftp": ui.ftp.value, "zones": ui.zones, "weight": ui.weight.value, "bike": rider.bike, "figure": rider.who, "outfit": rider.outfit,
		"sim_power": sensors.sim_power, "pulse_limit": ui.pulse_limit.value, "last": last,
	}


func _load_settings() -> void:
	var c := Keep.config(SETTINGS)
	Lang.use(Keep.value(c, "ride", "language", OS.get_locale_language()))
	UI.select(ui.language, Lang.current())
	profiles = Keep.value(c, "profiles", "riders", []).filter(func(p: Variant) -> bool: return p is Dictionary and p.get("name") is String and p.name != "")
	if profiles.is_empty():
		var source: String = Keep.value(c, "sensors", "power", "sim")
		profiles.append({
			"name": "Default", "power": source, "meters": {source: Keep.value(c, "sensors", "power_id", "")},
			"hr": Keep.value(c, "sensors", "hr", "sim"), "hr_id": Keep.value(c, "sensors", "hr_id", ""),
			"weight": Keep.value(c, "rider", "weight", 75.0), "bike": Keep.value(c, "rider", "bike", "road"),
			"figure": Keep.value(c, "rider", "figure", "woman"), "sim_power": Keep.value(c, "sensors", "sim_power", 180.0),
		})
	for data in profiles:
		ui.riders.add_item(data.name)
	_apply_profile(clampi(Keep.value(c, "profiles", "active", 0), 0, profiles.size() - 1))
	ui.real.set_pressed_no_signal(Keep.value(c, "ride", "real", false))
	ui.choose_workout(Keep.value(c, "ride", "workout", ""))
	tour_km = Keep.value(c, "ride", "tour_km", 20)
	effort = Keep.value(c, "ride", "effort", "")
	if not Tours.EFFORTS.has(effort): effort = ""
	UI.select(ui.efforts, effort)
	ui.auto_rest.button_pressed = Keep.value(c, "ride", "auto_rest", true)
	ui.spoken.button_pressed = Keep.value(c, "ride", "spoken", true)
	voice.language = Keep.value(c, "ride", "voice", Lang.current())
	UI.select(ui.tongue, voice.language)
	ui.drink.button_pressed = Keep.value(c, "ride", "drink", true)
	set_time(Keep.value(c, "ride", "time", "day"))
	set_season(Keep.value(c, "ride", "season", "clock"))
	ui.volume.value = Keep.value(c, "ride", "volume", 70.0)
	ui.shaking.button_pressed = Keep.value(c, "ride", "shaking", true)
	ui.large.button_pressed = Keep.value(c, "ride", "large", false)
	UI.select(ui.graphics_pick, Keep.value(c, "ride", "graphics", "auto"))
	graphics.set_mode(ui.graphics_pick.get_selected_metadata(), Keep.value(c, "ride", "graphics_found", "high"))
	graphics.rate = Keep.value(c, "ride", "rate", "60")
	if not Graphics.RATES.has(graphics.rate): graphics.rate = "60"
	UI.select(ui.rate_pick, graphics.rate)
	if Keep.value(c, "ride", "full", false) and by_hand: set_full_screen(true)
	ui.radio.loudness.value = Keep.value(c, "ride", "music_volume", 60.0)
	ui.radio.host.button_pressed = Keep.value(c, "ride", "host", true)
	set_music(Keep.value(c, "ride", "music", "rock"))
	tasting = 0.0
	world.set_real(ui.real.button_pressed)
	var before: String = Keep.value(c, "ride", "route", "")
	roam_from = Keep.value(c, "ride", "roam_from", "")
	if before == ROAM and Streets.shared() or before.begins_with(Tours.PATH) and Streets.shared() and Tours.all().has(before.trim_prefix(Tours.PATH)) or before != "" and FileAccess.file_exists(before):
		load_route(before)


func _save_settings() -> void:
	var c := ConfigFile.new()
	_store_profile()
	c.set_value("profiles", "riders", profiles)
	c.set_value("profiles", "active", profile_index)
	c.set_value("ride", "route", route_path)
	c.set_value("ride", "real", ui.real.button_pressed)
	c.set_value("ride", "roam_from", roam_from)
	c.set_value("ride", "workout", ui.workouts.get_selected_metadata())
	c.set_value("ride", "tour_km", tour_km)
	c.set_value("ride", "effort", effort)
	c.set_value("ride", "auto_rest", ui.auto_rest.button_pressed)
	c.set_value("ride", "spoken", ui.spoken.button_pressed)
	c.set_value("ride", "language", Lang.current())
	c.set_value("ride", "voice", voice.language)
	c.set_value("ride", "drink", ui.drink.button_pressed)
	c.set_value("ride", "time", world.daylight.mode)
	c.set_value("ride", "season", world.weather.mode)
	c.set_value("ride", "volume", ui.volume.value)
	c.set_value("ride", "shaking", ui.shaking.button_pressed)
	c.set_value("ride", "large", ui.large.button_pressed)
	c.set_value("ride", "graphics", graphics.mode)
	c.set_value("ride", "graphics_found", graphics.found)
	c.set_value("ride", "rate", graphics.rate)
	c.set_value("ride", "full", get_window().mode == Window.MODE_FULLSCREEN)
	c.set_value("ride", "music", channel)
	c.set_value("ride", "host", ui.radio.host.button_pressed)
	c.set_value("ride", "music_volume", ui.radio.loudness.value)
	Keep.store_config(c, SETTINGS)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and route != null:
		if state in [State.RIDE, State.PAUSE]:
			_save_ride()
		_save_settings()

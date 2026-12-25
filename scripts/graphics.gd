class_name Graphics extends Node
## How much the pictures may cost. "auto" begins with everything and goes down a step when the game cannot keep up for a while; what it
## found is remembered.

signal stepped_down(level: String)

const LEVELS := {"auto": "Automatic", "high": "High", "medium": "Medium", "low": "Low"}
const RATES := {"60": "60 a second", "30": "30 a second: cool and quiet", "screen": "As many as the screen shows"}
const MENU := 30                     # pictures a second while nobody rides,
const STILL := 15                    # in a pause, when only the snow moves,
const PAGE := 10                     # and behind a page that covers everything; there the land is not drawn at all
const AWAKE := 1.0                   # seconds of full speed after a key or the mouse
const ORDER := ["high", "medium", "low"]
# sharp: 3D resolution as a share of the window; most: and at most so many lines; view: pieces of land in each direction;
# houses: metres from which the simple houses of the horizon take over, they must lie inside the land; near: share of the distance at which trees and plants get simpler
const LOOKS := {
	"high": {msaa = Viewport.MSAA_4X, sharp = 1.0, most = 2160, view = 5, houses = 400.0, near = 1.0, shadow = 4096, splits = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, shadow_far = 80.0},
	"medium": {msaa = Viewport.MSAA_2X, sharp = 1.0, most = 1080, view = 4, houses = 305.0, near = 0.75, shadow = 2048, splits = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, shadow_far = 60.0},
	"low": {msaa = Viewport.MSAA_DISABLED, sharp = 0.8, most = 720, view = 3, houses = 210.0, near = 0.5, shadow = 1024, splits = DirectionalLight3D.SHADOW_ORTHOGONAL, shadow_far = 35.0},
}
const WINDOW := 4.0                  # seconds over which the frames are counted
const PATIENCE := 3                  # so many slow windows in a row
const SLOW := 0.8                    # share of the pictures a second that the screen could show, at most 60

var mode := "auto"
var found := "high"                  # by "auto"
var rate := "60"                     # of RATES
var world: World
var _touched := 0.0
var _time := 0.0
var _frames := 0
var _bad := 0


func level() -> String:
	return found if mode == "auto" else mode


func set_mode(to: String, known := "") -> void:
	if to == "auto" and mode != "auto" and known == "": found = "high"      # chosen again: try once more
	mode = to if LEVELS.has(to) else "auto"
	if known in ORDER: found = known
	if mode == "auto" and _by_software(): found = "low"
	apply()


static func _by_software() -> bool:
	var name := RenderingServer.get_video_adapter_name().to_lower()
	return "llvmpipe" in name or "software" in name or "swiftshader" in name


func apply() -> void:
	_bad = 0
	_time = 0.0
	_frames = 0
	var l: Dictionary = LOOKS[level()]
	RenderingServer.directional_shadow_atlas_set_size(l.shadow, true)
	world.daylight.sun.directional_shadow_mode = l.splits
	world.daylight.sun.directional_shadow_max_distance = l.shadow_far
	world.set_reach(l.view, l.houses, l.near)
	if is_inside_tree():
		var v := get_viewport()
		v.msaa_3d = l.msaa
		_fit()
		if not v.size_changed.is_connected(_fit): v.size_changed.connect(_fit)


## A window of many lines on a weak computer: the 3D picture stays smaller, the texts sharp.
func _fit() -> void:
	var l: Dictionary = LOOKS[level()]
	var v := get_viewport()
	v.scaling_3d_scale = clampf(minf(l.sharp, float(l.most) / maxf((v as Window).size.y if v is Window else 720.0, 1.0)), 0.4, 1.0)


## Every frame: as many pictures as are of use, so that the computer stays cool. what: "ride", "menu", "still" or "page".
func pace(dt: float, what: String) -> void:
	_touched = maxf(_touched - dt, 0.0)
	var most := limit(DisplayServer.screen_get_refresh_rate(get_window().current_screen), rate)
	if what != "ride" and _touched <= 0.0:
		most = {"menu": MENU, "still": STILL, "page": PAGE}[what] if DisplayServer.window_is_focused() or what == "page" else STILL
	if Engine.max_fps != most: Engine.max_fps = most
	if get_viewport().disable_3d != (what == "page"): get_viewport().disable_3d = what == "page"


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion and event.relative == Vector2.ZERO): _touched = AWAKE


## The limit for a screen: every picture, every second one ... so that all stay equally long. 0 where the screen sets it by itself.
static func limit(screen: float, wish: String) -> int:
	if wish == "screen": return 0
	var target := 30.0 if wish == "30" else 60.0
	if screen < 20.0: return int(target)
	var each := maxi(int(screen / target + 0.4), 1)
	return roundi(screen / each) if each > 1 else 0


## Every frame while somebody rides. The first moments after a start do not count, see rest().
func watch(dt: float) -> void:
	if mode != "auto" or found == "low" or DisplayServer.get_name() == "headless": return
	if not DisplayServer.window_is_focused() or dt > 0.5:            # a hidden window gets few pictures
		rest()
		return
	_time += dt
	if _time <= 0.0: return
	_frames += 1
	if _time < WINDOW: return
	var screen := DisplayServer.screen_get_refresh_rate()
	var wanted := minf(screen if screen > 20.0 else 60.0, 30.0 if rate == "30" else 60.0)
	_bad = _bad + 1 if _frames / _time < wanted * SLOW else 0
	_time = 0.0
	_frames = 0
	if _bad >= PATIENCE:
		found = ORDER[ORDER.find(found) + 1]
		apply()
		rest()
		stepped_down.emit(found)


func rest() -> void:
	_time = -6.0
	_frames = 0
	_bad = 0

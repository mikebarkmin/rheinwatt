class_name Explorer extends RefCounted
## Which streets of the map a rider has ridden, and which landmarks they have been to. Kept in user://explorer, one file for each rider.
## A piece of street counts when its middle is passed; what counts at all is a street with a name (counts()).

const FOLDER := "user://explorer"
const TOTALS := "res://city/map/explore.json"          # metres of street in each district, tools/explore_totals.gd
const LEVELS := [5, 10, 25, 50, 75, 100]
## landmark in scripts/landmarks.gd -> its name
const STAMPS := {
	"rheinturm": "Rheinturm", "zollhof": "Gehry buildings", "stadttor": "Stadttor", "landtag": "Landtag", "schlossturm": "Schlossturm", "lambertus": "St. Lambertus",
	"rathaus": "Rathaus", "tonhalle": "Tonhalle", "rheinterrasse": "Rheinterrasse", "aquazoo": "Aquazoo", "dreischeibenhaus": "Dreischeibenhaus", "schauspielhaus": "Schauspielhaus", "koe_bogen": "Kö-Bogen",
	"johanneskirche": "Johanneskirche", "marx_haus": "Wilhelm-Marx-Haus", "hauptbahnhof": "Hauptbahnhof", "arena": "Arena", "airport_tower": "Airport tower",
	"antonius": "St. Antonius", "mauritius": "St. Mauritius", "buederich_tower": "Old tower of Büderich", "haus_meer": "Haus Meer", "teloy_muehle": "Teloy-Mühle",
	"quirinus": "St. Quirin, Neuss", "victoria": "Victoria-Turm", "arag": "ARAG tower", "sky_office": "Sky Office", "mannesmann": "Mannesmann tower",
	"staendehaus": "Ständehaus", "pegeluhr": "Pegeluhr", "belsenplatz": "Alter Bahnhof Oberkassel", "benediktus": "St. Benediktus", "sakrament": "Bunkerkirche",
	"triton": "Triton fountain", "burg_linn": "Burg Linn", "dicker_turm": "Dicker Turm, Ratingen", "margareta": "St. Margareta", "osterath_mill": "Osterath windmill",
	"kaiserpfalz": "Kaiserpfalz", "neanderthal": "Neanderthal Museum", "lauvenburg": "Lauvenburg", "hafenpavillon": "Harbour pavilion",
	"theodor_heuss": "Theodor-Heuss-Brücke", "oberkassel": "Oberkasseler Brücke", "rheinknie": "Rheinkniebrücke", "flughafen": "Flughafenbrücke",
	"fleher": "Fleher Brücke", "hammer": "Hammer Brücke", "frings": "Josef-Kardinal-Frings-Brücke", "uerdingen": "Uerdinger Brücke",
	"auferstehung": "Auferstehungskirche", "eko_haus": "EKO-Haus", "brueckenschloss": "Brückenschlösschen", "philippus": "Philippuskirche",
	"heerdt_water_tower": "Heerdt water tower", "suitbertus": "St. Suitbertus, Kaiserswerth", "obertor": "Obertor, Neuss", "uerdingen_peter": "St. Peter, Uerdingen", "peter_paul": "St. Peter und Paul, Ratingen", "haus_zum_haus": "Haus zum Haus, Ratingen", "trinsenturm": "Trinsenturm, Ratingen", "zollhaus": "Kaiserswerth customs house", "stephanus": "St. Stephanus, Lank", "nikolaus": "St. Nikolaus, Osterath", "lank_water_tower": "Lank water tower", "boehler_tower": "Areal Böhler", "myriameterstein": "Myriameter stone", "heiligenhaus": "Oberkassel wayside chapel", "maria_hilfe": "Maria, Hilfe der Christen", "koe": "Königsallee", "carlsplatz": "Carlsplatz", "k20": "K20",
	"andreas": "St. Andreas", "ratinger_tor": "Ratinger Tor", "jaegerhof": "Schloss Jägerhof", "rosse": "Horse tamers of the Nordpark"}

static var _totals := {}

var who := ""
var ridden := {}                   # key of a piece of street -> true
var metres := {}                   # district -> ridden
var stamps := {}                   # landmark -> unix time
var secrets := {}                  # see scripts/secrets.gd: id -> unix time
var fresh := 0.0                   # new metres since reset()
var fresh_stamps := 0
var passed := {}                   # landmarks of this ride, new or not
var news := []                     # ["stamp", name, how many, landmark] or ["district", name, percent]
var changed := 0                   # counts up, for the maps
var _last := Vector2.INF
var _spots := {}                   # landmark -> [place, reach] or, a bridge, [a, b]


static func file_of(rider: String) -> String:
	return "%s/%s.dat" % [FOLDER, rider.md5_text()]


static func totals() -> Dictionary:
	if _totals.is_empty() and FileAccess.file_exists(TOTALS): _totals = JSON.parse_string(FileAccess.get_file_as_string(TOTALS))
	return _totals


static func counts(net: Streets, s: int) -> bool:
	var way := net.sway[s]
	var k := net.kind[way]
	return net.sride[s] == 1 and (k >= 2 and k <= 12 or k == 14) and net.names[net.wname[way]] != ""


static func middle(net: Streets, s: int) -> Vector2:
	return (net.flat(net.sa[s]) + net.flat(net.sb[s])) / 2.0


## By place, not by number: numbers change when the map is corrected.
static func key(net: Streets, s: int) -> Vector2i:
	return Vector2i((middle(net, s) / 2.0).round())


static func district(net: Streets, p: Vector2) -> String:
	var at := net.place(p)
	return at[1] if at[0] == "" else at[0] if at[1] in ["Düsseldorf", "Meerbusch"] else "%s, %s" % at


func open(rider: String) -> void:
	who = rider
	ridden = {}
	metres = {}
	stamps = {}
	secrets = {}
	var f := FileAccess.open(file_of(rider), FileAccess.READ)
	var data: Variant = f.get_var() if f else null
	if f and data is not Dictionary: data = Keep.data(file_of(rider))      # damaged: the version before
	if data is Dictionary:
		var list: PackedInt32Array = Keep.fit(data.get("ridden"), PackedInt32Array())
		for i in range(0, list.size() - 1, 2): ridden[Vector2i(list[i], list[i + 1])] = true
		metres = Keep.fit(data.get("metres"), {})
		stamps = Keep.fit(data.get("stamps"), {})
		secrets = Keep.fit(data.get("secrets"), {})
	reset()


func reset() -> void:
	fresh = 0.0
	fresh_stamps = 0
	passed.clear()
	news.clear()
	_last = Vector2.INF
	changed += 1


func save() -> void:
	if who == "": return
	Keep.back_up(file_of(who))
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var list := PackedInt32Array()
	for k: Vector2i in ridden: list.append_array([k.x, k.y])
	var f := FileAccess.open(file_of(who), FileAccess.WRITE)
	if f: f.store_var({ridden = list, metres = metres, stamps = stamps, secrets = secrets})


func percent(name: String) -> float:
	return minf(100.0 * float(metres.get(name, 0.0)) / maxf(float(totals().get(name, 0.0)), 1.0), 100.0)


## p: city metres. Looks around every few metres.
func step(net: Streets, p: Vector2) -> void:
	if _last == Vector2.INF or _last.distance_to(p) > 60.0:
		_last = p
		return
	if _last.distance_to(p) < 4.0: return
	var dir := (p - _last).normalized()
	_last = p
	var near := []
	var street := ""
	var best := 9.0
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(26.0)):
		if not counts(net, s): continue
		var a := net.flat(net.sa[s])
		var b := net.flat(net.sb[s])
		if absf((b - a).normalized().dot(dir)) < 0.8: continue
		near.append(s)
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
		if d < best:
			best = d
			street = net.name_of(s)
	for s: int in near:                              # the other carriageway of the same street too
		var at := middle(net, s)
		var off := p.distance_to(at)
		if off > (24.0 if net.name_of(s) == street and street != "" else 7.0) or absf((at - p).dot(dir)) > 7.0: continue
		var k := key(net, s)
		if ridden.has(k): continue
		ridden[k] = true
		changed += 1
		var long := net.flat(net.sa[s]).distance_to(net.flat(net.sb[s]))
		fresh += long
		var name := district(net, at)
		if name == "": continue
		var before := percent(name)
		metres[name] = float(metres.get(name, 0.0)) + long
		for l: int in LEVELS:
			if before < l and percent(name) >= l: news.append(["district", name, l])
	_look_for_stamps(p)


func _look_for_stamps(p: Vector2) -> void:
	for id: String in STAMPS:
		if passed.has(id): continue
		if not _spots.has(id):
			if Landmarks.BRIDGES.has(id):
				var b: Dictionary = Landmarks.BRIDGES[id]
				_spots[id] = [Vector2(b.a[0], b.a[1]), Vector2(b.b[0], b.b[1])]
			else:
				var s := Landmarks.site(id)
				_spots[id] = [Streets.project(s.lat, s.lon), float(s.reach)]
		var spot: Array = _spots[id]
		var there := false
		if spot[1] is Vector2:                       # half way over the bridge
			var u: Vector2 = spot[1] - spot[0]
			var t := (p - (spot[0] as Vector2)).dot(u) / u.length_squared()
			there = t > 0.45 and t < 0.55 and absf((p - (spot[0] as Vector2)).cross(u.normalized())) < 30.0
		else:
			there = p.distance_to(spot[0]) < spot[1] + 45.0
		if there:
			passed[id] = true
			if stamps.has(id): continue
			stamps[id] = int(Time.get_unix_time_from_system())
			fresh_stamps += 1
			news.append(["stamp", STAMPS[id], stamps.size(), id])


static func spot(id: String) -> Vector2:
	if Landmarks.BRIDGES.has(id):
		var b: Dictionary = Landmarks.BRIDGES[id]
		return Vector2(b.a[0] + b.b[0], b.a[1] + b.b[1]) / 2.0
	var s := Landmarks.site(id)
	return Streets.project(s.lat, s.lon)


## A ride from the past.
func follow(points: Array) -> void:
	var net := Streets.shared()
	if net == null: return
	_last = Vector2.INF
	for p: Array in points:
		if Streets.covers(p[8], p[9]):
			var to := Streets.project(p[8], p[9])
			while _last != Vector2.INF and _last.distance_to(to) > 6.0 and _last.distance_to(to) < 60.0: step(net, _last.move_toward(to, 5.0))
			step(net, to)
	news.clear()
	save()

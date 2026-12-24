class_name Lang extends RefCounted
## The language of the interface. English stands in the code, translations/de.po has the German for it.
## A control translates a fixed text by itself. Whatever is put together in the code goes through t(). Names that are saved, compared
## or used as a key (routes, steps, workouts) stay English until they are shown.

const ALL := {"en": "English", "de": "Deutsch"}


static func current() -> String:
	return "de" if TranslationServer.get_locale().begins_with("de") else "en"


static func use(id: String) -> void:
	TranslationServer.set_locale(id if ALL.has(id) else "en")


## Translated, with the values put in. Values that are texts are translated too; German gets its decimal comma.
static func t(text: String, values: Variant = null) -> String:
	var out := String(TranslationServer.translate(text))
	if values == null: return out
	var all: Array = values if values is Array else [values]
	out = out % all.map(func(v: Variant) -> Variant: return String(TranslationServer.translate(v)) if v is String and v != "" else v)
	return comma(out) if _decimal(text) else out


static func _decimal(text: String) -> bool:
	return "%.1f" in text or "%.2f" in text or "%+.1f" in text


## A number with so many places after the point, or the comma.
static func num(v: float, places := 0) -> String:
	return comma(String.num(v, places))


## Points between two digits become commas in German.
static func comma(text: String) -> String:
	if current() != "de": return text
	var parts := text.split(".")
	var out := parts[0]
	for i in range(1, parts.size()):
		var between := parts[i - 1].right(1).is_valid_int() and parts[i].left(1).is_valid_int()
		out += ("," if between else ".") + parts[i]
	return out


## Inside a sentence: English writes names of steps small there, German keeps its nouns.
static func low(text: String) -> String:
	return t(text) if current() == "de" else text.to_lower()


## A sentence with a small first letter, to go on after a colon.
static func on(text: String) -> String:
	var out := t(text)
	return out if current() == "de" else out.to_lower()


## A route as it is shown: "Oberkassel lap 20 km" is saved in English.
static func route(name: String) -> String:
	var cut := name.rfind(" ", name.length() - 4)
	if name.ends_with(" km") and cut > 0: return t(name.left(cut)) + name.substr(cut)
	return t(name)


## What the sensors say about themselves: "Connected: Assioma".
static func status(text: String) -> String:
	for start: String in ["Connected: ", "Connecting to "]:
		if text.begins_with(start): return t(start) + text.substr(start.length())
	return t(text)

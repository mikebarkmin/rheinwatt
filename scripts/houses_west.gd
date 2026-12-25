class_name HousesWest extends RefCounted
## Houses of Oberkassel, Niederkassel, Lörick and Heerdt that somebody compared with the city's photo-textured model or with a
## public photograph (December 2026). Written like Houses.BY_HAND: id -> [Look, wall, frames and stucco, traits, roof, storeys if counted].

const K := Houses.Trait.KNOWN
const BRICK := Houses.Trait.KNOWN | Houses.Trait.BRICK
const L := Houses.Look

## The halls of the former steelworks of Böhler: red brick, high windows of steel, bands of pale concrete, after photographs.
const STEELWORKS := [50378050570939, 214118622773853, 112094192103347, 227607952270034, 101549772086017, 279337600722752, 248752775362801, 100503099666129, 255955326439014, 244543780468067, 254957830278909, 159276818378707, 76929356222940, 164194183310564, 254293657060621, 14179983995502]

const BY_HAND := {
	# vicarage and parish rooms of the Auferstehungskirche: the church's clinker and green tiles
	87732488623876: [L.GRAND, "62494a", "d9ccb2", BRICK | Houses.Trait.DORMERS, "5b9b72", 2],
	230227362992253: [L.GRAND, "62494a", "d9ccb2", BRICK, "5b9b72"],
	33403671282427: [L.GRAND, "62494a", "d9ccb2", BRICK | Houses.Trait.DORMERS, "5b9b72", 2],
	200616561942685: [L.GRAND, "62494a", "d9ccb2", BRICK | Houses.Trait.DORMERS, "5b9b72"],
	# parish rooms of the Philippuskirche: brick under a white edge
	33901000010121: [L.CULTURE, "a35a4a", "f0eee6", BRICK, "00000000"], 65023456019509: [L.CULTURE, "a35a4a", "f0eee6", BRICK, "00000000"],
	190477357322631: [L.CULTURE, "a35a4a", "f0eee6", BRICK, "00000000"], 171868567301288: [L.CULTURE, "a35a4a", "f0eee6", BRICK, "00000000"],
	# substation on Drakeplatz, brick under a pale slab
	227281495430493: [L.BOX, "8d6652", "ece5d6", BRICK, "00000000"],
}

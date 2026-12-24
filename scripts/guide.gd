class_name Guide extends RefCounted
## One sentence about a landmark, told when a rider collects it and shown on the explorer map. Only things that are well known or were
## looked up in December 2026 (city pages, KuLaDig, Structurae, Wikipedia). Ids as in Explorer.STAMPS; a landmark without a sentence is fine.

const FACTS := {
	"rheinturm": "240 m tall. Its lamps are a clock: hours at the top, seconds at the bottom.",
	"zollhof": "Frank Gehry's three houses of 1998: one white, one of steel, one of brick.",
	"stadttor": "Two towers under one roof, with a hall 56 m high between them.",
	"landtag": "The parliament of North Rhine-Westphalia has met by the Rhine since 1988.",
	"schlossturm": "All that is left of the castle, which burnt down in 1872.",
	"lambertus": "The spire is twisted: after the fire of 1815, it is said, the new timber was too wet.",
	"rathaus": "Elector Jan Wellem has been riding in front of it since 1711.",
	"tonhalle": "Built in 1926 as a planetarium, a concert hall since 1978.",
	"dreischeibenhaus": "Three thin slabs side by side, 94 m tall, finished in 1960.",
	"schauspielhaus": "The theatre with the curved white walls opened in 1970.",
	"koe_bogen": "Daniel Libeskind cut gardens into the white fronts of these two houses.",
	"johanneskirche": "The city's largest Protestant church; its tower is 87.5 m tall.",
	"marx_haus": "Finished in 1924, one of the first high-rise buildings in Germany.",
	"hauptbahnhof": "The clock tower and the long brick front date from the 1930s.",
	"arena": "Its roof can be closed. The Eurovision Song Contest took place here in 2011.",
	"airport_tower": "From 87 m up the controllers see both runways.",
	"buederich_tower": "Joseph Beuys made its oak gate and the cross inside in 1959.",
	"haus_meer": "Countess Hildegunde founded a convent here in 1166. It gave Meerbusch its name.",
	"quirinus": "Master Wolbero laid the first stone in 1209. The dome wears a Roman soldier: Quirinus.",
	"victoria": "An insurance company's tower of glass from 1998.",
	"arag": "125 m: the tallest office building of the city, opened in 2001.",
	"sky_office": "89 m of glass from 2009, rounded at every corner.",
	"mannesmann": "One of the first towers in Germany with a curtain of glass and steel, 1958.",
	"staendehaus": "Parliament until 1988, now a museum of modern art: K21.",
	"pegeluhr": "One clock for the time, one for the water level of the Rhine.",
	"sakrament": "An air-raid shelter that a priest turned into a church after the war.",
	"triton": "Triton has been hunting his fish at the end of the Kö since 1902.",
	"burg_linn": "A castle with a moat from the 12th century, once home of the lords of Linn.",
	"dicker_turm": "Called the fat tower, it guarded the town wall. Ratingen has been a town since 1276.",
	"margareta": "Consecrated in 1236, when Gerresheim was more important than Düsseldorf.",
	"kaiserpfalz": "Emperor Barbarossa took tolls from ships here. Blown up in 1702.",
	"neanderthal": "In 1856 workers found the bones here that gave a whole kind of human its name.",
	"theodor_heuss": "The city's first cable-stayed bridge, from 1957.",
	"oberkassel": "In April 1976 the finished bridge was pushed 47 m sideways into its place.",
	"rheinknie": "Its four slim pylons are 114 m tall. Opened in 1969.",
	"flughafen": "The pylons are short and lie like a V, so that aeroplanes have room above.",
	"fleher": "Its pylon is an upside-down Y, 146 m tall.",
	"hammer": "Trains between Düsseldorf and Neuss cross the Rhine here.",
	"frings": "Until 2006 it was simply called Südbrücke, the southern bridge.",
	"uerdingen": "From 1936, and protected as a monument.",
}


static func about(id: String) -> String: return Lang.t(FACTS[id]) if FACTS.has(id) else ""

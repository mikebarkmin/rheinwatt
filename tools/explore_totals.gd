extends SceneTree
## Metres of street with a name in every district, for Explorer.  godot --headless --path . -s tools/explore_totals.gd
func _init() -> void:
	var net := Streets.shared()
	var sum := {}
	for s in net.sa.size():
		if Explorer.counts(net, s):
			var name := Explorer.district(net, Explorer.middle(net, s))
			if name != "": sum[name] = sum.get(name, 0.0) + net.flat(net.sa[s]).distance_to(net.flat(net.sb[s]))
	for k: String in sum.keys():
		if sum[k] < 1500.0: sum.erase(k)          # a corner of a place beyond the map
		else: sum[k] = roundi(sum[k])
	sum.sort()
	FileAccess.open(Explorer.TOTALS, FileAccess.WRITE).store_string(JSON.stringify(sum, " "))
	print(sum.size(), " districts, ", sum.values().reduce(func(a, b): return a + b) / 1000, " km")
	quit()

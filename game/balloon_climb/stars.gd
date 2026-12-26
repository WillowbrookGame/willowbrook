extends RefCounted
## The same course and payout table is read by the browser host.
## Gate columns are X, height, Z, radius, Stars, alternate gold ring X offset.
const RULES := preload("res://game/balloon_climb/star_rules.json")
static var pad: Dictionary = RULES.data.pad

static func gate_positions() -> Array:
	var result := []
	for g: Array in RULES.data.gates:
		result.append(Vector4(g[0],g[1],g[2],g[3]))
	return result

static func forks() -> Dictionary:
	var result := {}
	for i in RULES.data.gates.size():
		var dx := float(RULES.data.gates[i][5])
		if dx!=0: result[i] = dx
	return result

static func ring(index: int, gold: bool) -> int:
	var row: Array = RULES.data.gates[index]
	return int(RULES.data.goldStars if gold and row[5]!=0 else row[4])

static func landing(distance: float) -> int:
	if distance<=pad.bullseye: return int(pad.stars)
	if distance>pad.edge: return 0
	var fraction := inverse_lerp(float(pad.edge),float(pad.bullseye),distance)
	return clampi(roundi(fraction*pad.stars),1,int(pad.stars)-1)

static func award(host: Node, kind: String, index: int, p: Vector3, amount: int) -> bool:
	if OS.has_feature("web"):
		var account := host.get_node_or_null("/root/WillowbrookBrowserSession")
		return account!=null and account.report_balloon(kind,index,p)
	if amount==0: return true
	var tree := host.get_tree()
	if not tree.has_meta("willowbrook_profile"):
		# Standalone climb runs (including the physics tests) may bypass Town.
		var path := str(tree.get_meta("willowbrook_save_override","user://willowbrook_profile.cfg"))
		tree.set_meta("willowbrook_profile",load("res://game/progression/profile.gd").new(path))
	return tree.get_meta("willowbrook_profile").change_stars(amount)

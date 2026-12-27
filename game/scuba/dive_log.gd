extends RefCounted
## The account server measures browser dives. Native play uses the same rules.
const RULES:=preload("res://game/network/browser/dive_styles.json")
const DEFAULT:={"dives":0,"look":"00000"}

static func allowed(look: Variant,dives:=12) -> bool:
	if not look is String or look.length()!=5: return false
	for i in 5:
		var n: int=look.unicode_at(i)-48
		if n<0 or n>2 or RULES.data.unlock[i][n]>dives: return false
	return true

static func read(profile: RefCounted,account: Node) -> Dictionary:
	if account!=null:
		var state: Variant=account.get("dive_style")
		if state is Dictionary and state.has("dives"): return state.duplicate()
	elif not OS.has_feature("web") and profile!=null:
		return profile.snapshot().get("dive_style",DEFAULT).duplicate()
	return DEFAULT.duplicate()

static func light_limit(dives: int) -> int:
	var n:=2
	for i in [1,2]:
		if dives>=RULES.data.unlock[5][i]: n+=1
	return n

static func reward(dives: int) -> String:
	for i in RULES.data.unlock.size():
		for tier in [1,2]:
			if dives==int(RULES.data.unlock[i][tier]): return RULES.data.names[i][tier]+"  ·  "+RULES.data.categories[i]
	return ""

static func save(profile: RefCounted,look: String="") -> bool:
	if OS.has_feature("web") or profile==null: return false
	var data: Dictionary=profile.snapshot()
	var state: Dictionary=data.get("dive_style",DEFAULT).duplicate()
	if look.is_empty(): state.dives+=1
	elif allowed(look,state.dives): state.look=look
	else: return false
	data.dive_style=state
	return profile.commit(data)

extends RefCounted
## Starter build progression, isolated from Stars and the shared avatar roster.
const KEY := "skate_starter_v1"
const PARK := "res://game/skatepark/skatepark_preview.tscn"
const TOWN := "res://game/town.tscn"
const ENTER := &"willowbrook_skatepark_from_town"
const RETURN := &"willowbrook_skatepark_return"
const DECK := 1
const TRUCKS := 2
const WHEELS := 4
const ALL := DECK | TRUCKS | WHEELS
const LABELS := {DECK: "Maple Deck", TRUCKS: "Truck Pair", WHEELS: "Wheel Set"}
const CLUES := {DECK: "the deck by the Village Green fountain", TRUCKS: "the trucks near the nursery", WHEELS: "the wheels by the playground picnic table"}

static func _profile(host: Node) -> RefCounted:
	return host.get_tree().get_meta("willowbrook_profile", null)

static func _browser_key(host: Node) -> String:
	var session := host.get_node_or_null("/root/WillowbrookBrowserSession")
	var id := int(session.skate_profile_id()) if session != null else 0
	return ("willowbrook-skate-starter-v1:" + str(id)) if id > 0 else ""

static func _clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.get("started") != true:
		return {"started":false,"parts":0,"board":"","claimed":false}
	var bits: Variant = raw.get("parts", 0)
	var parts := int(bits) if typeof(bits) in [TYPE_INT, TYPE_FLOAT] and bits >= 0 and bits <= ALL and float(bits) == floorf(float(bits)) else 0
	var board := "maple_starter" if parts == ALL and raw.get("board") == "maple_starter" else ""
	return {"started":true,"parts":parts,"board":board,"claimed":not board.is_empty() and raw.get("claimed") == true}

static func state(host: Node) -> Dictionary:
	if OS.has_feature("web"):
		var key := _browser_key(host)
		var raw: Variant = JavaScriptBridge.eval("try { localStorage.getItem(%s) } catch { null }" % JSON.stringify(key), true) if not key.is_empty() else null
		return _clean(JSON.parse_string(raw) if raw is String else null)
	var profile := _profile(host)
	return _clean(profile.snapshot().get(KEY) if profile != null else null)

static func _save(host: Node, next: Dictionary) -> bool:
	if OS.has_feature("web"):
		var key := _browser_key(host)
		return not key.is_empty() and JavaScriptBridge.eval(
			"try { localStorage.setItem(%s,%s); true } catch { false }" % [JSON.stringify(key),JSON.stringify(JSON.stringify(next))], true) == true
	var profile := _profile(host)
	if profile == null:
		return false
	var data: Dictionary = profile.snapshot()
	data[KEY] = next
	return profile.commit(data)

static func begin(host: Node) -> bool:
	var progress := state(host)
	if progress.started:
		return true
	progress.started = true
	return _save(host, progress)

static func collect(host: Node, part: int) -> bool:
	var progress := state(host)
	if not progress.started or not LABELS.has(part) or (progress.parts & part) != 0:
		return false
	progress.parts |= part
	return _save(host, progress)

static func assemble(host: Node, fitted_count: int) -> bool:
	var progress := state(host)
	if not progress.started or progress.parts != ALL or fitted_count != 7 or not progress.board.is_empty():
		return false
	progress.board = "maple_starter"
	return _save(host, progress)

static func claim_board(host: Node) -> bool:
	var progress := state(host)
	if progress.board.is_empty() or progress.claimed:
		return false
	progress.claimed = true
	return _save(host, progress)

static func clue(progress: Dictionary) -> String:
	var missing: Array[String] = []
	for part: int in LABELS:
		if (progress.parts & part) == 0:
			missing.append(CLUES[part])
	return "Look for " + ", ".join(missing) + "." if not missing.is_empty() else "You have all three bundles. Bring them to my workbench."

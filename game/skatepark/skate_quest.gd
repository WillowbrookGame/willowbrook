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
const TRICKS := ["Ollie", "Spin (180+)", "Kickflip", "Heelflip", "Pop Shove-it", "Indy Grab", "Melon Grab", "50-50 Grind", "Invert"]
const ALL_TRICKS := 511
const CLUES := {DECK: "the deck by the Village Green fountain", TRUCKS: "the trucks near the nursery", WHEELS: "the wheels by the playground picnic table"}

static func _profile(host: Node) -> RefCounted:
	return host.get_tree().get_meta("willowbrook_profile", null)

static func _browser_key(host: Node) -> String:
	var session := host.get_node_or_null("/root/WillowbrookBrowserSession")
	var id := int(session.skate_profile_id()) if session != null else 0
	return ("willowbrook-skate-starter-v1:" + str(id)) if id > 0 else ""

static func _clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.get("started") != true:
		raw = {}
	var bits: Variant = raw.get("parts", 0)
	var parts := int(bits) if typeof(bits) in [TYPE_INT, TYPE_FLOAT] and bits >= 0 and bits <= ALL and float(bits) == floorf(float(bits)) else 0
	var board := "maple_starter" if parts == ALL and raw.get("board") == "maple_starter" else ""
	var claimed: bool = not board.is_empty() and raw.get("claimed") == true
	var lesson: bool = claimed and raw.get("lesson") == true
	var mask: Variant = raw.get("tricks", 0)
	var tricks := int(mask) if lesson and typeof(mask) in [TYPE_INT, TYPE_FLOAT] and mask >= 0 and mask <= ALL_TRICKS and float(mask) == floorf(float(mask)) else 0
	var certificate: bool = tricks == ALL_TRICKS and raw.get("certificate") == true
	return {"started":raw.get("started") == true,"parts":parts,"board":board,"claimed":claimed,
		"lesson":lesson,"tricks":tricks,"certificate":certificate,"permit":certificate and raw.get("permit") == true}

static func _browser_raw(host: Node) -> Variant:
	var key := _browser_key(host)
	var raw: Variant = JavaScriptBridge.eval("try { localStorage.getItem(%s) } catch { null }" % JSON.stringify(key), true) if not key.is_empty() else null
	return JSON.parse_string(raw) if raw is String else null

static func browser_progress(host: Node, server: Dictionary) -> Dictionary:
	var local: Variant = _browser_raw(host)
	if server.is_empty():
		return _clean(local) # Older account servers still use the browser save.
	var remote := _clean(server.progress)
	if not local is Dictionary or local.get("_epoch", 0) != server.epoch:
		return remote # An explicit server reset must not re-import a stale save.
	var pending := _clean(local)
	remote.parts |= pending.parts
	remote.tricks |= pending.tricks
	if remote.board.is_empty():
		remote.board = pending.board
	for flag in ["started", "claimed", "lesson", "certificate", "permit"]:
		remote[flag] = remote[flag] or pending[flag]
	return _clean(remote)

static func state(host: Node) -> Dictionary:
	if OS.has_feature("web"):
		var session := host.get_node_or_null("/root/WillowbrookBrowserSession")
		return browser_progress(host, session.skate_account_progress() if session != null else {})
	var profile := _profile(host)
	return _clean(profile.snapshot().get(KEY) if profile != null else null)

static func _save(host: Node, next: Dictionary) -> bool:
	if OS.has_feature("web"):
		var key := _browser_key(host)
		if key.is_empty():
			return false
		var session := host.get_node("/root/WillowbrookBrowserSession")
		var server: Dictionary = session.skate_account_progress()
		var cached := next.duplicate()
		if not server.is_empty():
			cached["_epoch"] = server.epoch
		var payload := JSON.stringify(cached)
		# Verify the actual value stored. A JavaScriptBridge eval result is
		# not a reliable acknowledgement when comparing a JS boolean to true.
		var saved: Variant = JavaScriptBridge.eval(
			"(() => { try { const key = %s; localStorage.setItem(key, %s); return localStorage.getItem(key); } catch { return null; } })()" %
			[JSON.stringify(key), JSON.stringify(payload)], true)
		if not saved is String or saved != payload:
			return false
		session.queue_skate_progress()
		return true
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

static func start_lesson(host: Node) -> bool:
	var progress := state(host)
	if not progress.claimed or progress.lesson:
		return false
	progress.lesson = true
	return _save(host, progress)

static func record_landing(host: Node, ollie: bool, spin_degrees: int, combo: String) -> int:
	if not ollie and spin_degrees < 180 and combo.is_empty():
		return 0
	var progress := state(host)
	if not progress.lesson or progress.certificate:
		return 0
	var before: int = progress.tricks
	if ollie:
		progress.tricks |= 1
	if spin_degrees >= 180:
		progress.tricks |= 2
	for part in combo.split(" + ", false):
		var label := part
		var spin := part.split("°", true, 1)
		# Linked tricks use display labels such as "360° Kickflip"
		# (or "360°" on its own). Credit both pieces of the clean combo.
		if spin.size() == 2 and spin[0].is_valid_int() and int(spin[0]) >= 180:
			progress.tricks |= 2
			label = spin[1].strip_edges()
		elif part.is_valid_int() and int(part) >= 180:
			progress.tricks |= 2
		var index := TRICKS.find(label)
		if index >= 2:
			progress.tricks |= 1 << index
	var added: int = progress.tricks ^ before
	return added if added != 0 and _save(host, progress) else 0

static func award_certificate(host: Node) -> bool:
	var progress := state(host)
	if progress.tricks != ALL_TRICKS or progress.certificate:
		return false
	progress.certificate = true
	return _save(host, progress)

static func issue_permit(host: Node) -> bool:
	var progress := state(host)
	if not progress.certificate or progress.permit:
		return false
	progress.permit = true
	return _save(host, progress)

static func missing_tricks(mask: int) -> String:
	var names := PackedStringArray()
	for i in TRICKS.size():
		if (mask & (1 << i)) == 0:
			names.append(TRICKS[i])
	return ", ".join(names)

static func clue(progress: Dictionary) -> String:
	var missing: Array[String] = []
	for part: int in LABELS:
		if (progress.parts & part) == 0:
			missing.append(CLUES[part])
	return "Look for " + ", ".join(missing) + "." if not missing.is_empty() else "You have all three bundles. Bring them to my workbench."

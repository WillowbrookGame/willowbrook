extends RefCounted
## Backpack state is a set of catalog quantities plus one carried item.
## Personal gear and their Star debit are committed together on native.
const SLOT_COUNT := 12
const CATALOG := {
	"field_notebook":{"name":"Field Notebook","details":"A place to keep track of things you discover.","cap":1},
	"garden_seeds":{"name":"Garden Seeds","details":"A small packet for a future planting activity.","cap":99},
	"jetpack":{"name":"Jetpack","details":"Personal gear for a licensed pilot.","cap":1,"price":120},
	"hang_glider":{"name":"Hang Glider","details":"Equip, face a steep drop, and choose Launch hang glider.","cap":1,"price":60},
}
const GEAR := ["hang_glider","jetpack"]
const LICENSE := preload("res://game/skyhill/license_progress.gd")
const SAMPLES := {
	"field_notebook":{"spot":Vector3(-2.5,.08,.75),"quantity":1,"color":Color("#346d8a")},
	"garden_seeds":{"spot":Vector3(2.5,.08,.75),"quantity":3,"color":Color("#d0a252")},
}
var profile: RefCounted

func _init(owner: RefCounted) -> void:
	profile = owner

static func for_world(tree: SceneTree, local: RefCounted = null) -> RefCounted:
	if not OS.has_feature("web"):
		if local != null: return local
		if tree.has_meta("willowbrook_profile"): return tree.get_meta("willowbrook_profile")
		return load("res://game/progression/profile.gd").new()
	var account := tree.root.get_node_or_null("WillowbrookBrowserSession")
	if account==null or not account.admitted: return null
	return AccountBag.new(account)

# Adapt only the backpack operations used by Town. Star debits and personal
# gear always come from the existing store receipt.
class AccountBag:
	extends RefCounted
	signal changed
	var account: Node
	var player: int

	func _init(session: Node) -> void:
		account = session
		player = session.skate_profile_id()

	func snapshot() -> Dictionary:
		var contents := {"items":{},"selected":"","collected":[]}
		var result := {"backpack":contents,"stars":0}
		if not account.admitted or player!=account.skate_profile_id(): return result
		var saved: Dictionary = account.activities.value("backpack",{})
		contents.collected = saved.get("collected",[])
		for id in contents.collected: contents.items[id] = SAMPLES[id].quantity
		for id in account.saved_flight_gear():
			if id in GEAR: contents.items[id] = 1
		if contents.items.has(saved.get("selected","")): contents.selected = saved.selected
		result.stars = account.saved_stars()
		return result

	func commit(next: Dictionary) -> bool:
		if player!=account.skate_profile_id(): return false
		var bag: Dictionary = next.backpack
		if not account.activities.submit(account,"backpack",{"collected":bag.collected,"selected":bag.selected}): return false
		changed.emit()
		return true

static func owns(tree: SceneTree, id: String) -> bool:
	var saved := for_world(tree)
	return saved != null and saved.snapshot().backpack.items.has(id)

static func licensed(tree: SceneTree, id: String) -> bool:
	var online := OS.has_feature("web")
	return LICENSE.for_player(tree, online).licensed and (id == "hang_glider" or (id == "jetpack" and LICENSE.for_player(tree, online, "jetpack", 6).licensed))

func purchase_issue(tree: SceneTree, id: String) -> String:
	if profile == null or id not in GEAR: return "This item is unavailable."
	var state: Dictionary = profile.snapshot()
	if state.backpack.items.has(id): return "Owned"
	if not licensed(tree,id):
		return "Earn your hang-glider license at Skyhill Park first." if id == "hang_glider" else "Earn your jetpack license at Skyhill Academy first."

	if state.backpack.items.size() >= SLOT_COUNT: return "Your backpack is full."
	var stars: int = state.stars
	if OS.has_feature("web"):
		var account := tree.root.get_node_or_null("WillowbrookBrowserSession")
		if account == null or not account.has_method("flight_shop_available") or not account.flight_shop_available():
			return "Reconnect to the updated town server to buy gear."
		if account.flight_purchase_pending(): return "Waiting for the store."
		stars = account.saved_stars()
	if stars < CATALOG[id].price: return "You need %d stars." % CATALOG[id].price
	return ""

func purchase(tree: SceneTree, id: String) -> String:
	if OS.has_feature("web"): return "Use the General Store checkout."
	var reason := purchase_issue(tree,id)
	if not reason.is_empty(): return reason
	var next: Dictionary = profile.snapshot()
	next.stars -= int(CATALOG[id].price)
	next.backpack.items[id] = 1
	return "" if profile.commit(next) else "Could not save your purchase. No stars were spent."

static func default_state() -> Dictionary:
	return {"items":{},"selected":"","collected":[]}

static func valid(state: Variant) -> bool:
	if not state is Dictionary or not state.get("items") is Dictionary or not state.get("selected") is String or not state.get("collected") is Array:
		return false
	if state.items.size() > SLOT_COUNT: return false
	for id in state.items:
		if not CATALOG.has(id) or not state.items[id] is int or state.items[id] <= 0 or state.items[id] > CATALOG[id].cap:
			return false
	var seen := {}
	for id in state.collected:
		if not SAMPLES.has(id) or seen.has(id): return false
		seen[id] = true
	return state.selected.is_empty() or state.items.has(state.selected)

func snapshot() -> Dictionary:
	return profile.snapshot().backpack if profile != null else default_state()

func collect_sample(id: String) -> bool:
	if profile == null or not SAMPLES.has(id):
		return false
	var next: Dictionary = profile.snapshot()
	var bag: Dictionary = next.backpack
	if id in bag.collected or (not bag.items.has(id) and bag.items.size() >= SLOT_COUNT):
		return false
	var count: int = int(bag.items.get(id,0)) + int(SAMPLES[id].quantity)
	if count > CATALOG[id].cap:
		return false
	bag.items[id] = count
	bag.collected.append(id)
	return profile.commit(next)

func choose(id: String) -> bool:
	if profile == null:
		return false
	var next: Dictionary = profile.snapshot()
	var bag: Dictionary = next.backpack
	if not id.is_empty() and not bag.items.has(id):
		return false
	if bag.selected == id:
		return true
	bag.selected = id
	return profile.commit(next)

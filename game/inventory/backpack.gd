extends RefCounted
## Backpack state is a set of catalog quantities plus one carried item.
## A store can grant gear later; this prototype only exposes two free samples.
const SLOT_COUNT := 12
const CATALOG := {
	"field_notebook":{"name":"Field Notebook","details":"A place to keep track of things you discover.","cap":1},
	"garden_seeds":{"name":"Garden Seeds","details":"A small packet for a future planting activity.","cap":99},
	"jetpack":{"name":"Jetpack","details":"Personal gear for a licensed pilot.","cap":1},
}
const SAMPLES := {
	"field_notebook":{"spot":Vector3(-2.5,.08,.75),"quantity":1,"color":Color("#346d8a")},
	"garden_seeds":{"spot":Vector3(2.5,.08,.75),"quantity":3,"color":Color("#d0a252")},
}
var profile: RefCounted

func _init(owner: RefCounted) -> void:
	profile = owner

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

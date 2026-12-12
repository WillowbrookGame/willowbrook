extends RefCounted
## Stable account IDs, player looks and role-specific Town residents.
const ROSTER := preload("res://game/avatars/player_roster.json")
enum Activity { LAND, SKATE, DIVE }
const SUFFIX := ["", "-skate", "-dive"]
const DEFAULT := "male-a"
const GROUND_MOTION := preload("res://game/avatars/trail/ground_motion.gd")
const ROOT := "res://game/"
const MODELS := {
	"male-a":"character-male-a.glb",
	"male-b":"interiors/art/kenney-mini/character-male-b.glb",
	"male-c":"avatars/models/character-male-c.glb",
	"male-d":"avatars/models/character-male-d.glb",
	"male-e":"town_assets/kenney-mini-npcs/character-male-e.glb",
	"male-f":"avatars/models/character-male-f.glb",
	"male-g":"avatars/models/character-male-g.glb",
	"female-a":"beach_art/kenney-mini/character-female-a.glb",
	"female-b":"interiors/art/kenney-mini/character-female-b.glb",
	"female-c":"interiors/art/kenney-mini/character-female-c.glb",
	"female-d":"town_assets/kenney-mini-npcs/character-female-d.glb",
	"female-e":"avatars/models/character-female-e.glb",
	"female-f":"avatars/models/character-female-f.glb",
	"alien":"avatars/models/character-alien.glb",
	"knight":"avatars/models/character-knight.glb",
	"raider":"avatars/models/character-raider.glb",
	"robot":"avatars/models/character-robot.glb",
	"soldier":"avatars/models/character-soldier.glb",
	"worker":"town_assets/kenney-mini-npcs/character-worker.glb",
	"zombie":"avatars/models/character-zombie.glb",
}

static func sanitize(value: Variant) -> String:
	return str(value) if value is String and (MODELS.has(value) or value in WARDROBE.BOOK.data.characters) else DEFAULT

static func instantiate(value: Variant) -> Node3D:
	var id := sanitize(value)
	var path := ROOT + str(MODELS[id if MODELS.has(id) else rig_id(id)])
	var resource := (load(path) as PackedScene) if ResourceLoader.exists(path) else null
	if resource == null:
		id = DEFAULT
		resource = load(ROOT + str(MODELS[DEFAULT])) as PackedScene
	var model := resource.instantiate() as Node3D
	model.set_meta("avatar_id",id)
	return model

## Role names come from the local scene, never from an account or snapshot.
static func instantiate_neighbor(role: String, fallback: String) -> Node3D:
	var path := ROOT + "avatars/neighbors/" + role + ".glb"
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		push_warning("Missing resident " + role)
		return instantiate(fallback)
	var model := scene.instantiate() as Node3D
	model.set_meta("avatar_id",sanitize(fallback))
	model.set_meta("npc_role",role)
	var player := animator(model)
	for clip in ["idle","walk","sprint","sit"]:
		if player.has_animation(clip):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	return model

static func instantiate_teammate(alias: String, id: String) -> Node3D:
	if alias not in ["Pip","Scout","Sunny"]:
		return instantiate_player(id)
	return instantiate_neighbor(alias.to_lower(),id)

static func player_look(value: Variant) -> String:
	var id := sanitize(value)
	for look: String in ROSTER.data:
		if id in ROSTER.data[look]:
			return look
	return "Zoe" if id.begins_with("female-") else "Kai"

const WARDROBE := preload("res://game/avatars/wardrobe_mesh.gd")

# Reuse the original animation libraries and inverse binds. Each additional
# child has a distinct skinned face, palette and default kit.
static func rig_id(id: String) -> String:
	var book: Dictionary = WARDROBE.BOOK.data
	var index: int = book.names.find(player_look(id))
	return book.characters[int(book.rigs[index])]

static func instantiate_player(value: Variant, activity := Activity.LAND, style := "-----") -> Node3D:
	var id := sanitize(value)
	var look := player_look(id)
	# Build paths only from local roster names. Keep the original ID for presence,
	# scene changes and riding, even if an asset is missing from a Web export.
	var candidates := ["Zoe", "Mia", "June"] if id.begins_with("female-") else ["Kai", "Finn", "Leo"]
	var base := player_look(rig_id(id))
	candidates.erase(base)
	candidates.push_front(base)
	var template: PackedScene
	for candidate: String in candidates:
		var path := "res://game/avatars/trail/%s%s.glb" % [candidate.to_lower(), SUFFIX[activity]]
		if ResourceLoader.exists(path, "PackedScene"):
			template = load(path) as PackedScene
		if template != null:
			break
		push_warning("Missing player model " + path)
	if template == null:
		# Legacy rigs remain packaged as fallbacks.
		if activity == Activity.LAND:
			return instantiate(id)
		var path := ("res://game/scuba/rigs/%s.glb" if activity == Activity.DIVE else "res://game/skatepark/rig/%s-skate.glb") % (id if MODELS.has(id) else rig_id(id))
		template = load(path) as PackedScene
		look = ""
	var model := template.instantiate() as Node3D
	model.set_meta("avatar_id", id)
	if not look.is_empty():
		model.set_meta("player_look", look)
		WARDROBE.apply(model, style, activity == Activity.SKATE, activity == Activity.DIVE)
	if activity == Activity.LAND:
		var player := animator(model)
		for clip in ["idle","walk","sprint"]:
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	return model

static func animator(model: Node3D) -> AnimationPlayer:
	return model.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer


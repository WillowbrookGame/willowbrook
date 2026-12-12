extends RefCounted

const SPECIES := ["beaver","bee","bunny","cat","caterpillar","chick","cow","crab","deer","dog","elephant","fox","giraffe","hog","koala","lion","monkey","panda","parrot","penguin","pig","polar","tiger"]
const COST := 8
const MOTION := preload("res://game/avatars/trail/ground_motion.gd")
const ROOT := "res://game/pets/models/"
const SIZES := {"bee":.79,"bunny":.85,"cat":.88,"caterpillar":.82,"chick":.77,
	"crab":.88,"deer":.93,"fox":.94,"giraffe":.85,"parrot":.88,"pig":.91}
static var _models: Dictionary = {}

static func display(species: String) -> String:
	return "Polar bear" if species=="polar" else species.capitalize()

# Only retire the companion. Catches, the photo book and all other pets keep their IDs.
static func retire_fish(profile: Dictionary) -> void:
	var legacy: Variant = profile.get("pet")
	if legacy is Dictionary and legacy.get("kind") == "fish":
		profile.pet = {}
	var pets: Variant = profile.get("pets")
	if not pets is Dictionary or not pets.get("owned") is Array: return
	for i in range(pets.owned.size()-1,-1,-1):
		var row: Variant = pets.owned[i]
		if row is Dictionary and row.get("species") == "fish":
			if row.get("id") == pets.get("activeId"): pets.activeId = null
			pets.owned.remove_at(i)

static func state(profile: Dictionary) -> Dictionary:
	var current: Variant = profile.get("pets")
	if current is Dictionary and current.get("owned") is Array:
		return current.duplicate(true)
	var legacy: String = str(profile.get("pet",{}).get("kind",""))
	if legacy in SPECIES:
		return {"owned":[{"id":"legacy-pet","species":legacy}],"activeId":null}
	return {"owned":[],"activeId":null}

static func active_species(pets: Dictionary) -> String:
	for row: Dictionary in pets.get("owned",[]):
		if row.get("id")==pets.get("activeId") and row.get("species") in SPECIES:
			return String(row.species)
	return ""

static func make(species: String) -> Node3D:
	if species not in SPECIES: return null
	if not _models.has(species):
		_models[species] = load(ROOT+species+".glb")
	var scene: PackedScene = _models[species]
	if scene == null: return null
	var pet := scene.instantiate() as Node3D
	pet.set_meta("species",species)
	pet.scale *= float(SIZES.get(species,1.0))
	var animator: AnimationPlayer = pet.get_node("AnimationPlayer")
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	for clip in ["idle","walk","run"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play("idle")
	animator.seek(randf()*animator.current_animation_length,true)
	return pet

# Retain the gait across small speed changes. The 15- and 9-frame cycles cover
# .45 and .96 metres before scaling. Paws stay planted for 28% of a run cycle.
static func animate(pet: Node3D, speed: float) -> void:
	var animator: AnimationPlayer = pet.get_node("AnimationPlayer")
	var pace := speed / pet.scale.x
	var clip := "idle"
	var rate := 1.0
	if pace > (1.6 if animator.current_animation == "run" else 2.0):
		clip = "run"
		var kind: String = pet.get_meta("species")
		if kind in ["bee","crab","caterpillar"]:
			rate = clampf(pace / 3.2,.72,1.65)
		else:
			var phase := animator.current_animation_position if animator.current_animation==clip else 0.0
			var step := .3 if kind=="bunny" else .15
			rate = MOTION.stride_rate(phase,pace/3.2,pet.get_physics_process_delta_time(),.084,step)
	elif pace > .08:
		clip = "walk"
		rate = clampf(pace / .90,.32,1.9)
	if animator.current_animation != clip:
		animator.play(clip,.12)
	animator.speed_scale = rate

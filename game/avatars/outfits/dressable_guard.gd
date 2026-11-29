extends Node3D
## Outfit meshes share one animated rig. Exposed skin stays visible in every outfit.
const MODEL := preload("res://game/avatars/outfits/town-guard.glb")
const OUTFITS := {
	"base": [&"BaseBody", &"BaseHead", &"BaseHairCrown"],
	"security": [&"SecurityUniform", &"SecurityInsignia", &"SecurityCap", &"SecurityHead"],
	"casual": [&"CasualOutfit", &"CasualPocket", &"BaseHead", &"BaseHairCrown"],
}
var model: Node3D
var animator: AnimationPlayer
var outfit := ""
var _parts := {}

func _ready() -> void:
	model = MODEL.instantiate()
	model.scale = Vector3.ONE * 2.8
	add_child(model)
	animator = model.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
	for group in OUTFITS.values():
		for name in group:
			var part := model.find_child(name, true, false) as MeshInstance3D
			assert(part != null, "Missing rigged outfit mesh: %s" % name)
			_parts[name] = part
	set_outfit("base")

func set_outfit(id: String) -> bool:
	if model == null or not OUTFITS.has(id):
		return false
	for part in _parts:
		_parts[part].visible = part in OUTFITS[id]
	outfit = id
	return true

func play_patrol(clip: String, rate := 1.0) -> void:
	if animator == null or not animator.has_animation(clip):
		return
	if animator.current_animation != clip:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		animator.play(clip, 0.15)
	animator.speed_scale = rate

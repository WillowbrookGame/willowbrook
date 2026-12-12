extends SceneTree
## Checks every selectable avatar through the real Reef presentation and input.
const AVATARS = preload("res://game/avatars/catalog.gd")
const DIVER = preload("res://game/scuba/diver_presentation.gd")
const SWIM = preload("res://game/scuba/animation/swim_animation.gd")
const REEF = "res://game/scuba/reef.tscn"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	for id in AVATARS.MODELS:
		set_meta("scuba_avatar",id)
		if change_scene_to_file(REEF)!=OK:
			quit(1)
			return
		await scene_changed
		await physics_frame
		var reef := current_scene
		var model: Node3D = reef.avatar
		var sk := model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		_check(model.get_meta("avatar_id")==id and model.scene_file_path=="res://game/avatars/trail/%s-dive.glb"%AVATARS.player_look(id).to_lower(),id+" uses its mapped dive model")
		if not SWIM.has_flutter(sk) or reef.swim_player==null:
			_check(false,id+" could not bind the articulated animation")
			continue
		for child: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if child.name.to_lower().contains("mesh"):
				var mat := child.mesh.surface_get_material(0) as StandardMaterial3D
				_check(mat!=null and mat.albedo_texture!=null,id+" retains its palette")
		var left := model.find_child("LeftDiveFin",true,false)
		var right := model.find_child("RightDiveFin",true,false)
		_check(left!=null and right!=null and left.get_parent().bone_name=="ankle-left" and right.get_parent().bone_name=="ankle-right",id+" fins are anchored to ankles")
		var before: Vector3 = reef.diver.position
		_key(KEY_W,true)
		for _i in range(8): await physics_frame
		_key(KEY_W,false)
		_check(reef.diver.position.distance_to(before)>.04 and reef.swim_player.current_animation==SWIM.STROKE,id+" input moves the diver and starts the kick")
		reef.set_physics_process(false)
		var player: AnimationPlayer = reef.swim_player
		var cycle := player.get_animation(SWIM.STROKE)
		var heights: Array[Vector2] = []
		player.speed_scale=0
		for phase: float in [0,.25,.5,.75,1]:
			player.seek(phase*cycle.length,true)
			await process_frame
			heights.append(Vector2(sk.get_bone_global_pose(sk.find_bone("knee-left")).origin.y,
				sk.get_bone_global_pose(sk.find_bone("knee-right")).origin.y))
		for i in range(heights.size()-1):
			var d := heights[i+1]-heights[i]
			_check(absf(d.x)>.015 and absf(d.y)>.015 and d.x*d.y<0,id+" whole legs travel in opposite directions")
		_check(heights[0].distance_to(heights[4])<.001,id+" loop closes")
		DIVER.animate(player,false)
		player.advance(.25)
		_check(player.current_animation==SWIM.AQUATIC_IDLE,id+" returns to the hover clip")
	# An older rig still uses its legacy animation and gear mount.
	var legacy := AVATARS.instantiate(AVATARS.DEFAULT)
	root.add_child(legacy)
	var legacy_player := DIVER.fit(legacy)
	var fin := legacy.find_child("LeftDiveFin",true,false)
	_check(legacy_player!=null and fin!=null and fin.get_parent().bone_name=="leg-left","Original rig keeps its legacy fin mount")
	legacy.free()
	if failures==0:print("PASS %d Reef avatars: each roster mesh, palette, legs, fin sockets, actual controls and hover; original rig fallback"%AVATARS.MODELS.size())
	quit(1 if failures else 0)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)

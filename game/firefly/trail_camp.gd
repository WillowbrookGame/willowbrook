extends Node3D
## Local coordinates here are the same as Forest in woods.tscn.
const TRAIL := preload("res://game/firefly/trail.gd")
const SOLO := preload("res://game/firefly/camp_solo.gd")
const SITE := Vector3(-19,0,11)
const PIT := SITE + Vector3(0,.82,2)
const JOBS := ["tents","hearth","maple","crackle"]
var step := 0
var failed := false
var _solo: SOLO
var _state: Array = []
var _maple: Node3D
var _flame: MeshInstance3D
var _clock := 0.0
var _received := 0
var _last_cue := -1
var _notice: Label3D
var _until := 0
var pets := 0


# The trail forks left at the first bend. Leave an open clearing by the fire.
static func depth(x: float) -> float:
	return 12.0 + 5.0*smoothstep(6.0,17.0,-x)


static func limit(x: float, d: float) -> float:
	var width := lerpf(4.1,6.0,smoothstep(10,15,-x))
	return clampf(d,depth(x)-width,depth(x)+width)


func prepare(paint: Material, fire: Mesh) -> void:
	match step:
		0:
			var camp := _model("camp")
			if camp == null: return
			camp.position = SITE
			TRAIL.camp_collision(camp)
			for part: MeshInstance3D in camp.find_children("*","MeshInstance3D",true,false):
				part.material_override = paint
		1:
			# The full Woods fire and reflection shaders each link five new
			# programs on Web. Use the existing two-colour woodland flame.
			_flame = MeshInstance3D.new()
			_flame.mesh = fire
			_flame.material_override = paint
			_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_flame.position = PIT - Vector3.UP*.47
			add_child(_flame)
		2:
			_maple = _model("maple")
			if _maple == null: return
			_maple.visible = false
			_maple.scale = Vector3.ONE*1.52
			var animator: AnimationPlayer = _maple.get_node("AnimationPlayer")
			for clip in animator.get_animation_list():
				if clip!="RESET": animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			_notice = TRAIL.sign_at(self,Vector3.ZERO,"Maple",.0045)
			_notice.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_notice.hide()
			if not OS.has_feature("web"): _solo = SOLO.new()
		3:
			var _sound := AudioStreamPlayer3D.new()
			_sound.stream = load("res://game/firefly/crackle.wav")
			_sound.position = PIT
			_sound.max_distance = 12
			_sound.unit_size = 3
			_sound.volume_db = -14
			add_child(_sound)
			_sound.play()
	step += 1


func _model(id: String) -> Node3D:
	var scene := load("res://game/firefly/"+id+".glb") as PackedScene
	if scene == null:
		failed = true
		hide()
		return null
	var model := scene.instantiate() as Node3D
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model


func sync(data: Dictionary, me: int) -> void:
	_state = data.fox
	_received = Time.get_ticks_msec()
	var cue = data.cue
	if cue is Array and cue[0] != _last_cue:
		if _last_cue >= 0 and cue[1]=="pet" and int(cue[2])==me: _happy()
		_last_cue = int(cue[0])
	elif cue == null: _last_cue = 0


func _happy() -> void:
	pets += 1
	_until = Time.get_ticks_msec()+1600


func nearby(body: CharacterBody3D) -> bool:
	return step==JOBS.size() and _maple.visible and body.is_on_floor() and body.global_position.distance_to(_maple.global_position)<2.27


func pet(body: CharacterBody3D) -> void:
	if _solo:
		_solo.act("pet",-1,to_local(body.global_position))
		_happy()
	else:
		get_node("/root/WillowbrookBrowserSession").camp_action("pet",-1,0)


func update(delta: float, body: CharacterBody3D, inside: bool) -> void:
	if step!=JOBS.size(): return
	_clock += delta
	_flame.scale.y = 1.0+.12*sin(9*_clock)+.08*sin(13*_clock)
	_flame.rotation.z = .06*sin(_clock*7)
	if not inside:
		_state = []
		_maple.hide()
		_notice.hide()
		_last_cue = -1
		return
	if _solo:
		_solo.tick(delta,body,to_local(body.global_position))
		_state = _solo.view.fox
	if _state.is_empty() or (_solo==null and Time.get_ticks_msec()-_received>3000):
		_maple.hide()
		_notice.hide()
		return
	var dest := Vector3(_state[0],.035,_state[1])
	_maple.position = _maple.position.lerp(dest,1.-exp(-delta*11)) if _maple.visible else dest
	_maple.show()
	_maple.rotation.y = rotate_toward(_maple.rotation.y,_state[2],delta*6.5)
	var animator: AnimationPlayer = _maple.get_node("AnimationPlayer")
	if animator.current_animation != _state[3]: animator.play(_state[3],.16)
	_notice.position = _maple.position + Vector3.UP*1.45
	var camera := get_viewport().get_camera_3d()
	_notice.visible = body.global_position.distance_to(_maple.global_position)<8 and camera != null and camera.global_position.distance_to(_notice.global_position)>3
	_notice.text = "Happy Maple!" if Time.get_ticks_msec()<_until else "Maple"

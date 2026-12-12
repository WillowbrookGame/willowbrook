extends Node
## Keep the grip inside Finn’s palm as the wrist moves.
const PALM_REST := Vector3(-.279,.288,-.017)
const GRIP_POINT := Vector3(0,.075,0)
var _palm: Vector3
var _display: Node3D
var _rig: Skeleton3D
var _wrist := -1
var _rod: Node3D
var _visual: Node3D
var _bobber: Node3D
var _line := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var line_tip := Vector3.INF

func bind(display: Node3D) -> void:
	_display = display
	_rod = display.get_node("FishingRod")
	_visual = _rod.get_node("PierSpinningRod")
	_bobber = display.get_node("Bobber")
	var rigs := display.get_node("Finn").find_children("*","Skeleton3D",true,false)
	if not rigs.is_empty():
		_rig = rigs[0] as Skeleton3D
		_wrist = _rig.find_bone("wrist-right")
		if _wrist >= 0:
			_palm = _rig.get_bone_global_rest(_wrist).affine_inverse() * PALM_REST
	_material.albedo_color = Color("fff4d6")
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var line_node := MeshInstance3D.new()
	line_node.name = "FishingLine"
	line_node.mesh = _line
	display.add_child(line_node)
	process_priority = 10
	refresh()

func hand_world() -> Vector3:
	if _wrist < 0:
		return Vector3.INF
	return _rig.to_global(_rig.get_bone_global_pose(_wrist) * _palm)

func _process(_delta: float) -> void:
	refresh()

func refresh() -> void:
	if _display == null:
		return
	if _wrist >= 0:
		var hand := _display.to_local(hand_world())
		# Point the rod out over the water, with the spinning reel below the grip.
		var shaft := Vector3(.90,.36,.23).normalized()
		var reel_up := (Vector3.UP - shaft * shaft.y).normalized()
		var orientation := Basis(shaft.cross(reel_up), shaft, reel_up)
		_rod.transform = Transform3D(orientation, hand - orientation * (_visual.transform * GRIP_POINT))
	var tip := _display.to_local(_visual.to_global(Vector3.UP))
	if tip.is_equal_approx(line_tip):
		return
	line_tip = tip
	_line.clear_surfaces()
	_line.surface_begin(Mesh.PRIMITIVE_LINES,_material)
	_line.surface_add_vertex(tip)
	_line.surface_add_vertex(_bobber.position)
	_line.surface_end()

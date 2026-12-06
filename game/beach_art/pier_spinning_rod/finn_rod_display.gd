extends Node
## Fits the authored rod's cork grip to Finn's animated right arm.
# Kenney has one mitten-shaped hand mesh at the end of this arm bone.
const HAND_CENTER := Vector3(-.209,.017,-.042)
const GRIP_POINT := Vector3(0,.075,0)
# Pull the grip to the inside of the right forearm in FinnDisplay space.
const INBOARD_GRIP_OFFSET := Vector3(0,0,-.23)

var _display: Node3D
var _rig: Skeleton3D
var _arm := -1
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
		_arm = _rig.find_bone("arm-right")
	_material.albedo_color = Color("fff4d6")
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var line_node := MeshInstance3D.new()
	line_node.name = "FishingLine"
	line_node.mesh = _line
	display.add_child(line_node)
	process_priority = 10
	refresh()

func hand_world() -> Vector3:
	if _arm < 0:
		return Vector3.INF
	return _rig.to_global(_rig.get_bone_global_pose(_arm) * HAND_CENTER) + _display.global_basis * INBOARD_GRIP_OFFSET

func _process(_delta: float) -> void:
	refresh()

func refresh() -> void:
	if _display == null:
		return
	if _arm >= 0:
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
	_line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,_material)
	_line.surface_add_vertex(tip)
	_line.surface_add_vertex(Vector3(3.9,-.20,_bobber.position.z))
	_line.surface_add_vertex(_bobber.position)
	_line.surface_end()

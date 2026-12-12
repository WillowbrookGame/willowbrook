extends Node3D
## Physical scissors, temporary cutting guides, and small hair clippings for the Salon.
const SCISSORS := preload("res://game/salon/styling_art/salon-scissors.glb")
const REST := Vector3(6.54,1.241,-3.056)
const TIP := Vector3(.155,0,0)
const GUIDE_Y := -.407
const GUIDE_Z := -.854
const SECTION_GAP := .245

var model: Node3D
var _head: Node3D
var _blades: Array[Node3D] = []
var _marks: Array[Node3D] = []
var _blade_tween: Tween
var _fragments: Array[Node3D] = []

func setup(customer_head: Node3D) -> void:
	_head = customer_head
	model = SCISSORS.instantiate()
	add_child(model)
	for blade in ["BladeTop","BladeBottom"]:
		var part := model.find_child(blade,true,false) as Node3D
		assert(part != null)
		_blades.append(part)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#edcfa2")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dash := BoxMesh.new()
	dash.size = Vector3(.046,.012,.008)
	for section in 3:
		var marker := Node3D.new()
		marker.name = "TrimGuide%d" % section
		_head.add_child(marker)
		marker.position = guide_point(section)
		for j in 3:
			var item := MeshInstance3D.new()
			item.mesh = dash
			item.material_override = material
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			marker.add_child(item)
			item.position.x = (j-1)*.065
		marker.hide()
		_marks.append(marker)
	rest()

func guide_point(i: int) -> Vector3:
	return Vector3((i-1)*SECTION_GAP,GUIDE_Y,GUIDE_Z)

func guide_world(i: int) -> Vector3:
	return _head.to_global(guide_point(i))

func show_guides(on: bool,cut: Array[bool]) -> void:
	for i in _marks.size(): _marks[i].visible = on and not cut[i]

func rest() -> void:
	if _blade_tween != null and _blade_tween.is_valid(): _blade_tween.kill()
	model.position = REST
	model.rotation = Vector3(-PI/2,-.10,0)
	_blades[0].rotation.z = .04
	_blades[1].rotation.z = -.04

func hold_at(at: Vector3) -> void:
	model.rotation = Vector3.ZERO
	model.position = at-TIP

func reset() -> void:
	rest()
	for mark in _marks: mark.hide()
	for piece in _fragments:
		if is_instance_valid(piece): piece.queue_free()
	_fragments.clear()

func play_snip(i: int) -> void:
	if _blade_tween != null and _blade_tween.is_valid(): _blade_tween.kill()
	_blades[0].rotation.z = .18
	_blades[1].rotation.z = -.18
	_blade_tween = create_tween()
	_blade_tween.set_parallel(true)
	_blade_tween.tween_property(_blades[0],"rotation:z",-.095,.085)
	_blade_tween.tween_property(_blades[1],"rotation:z",.095,.085)
	_blade_tween.chain().tween_property(_blades[0],"rotation:z",.075,.13)
	_blade_tween.parallel().tween_property(_blades[1],"rotation:z",-.075,.13)
	for n in 4:
		var strand := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(.009,.062-.008*n,.009)
		strand.mesh = shape
		var hair := StandardMaterial3D.new()
		hair.albedo_color = Color("#624132")
		strand.material_override = hair
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strand)
		_fragments.append(strand)
		strand.global_position = guide_world(i)+Vector3((n-1.5)*.026,-.025,.005)
		strand.rotation.z = (n-1.5)*.24
		var fall := create_tween().set_parallel(true)
		fall.tween_property(strand,"global_position",strand.global_position+Vector3((n-1.5)*.084,-.63,.13),.49).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(strand,"rotation:z",.61*(n-1.5),.49)
		fall.chain().tween_callback(strand.queue_free)

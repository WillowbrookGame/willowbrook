extends "res://game/scuba/charter_view.gd"
## One visual owner in the chart frame. Never spawn a helm, body or camera.
const Avatars := preload("res://game/avatars/catalog.gd")
const Look := preload("res://game/scuba/dive_look.gd")
var shore
var foam := MeshInstance3D.new()
var seats := {}
var roster: Array = []

func mount(swim) -> void:
	shore=swim
	var source := (load("res://island-offshore-charter.glb") as PackedScene).instantiate() as Node3D
	source.scale=Vector3.ONE*1.9
	source.hide()
	add_child(source)
	setup(source)
	source.free()
	_make_wash()
	set_process(false)

func _listener() -> Vector3:
	return get_parent().to_local(shore.body.global_position if shore.phase in ["deck","key","snow","up_ladder","diving"] else shore.point)

func _in_range() -> bool:
	# The shared water uses the regular depth buffer, including the Reef rocks.
	var p := _listener()
	return p.y > -10. and p.distance_squared_to(position)<32.*32.

# The helm uses twin tapered ribbons. Keep them on this hull so the
# transparent pane stays unchanged and another boat can have its own wake.
func _make_wash() -> void:
	var strip := ImmediateMesh.new()
	for side in [-1.,1.]:
		strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 9:
			var t := i/8.
			var width := .24*(1.-t)
			var x: float = side*(1.28+.29*t*8.)
			for edge in [-1.,1.]:
				strip.surface_set_color(Color("71d9e2") if edge==side else Color("e8ffff"))
				strip.surface_add_vertex(Vector3(x+width*edge,0,-8.*t))
		strip.surface_end()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	foam.mesh=strip
	foam.material_override=paint
	foam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.position=Vector3(0,.50,-3.25)/scale.x
	foam.hide()
	add_child(foam)

func _wake(_at: Vector3, _yaw: float, gain: float) -> void:
	foam.visible=gain>.05
	if foam.visible: foam.scale=Vector3(1.,1.,gain)/scale.x

func clear() -> void:
	super.clear()
	roster=[]
	for actor in seats.values():
		actor.hide()
		actor.queue_free()
	seats.clear()

func push(tick: int, hull: Dictionary) -> void:
	if not samples.is_empty() and tick<=samples.back().tick: return
	super.push(tick,hull)
	roster=hull.get("seats",[])
	for seat in seats.keys():
		var actor: Node3D=seats[seat]
		if not roster.has(actor.get_meta("row")):
			actor.hide()
			actor.queue_free()
			seats.erase(seat)

func _process(dt: float) -> void:
	super._process(dt)
	if not craft: return
	var distance := _listener().distance_to(position)
	var made := false
	for row in roster:
		var seat := int(row.seat)
		if not seats.has(seat):
			if made or distance>20.: continue
			var id := Avatars.sanitize(row.character)
			var model := Avatars.instantiate_player(id)
			if row.has("suit"): model=Look.walker_model(model,Avatars,id)
			add_child(model)
			model.scale=Vector3.ONE*2.5/scale.x
			model.position=Vector3(-.73 if seat==1 else .73,1.03,-1.76)/scale.x
			if row.has("suit"): Look.dress(model,row.suit)
			Avatars.animator(model).play("idle")
			model.set_meta("row",row)
			seats[seat]=model
			model.hide()
			made=true
		var actor: Node3D=seats[seat]
		actor.visible=visible and distance<(17. if actor.visible else 15.)
		actor.process_mode=PROCESS_MODE_INHERIT if actor.visible else PROCESS_MODE_DISABLED

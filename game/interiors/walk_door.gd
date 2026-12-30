extends Node3D
## Local +Z faces the person approaching. Both frames share one live view.
# A small initial movement tracks preparation. Give the player a visible
# swing even on a slow load. Exit and closing use the short animation.
const OPEN_SECONDS := .86
const LATCH_LIMIT := .20
const MIN_SWING_SECONDS := .40
const WIDTH := 1.92
const HEIGHT := 2.68
const VIEW_LAYER := 1 << 18
const INK := Color("233944")
const BRASS := Color("efba60")
const CREAM := Color("fff1d3")
const GLASS := Color("91bcc1")
var hinge: Node3D
var screen: MeshInstance3D
var aperture := Vector2(WIDTH,HEIGHT)
var _clip := .016
var _lever: Node3D
var _light: StandardMaterial3D
var stop: CollisionShape3D
var _paint := {}
var _cube := BoxMesh.new()


# Physical entrances share the same shoulder path and normal camera sweep.
static func guide_camera(arm: Vector3, shoulder: float, local_z: float, outward: bool) -> Vector3:
	var depth := local_z if outward else -local_z
	var amount := smoothstep(-.5,1.8,depth)*(1.-smoothstep(2.6,5.,depth))
	return arm.lerp(Vector3(shoulder*.2,.2,2.4),amount)


static func latch_amount(done: int, total: int) -> float:
	return LATCH_LIMIT * (done+1) / (total+1)


static func advance(amount: float, opening: bool, entering: bool, elapsed: float, delta: float) -> float:
	var duration := .38
	if opening and entering:
		duration = OPEN_SECONDS
		if elapsed>0.:
			duration = maxf(MIN_SWING_SECONDS,OPEN_SECONDS-elapsed)/(1.-LATCH_LIMIT)
	return move_toward(amount,1. if opening else 0.,delta/duration)


func _block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	if not _paint.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = .75
		_paint[color] = mat
	var part := MeshInstance3D.new()
	part.mesh = _cube
	part.material_override = _paint[color]
	part.position = at
	part.scale = size
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 28.
	parent.add_child(part)


# House doors already have a casing and a finished leaf. Mount the
# imported meshes on the hinge without changing their closed transform.
func setup_home(model: Node3D, outside: bool) -> void:
	var leaf: MeshInstance3D = model.get_node("FrontDoor")
	var bounds: AABB = global_transform.affine_inverse() * leaf.global_transform * leaf.get_aabb()
	# Place the portal just behind the panel and ahead of the solid wall.
	position += basis * Vector3(bounds.get_center().x,0,bounds.position.z-.004)
	_setup_gate(bounds.size.x,bounds.size.y,bounds.position.y)
	_light = StandardMaterial3D.new()
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.albedo_color = Color("ffdfa1")
	hinge = Node3D.new()
	# Keep the hinge under the art so the editor cutaway and streamed
	# exteriors still control visibility. Never rotate the porch trim.
	model.add_child(hinge)
	hinge.global_transform = global_transform.translated_local(Vector3(-bounds.size.x*.5,0,.065))
	leaf.reparent(hinge)
	if not outside:
		# The matching interior model already has separate glass and knob meshes.
		model.get_node("Glazing").reparent(hinge)
		model.get_node("DoorHardware").reparent(hinge)
	if outside:
		_clip = .22 # Clear clapboards and the back of the exterior casing.
		_recess(model.get_parent().get_node("HouseWalls"))


# The block collider includes the stoop. Recess only the doorway and
# leave both sides solid. The six starter houses share a BoxShape3D.
func _recess(wall: StaticBody3D) -> void:
	var center := wall.get_child(0) as CollisionShape3D
	var size: Vector3 = center.shape.size
	var front := size.z*.5
	var depth := front-wall.to_local(global_position).z+.5
	var passage := aperture.x+.34
	var wing := (size.x-passage)*.5
	center.shape = center.shape.duplicate()
	center.shape.size = Vector3(size.x,size.y,size.z-depth)
	center.position.z = -depth*.5
	for side in [-1,1]:
		var col := CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		col.shape.size = Vector3(wing,size.y,depth)
		col.position = Vector3(side*(passage+wing)*.5,0,front-depth*.5)
		wall.add_child(col)


func _setup_gate(width: float, height: float, bottom: float) -> StaticBody3D:
	aperture = Vector2(width,height)
	var frame := StaticBody3D.new()
	frame.collision_layer = 3
	add_child(frame)
	stop = CollisionShape3D.new()
	stop.shape = BoxShape3D.new()
	stop.shape.size = Vector3(WIDTH,HEIGHT,.1)
	stop.position.y = HEIGHT*.5
	frame.add_child(stop)
	screen = MeshInstance3D.new()
	screen.position.y = bottom+height*.5
	screen.mesh = QuadMesh.new()
	screen.mesh.size = Vector2(width+.012,height+.012)
	screen.layers = VIEW_LAYER
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.hide()
	add_child(screen)
	return frame


func setup(color: Color, depth: float, latch := false) -> void:
	var frame := _setup_gate(WIDTH,HEIGHT,0.)
	for side in [-1,1]:
		var x: float = side*(WIDTH*.5+.074)
		_block(self,Vector3(x,1.34,-depth*.5),Vector3(.16,HEIGHT,depth+.14),color)
		_block(self,Vector3(x,1.34,.077),Vector3(.085,HEIGHT,.03),CREAM)
		_block(self,Vector3(x,.15,.066),Vector3(.205,.3,.14),INK)
		var col := CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		col.shape.size = Vector3(.16,HEIGHT,depth+.14)
		col.position = Vector3(x,1.34,-depth*.5)
		frame.add_child(col)
	_block(self,Vector3(0,2.74,-depth*.5),Vector3(2.28,.16,depth+.2),color)
	_block(self,Vector3(0,2.79,.12),Vector3(2.34,.044,.12),BRASS)
	_block(self,Vector3(0,.035,.015),Vector3(2.22,.07,.29),INK)
	hinge = Node3D.new()
	add_child(hinge)
	hinge.position = Vector3(-WIDTH*.5,0,.014)
	_block(hinge,Vector3(.96,1.34,0),Vector3(1.92,2.68,.086),color)
	for x in [.5,1.42]:
		_block(hinge,Vector3(x,1.68,.046),Vector3(.787,1.56,.035),INK)
		_block(hinge,Vector3(x,1.68,.07),Vector3(.693,1.47,.02),GLASS)
		_block(hinge,Vector3(x,1.91,.09),Vector3(.73,.058,.035),color)
		_block(hinge,Vector3(x,.47,.045),Vector3(.771,.59,.041),INK)
		_block(hinge,Vector3(x,.47,.07),Vector3(.678,.496,.028),color.lightened(.1))
	_block(hinge,Vector3(.96,.105,.05),Vector3(1.82,.095,.045),BRASS)
	if latch:
		_lever = Node3D.new()
		hinge.add_child(_lever)
		_lever.position = Vector3(1.785,1.13,.14)
		_block(_lever,Vector3(0,0,-.035),Vector3(.12,.12,.115),BRASS)
		_block(_lever,Vector3(-.125,0,.036),Vector3(.31,.064,.068),BRASS)
		_light = StandardMaterial3D.new()
		_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_light.albedo_color = Color("ffdfa1")
	else:
		_block(hinge,Vector3(1.804,1.116,.115),Vector3(.065,.35,.09),BRASS)


# Only a narrow seam opens before the live view is ready. Cover the
# original painted facade behind it and keep the threshold solid.
func cover(lit: bool) -> void:
	screen.material_override = _light
	screen.visible = lit


func unlatch(amount: float) -> void:
	cover(amount > 0.)
	swing(amount)


func handle(amount: float) -> void:
	if _lever:
		_lever.rotation.z = .41*smoothstep(0.,.12,amount)*(1.-smoothstep(.2,.46,amount))


func swing(amount: float) -> void:
	handle(amount)
	hinge.rotation.y = -smoothstep(0.,1.,amount)*PI*.49
	stop.disabled = amount>.82


# Parallel image plane and an asymmetric frustum match the sight lines
# through the frame. Clip the original wall, including the old painted door.
func project(view: Camera3D, eye: Vector3, other: Node3D) -> bool:
	var local := to_local(eye)
	if local.z < .025 or local.z > 10.: return false
	view.global_transform = other.global_transform*Transform3D(Basis(Vector3.UP,PI),Vector3(-local.x,local.y,-local.z))
	view.set_frustum(other.aperture.y,Vector2(-local.x,other.screen.position.y-local.y),local.z+other._clip,local.z+64.)
	return true

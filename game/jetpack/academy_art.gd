extends RefCounted
## Blender visual scenes with independent collision and procedural HUD/VFX.

const WARDROBE := preload("res://game/avatars/wardrobe_mesh.gd")
const INK := Color("#20394e")
const ICE := Color("#9dfff3")
const HANGAR := preload("res://game/jetpack/art/research-hangar.glb")
const GONDOLA := preload("res://game/jetpack/art/glass-gondola.glb")
const TERMINAL := preload("res://game/jetpack/art/cable-terminal.glb")
const DOCK := preload("res://game/jetpack/art/cable-dock.glb")
const UPPER_APPROACH := preload("res://game/jetpack/art/cable-upper-approach.glb")
const SKYHILL_PERSONAL_GROUND := 8
const WALK_GUARD := 16
const PACK := preload("res://game/jetpack/art/pilot-jetpack.glb")
const PAD := preload("res://game/jetpack/art/landing-pad.glb")
const GATE := preload("res://game/jetpack/art/course-gate.glb")
const DRONE := preload("res://game/jetpack/art/survey-drone.glb")
const TREE := preload("res://game/jetpack/art/ridge-pine.glb")
const ACADEMY_RIDGE := preload("res://game/jetpack/art/academy-ridge.glb")
const FAR_RIDGE := preload("res://game/jetpack/art/far-ridge.glb")
const CRAG := preload("res://game/jetpack/art/distant-crag.glb")
const THRESHOLD := preload("res://game/jetpack/art/landing-threshold.glb")

static func model(host: Node3D, asset: PackedScene, at: Vector3) -> Node3D:
	var node := asset.instantiate() as Node3D
	host.add_child(node)
	node.position = at
	return node

static func collider(host: Node3D, at: Vector3, size: Vector3, layer := 1) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	host.add_child(body)
	body.position = at
	body.add_child(collision)

static func terrain(host: Node3D, rect: Rect2, far: bool) -> void:
	var p := rect.get_center()
	model(host, FAR_RIDGE if far else ACADEMY_RIDGE, Vector3(p.x,0,p.y))
	collider(host,Vector3(p.x,-.22,p.y), Vector3(rect.size.x,.44,rect.size.y))

static func hangar(host: Node3D, at: Vector3) -> void:
	model(host,HANGAR,at)
	collider(host,at + Vector3(0,1.50,-3.70),Vector3(8.60,3.00,.36))
	for x: float in [-4.12,4.12]:
		collider(host,at+Vector3(x,1.40,0),Vector3(.20,2.80,7.45))
	words(host,at+Vector3(0,2.72,3.94),"JETPACK ACADEMY",.013,false)

static func words(host: Node3D, at: Vector3, caption: String, pixels := .014, billboard := true) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 44
	label.outline_size = 8
	label.pixel_size = pixels
	label.modulate = Color("#fff5cb")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	host.add_child(label)
	label.position = at
	return label

static func fx_cylinder(host: Node3D, at: Vector3, radius: float, height: float, color: Color, bottom: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = color != INK
	mat.emission = color
	mat.emission_energy_multiplier = .5
	node.mesh = mesh
	node.material_override = mat
	host.add_child(node)
	node.position = at
	return node

static func span(host: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := fx_cylinder(host,(a+b)*.5,radius,a.distance_to(b),color,radius)
	mesh.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return mesh

static func marker(host: Node3D, at: Vector3, radius: float, caption: String, air := false) -> Node3D:
	var group := Node3D.new()
	host.add_child(group)
	group.position = at
	var ring := model(group,GATE,Vector3.ZERO if air else Vector3.UP*.12)
	ring.scale = Vector3(radius,.8 if air else .28,radius)
	if air: ring.rotate_x(PI*.5)
	words(group,Vector3.UP*(radius+.37 if air else .64),caption,.011)
	return group

static func pad(host: Node3D, at: Vector3, size: float) -> void:
	model(host,PAD,at).scale = Vector3(size,1,size)

static func station(host: Node3D, at: Vector3, yaw: float, caption: String, needs_foundation: bool, upper := false, walkable := false) -> Node3D:
	var stop := Node3D.new()
	host.add_child(stop)
	stop.position = at
	stop.rotation.y = yaw
	if needs_foundation:
		var shelf := model(stop,ACADEMY_RIDGE,Vector3.DOWN*1.77)
		shelf.scale = Vector3(.188,.75,.188)
		model(stop,DOCK,Vector3.ZERO)
	if upper:
		var approach := model(stop,UPPER_APPROACH,Vector3.ZERO)
		if walkable:
			_add_station_shoulders(approach)
	if walkable:
		# The apron and deck share one walking height. Guard collision is
		# separate from camera collision so free look doesn't hit invisible tops.
		for side: float in [-1,1]:
			collider(stop,Vector3(side*1.835,-.12,0),Vector3(1.17,.24,4.8))
			collider(stop,Vector3(side*2.40,.80,-1.08),Vector3(.10,1.60,6.84),WALK_GUARD)
			collider(stop,Vector3(side*1.33,.80,.505),Vector3(.10,1.60,3.67),WALK_GUARD)
			collider(stop,Vector3(side*1.865,.80,2.29),Vector3(1.17,1.60,.10),WALK_GUARD)
		collider(stop,Vector3(0,-.12,-2.885),Vector3(4.89,.24,3.39))
		collider(stop,Vector3(0,.80,-1.28),Vector3(2.76,1.60,.10),WALK_GUARD)
	model(stop,TERMINAL,Vector3.ZERO)
	words(stop,Vector3(0,3.55,.43),caption,.010)
	return stop

static func _add_station_shoulders(approach: Node3D) -> void:
	# Only the rock outside the boarding wings is new ground. Keep the
	# center channel, rail props and existing scored flight surfaces unchanged.
	for piece: MeshInstance3D in approach.find_children("*","MeshInstance3D",true,false):
		if piece.mesh == null or not String(piece.name).replace("_"," ").begins_with("Carved ridge shoulder"):
			continue
		var body := StaticBody3D.new()
		body.name = "StationShoulderGround"
		body.collision_layer = SKYHILL_PERSONAL_GROUND
		body.collision_mask = 0
		piece.add_child(body)
		var collision := CollisionShape3D.new()
		var surface := piece.mesh.create_trimesh_shape()
		surface.backface_collision = true
		collision.shape = surface
		body.add_child(collision)

static func cabin(host: Node3D, at: Vector3) -> Node3D:
	return model(host,GONDOLA,at)

static func worn_pack(figure: Node3D) -> Node3D:
	# The exported mesh has a ground-level origin. Fit its height to the
	# rig's torso-to-neck distance and keep the mesh in the torso's space.
	var bones := figure.find_children("*","Skeleton3D",true,false)
	if bones.is_empty(): return pack(figure)
	var skeleton := bones.front() as Skeleton3D
	var torso := skeleton.find_bone("torso")
	var head := skeleton.find_bone("head")
	if torso < 0 or head < 0: return pack(figure)
	var first := skeleton.get_bone_global_rest(torso)
	var neck := skeleton.get_bone_global_rest(head).origin
	var height := neck.y-first.origin.y
	# Give the twin thrusters more presence without raising the top into the head.
	var size := Vector3(1.35,1.23,1.30)*(height*1.21)
	# Fit to the shirt even if this pilot normally wears a backpack. The
	# Academy binds the Body parent, while Town binds the model directly.
	var pilot := figure if figure.has_meta("player_look") else figure.get_child(0) as Node3D
	var mesh := figure.find_child("Walker-mesh",true,false) as MeshInstance3D
	var everyday: Mesh
	if mesh != null and pilot.has_meta("player_look"):
		everyday = mesh.mesh
		WARDROBE.apply(pilot, pilot.get_meta("style", WARDROBE.ORIGINAL), false, false, true)
	var back := _torso_back(figure,skeleton,first.origin,height)
	var fit := Transform3D(Basis.IDENTITY.scaled(size),
		Vector3(first.origin.x,neck.y-height*.12-1.27*size.y,back+size.z*.175))
	var socket := BoneAttachment3D.new()
	socket.name = "JetpackTorsoSocket"
	socket.bone_idx = torso
	skeleton.add_child(socket)
	var gear := pack(socket)
	gear.transform = first.affine_inverse()*fit
	if everyday != null:
		var flying := mesh.mesh
		gear.visibility_changed.connect(func():
			mesh.mesh = flying if gear.visible else everyday
		)
	return gear

static func _torso_back(figure: Node3D, skeleton: Skeleton3D, hip: Vector3, height: float) -> float:
	# Fit against the mesh, not the hip joint. The pilots' back
	# surfaces vary by costume, and the hip itself is far inside the body.
	var skin := PackedVector3Array()
	var to_rig := skeleton.global_transform.affine_inverse()
	for part: MeshInstance3D in figure.find_children("*","MeshInstance3D",true,false):
		if part.mesh == null: continue
		var local := to_rig * part.global_transform
		for vertex in part.mesh.get_faces(): skin.append(local*vertex)
	var samples: Array[float] = []
	for band: float in [.37,.55,.72]:
		for side: float in [-.20,0.0,.20]:
			var from := Vector3(hip.x+height*side,hip.y+height*band,hip.z-1.0)
			var to := from+Vector3.BACK
			var back := INF
			for i in range(0,skin.size(),3):
				var hit: Variant = Geometry3D.segment_intersects_triangle(from,to,skin[i],skin[i+1],skin[i+2])
				if hit != null: back = minf(back,hit.z)
			if is_finite(back): samples.append(back)
	if samples.is_empty(): return hip.z-height*.72
	samples.sort()
	return samples[samples.size()/2]

static func pack(host: Node3D) -> Node3D:
	var gear := Node3D.new()
	host.add_child(gear)
	model(gear,PACK,Vector3.ZERO)
	for x: float in [-.245,.245]:
		var exhaust := fx_cylinder(gear,Vector3(x,.30,-.34),.086,.39,ICE,.013)
		exhaust.name = "Exhaust" + ("L" if x < 0 else "R")
		exhaust.hide()
	return gear

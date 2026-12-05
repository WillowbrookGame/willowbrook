extends RefCounted
const INK := Color("#20394e")
const TEAL := Color("#168c91")
const GOLD := Color("#ffd269")
const STONE := Color("#647c86")
const GRASS := Color("#759c69")
const ICE := Color("#9dfff3")

static func part(host: Node3D, mesh: Mesh, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .73
	material.emission_enabled = glow
	material.emission = color
	material.emission_energy_multiplier = .48
	node.mesh = mesh
	node.material_override = material
	host.add_child(node)
	node.position = at
	return node

static func box(host: Node3D, at: Vector3, size: Vector3, color: Color, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := part(host, mesh, at, color)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		host.add_child(body)
		body.position = at
		body.add_child(collision)
	return node

static func cylinder(host: Node3D, at: Vector3, radius: float, height: float, color: Color, bottom := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius if bottom < 0.0 else bottom
	mesh.height = height
	mesh.radial_segments = 36
	return part(host, mesh, at, color)

static func words(host: Node3D, at: Vector3, caption: String, pixels := .014) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 44
	label.outline_size = 8
	label.pixel_size = pixels
	label.modulate = Color("#fff5cb")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	host.add_child(label)
	label.position = at
	return label

static func span(host: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var mesh := cylinder(host, (a + b) * .5, radius, a.distance_to(b), color)
	mesh.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

static func marker(host: Node3D, at: Vector3, radius: float, caption: String, air := false) -> Node3D:
	var group := Node3D.new()
	host.add_child(group)
	group.position = at
	var hoop := TorusMesh.new()
	hoop.inner_radius = radius - .11
	hoop.outer_radius = radius + .11
	var ring := part(group, hoop, Vector3.ZERO if air else Vector3.UP * .10, GOLD, true)
	if air:
		ring.rotate_x(PI * .5)
	words(group, Vector3.UP * (radius + .37 if air else .64), caption, .011)
	return group

static func pad(host: Node3D, at: Vector3, size: float) -> void:
	cylinder(host, at + Vector3.UP * .015, size, .03, INK)
	cylinder(host, at + Vector3.UP * .036, size * .80, .013, TEAL)
	cylinder(host, at + Vector3.UP * .049, size * .49, .013, INK)
	cylinder(host, at + Vector3.UP * .061, size * .23, .013, GOLD)

static func station(host: Node3D, at: Vector3, caption: String) -> void:
	for x: float in [-1.69,1.69]:
		box(host, at + Vector3(x,1.48,0), Vector3(.16,3.05,.18), INK)
	box(host, at + Vector3(0,3.04,0), Vector3(3.62,.16,.18), INK)
	words(host, at + Vector3(0,3.48,0), caption, .011)

static func cabin(host: Node3D, at: Vector3) -> Node3D:
	var frame := Node3D.new()
	host.add_child(frame)
	frame.position = at
	box(frame, Vector3(0,.05,0), Vector3(2.35,.19,1.75), INK)
	box(frame, Vector3(0,2.19,0), Vector3(2.45,.19,1.80), TEAL)
	box(frame, Vector3(0,2.61,0), Vector3(.20,.85,.21), INK)
	for x: float in [-1.14, 1.14]:
		for z: float in [-.78, .78]:
			box(frame, Vector3(x,1.12,z), Vector3(.12,2.04,.11), INK)
		var glass := box(frame, Vector3(x,1.12,0), Vector3(.055,1.84,1.54), Color(.49,.91,.93,.28))
		(glass.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for z: float in [-.80,.80]:
		box(frame, Vector3(0,.22,z), Vector3(2.30,.35,.075), GOLD)
	return frame

static func pack(host: Node3D) -> Node3D:
	var gear := Node3D.new()
	host.add_child(gear)
	box(gear, Vector3(0,.94,-.30), Vector3(.41,.52,.27), INK)
	for x: float in [-.24,.24]:
		cylinder(gear, Vector3(x,.92,-.39), .13, .66, TEAL)
		cylinder(gear, Vector3(x,.62,-.39), .105, .13, INK)
		var exhaust := cylinder(gear, Vector3(x,.39,-.39), .092, .38, ICE, .025)
		exhaust.name = "Exhaust" + ("L" if x < 0 else "R")
		exhaust.hide()
	return gear

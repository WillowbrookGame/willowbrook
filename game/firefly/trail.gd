extends RefCounted
## Share the threshold between Town and the trail. Local +Z faces the approach.

const TENTS := [Vector3(-4,0,-2),Vector3(2,0,-4)]

static func camp_collision(camp: Node3D) -> void:
	for centre: Vector3 in TENTS:
		var x := centre.x
		var z := centre.z
		for side in [-1,1]:
			solid(camp,Vector3(x+side*1.28,1.27,z),Vector3(1.46,2.75,4.14))
		solid(camp,Vector3(x,1,z-2),Vector3(4,2,.2))
	solid(camp,Vector3(0,.34,2),Vector3(1.58,.68,1.58))
	for side in [-1,1]:
		solid(camp,Vector3(side*2.06,.28,2.98),Vector3(.54,.56,2.5),Vector3(0,-side*.32,0))


static func sign_at(parent: Node3D, at: Vector3, words: String, size: float) -> Label3D:
	var text := Label3D.new()
	text.text = words
	text.font_size = 58
	text.outline_size = 6
	text.outline_modulate = Color("243249")
	text.modulate = Color("fff4ba")
	text.pixel_size = size
	text.position = at
	parent.add_child(text)
	return text


static func solid(parent: Node3D, at: Vector3, size: Vector3, angle := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	body.rotation = angle
	parent.add_child(body)


static func paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint


static func gate(arch: Node3D, caption: String) -> void:
	for mesh: MeshInstance3D in arch.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = paint()
	sign_at(arch, Vector3(0,4.15,.38), caption, .0096)
	for s in [-1,1]:
		solid(arch, Vector3(s*2.36,2,0), Vector3(.49,4,.49))
	solid(arch, Vector3(0,4.2,0), Vector3(5.3,1,.59))


static func install(town: Node3D, arch: Node3D) -> void:
	gate(arch, "Firefly Woods")
	# A two-sided fingerpost at the first cross street from the plaza.
	var geo := preload("res://game/zone_geometry.gd")
	var post := Node3D.new()
	post.name = "WoodsSignpost"
	town.add_child(post)
	post.position = Vector3(6.85,0,-6.18)
	geo.box(post, "Post", Vector3(0,1.32,0), Vector3(.16,2.64,.16), Color("955531"), true)
	geo.box(post, "Board", Vector3(0,2.22,0), Vector3(3.24,.69,.17), Color("164f4d"))
	sign_at(post, Vector3(-.18,2.22,.11), "Firefly Woods", .0061)
	sign_at(post, Vector3(-.18,2.22,-.11), "Firefly Woods", .0061).rotation.y = PI
	for side in [-1,1]:
		for end in [-1,1]:
			var arrow := Node3D.new()
			post.add_child(arrow)
			arrow.position = Vector3(1.31,2.22+.08*end,.112*side)
			arrow.rotation.z = -.76*end
			geo.box(arrow,"Arrow",Vector3.ZERO,Vector3(.29,.085,.044),Color("ffce54"))

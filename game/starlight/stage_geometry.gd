extends RefCounted
## Surveyed from the stage platform GLB's scaled deck bounds.
const DECK_Y := .421455
const FRONT := -45.93382
const BACK := -52.06618
const CENTER_X := 54.0
const RAMP_START := -44.30
const PERFORMANCE_SPOT := Vector3(CENTER_X,DECK_Y+.025,-48.14)

static func install(grounds: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "StageWalkSurfaces"
	grounds.add_child(body)
	var deck := CollisionShape3D.new()
	deck.name = "SolidDeck"
	var slab := BoxShape3D.new()
	slab.size = Vector3(10.0,DECK_Y+.3,FRONT-BACK)
	deck.shape = slab
	deck.position = Vector3(CENTER_X,(DECK_Y-.3)*.5,(FRONT+BACK)*.5)
	body.add_child(deck)
	var ramp := ConvexPolygonShape3D.new()
	var vertices := PackedVector3Array()
	for side in [-1.12,1.12]:
		vertices.append(Vector3(CENTER_X+side,-.08,RAMP_START))
		vertices.append(Vector3(CENTER_X+side,-.08,FRONT))
		vertices.append(Vector3(CENTER_X+side,.025,RAMP_START))
		vertices.append(Vector3(CENTER_X+side,DECK_Y,FRONT))
	ramp.points = vertices
	var ramp_body := CollisionShape3D.new()
	ramp_body.name = "WalkOnRamp"
	ramp_body.shape = ramp
	body.add_child(ramp_body)
	var n := 4
	var length := (RAMP_START-FRONT)/n
	for i in n:
		# Stair treads sit just below the gentle collision ramp, so Town can
		# walk, skate, or approach with a controller without a jump prompt.
		var height := maxf(.022,(DECK_Y*(i+1)/n)-.024)
		_box(grounds,"StairTread%d" % i,Vector3(CENTER_X,height*.5,RAMP_START-(i+.5)*length),Vector3(2.24,height,length+.009),Color("#805741") if i%2==0 else Color("#9e6d50"))
		_box(grounds,"TreadEdge%d" % i,Vector3(CENTER_X,height-.008,RAMP_START-i*length-.022),Vector3(2.25,.026,.038),Color("#cfaa71"))
	for id in ["WestSpeaker","EastSpeaker","Microphone4"]:
		var actor := grounds.get_node_or_null(id) as Node3D
		if actor != null:
			actor.position.y = DECK_Y
			if id == "Microphone4":
				actor.position.z = PERFORMANCE_SPOT.z+.59
				# Shorten only the vertical axis; the footprint stays seated on the deck.
				actor.scale.y *= .65
	# Let the existing canopy posts and backstage wall keep their own colliders.

static func _box(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .87
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	parent.add_child(node)

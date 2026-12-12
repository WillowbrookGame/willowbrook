extends RefCounted
## The stage deck and original walk-on ramp share these Town coordinates.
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
	var microphone := grounds.get_node_or_null("Microphone4") as Node3D
	if microphone != null:
		microphone.position.y = DECK_Y
		microphone.position.z = PERFORMANCE_SPOT.z+.59
		# Preserve the existing shortened height and alignment with the singer.
		microphone.scale.y *= .65

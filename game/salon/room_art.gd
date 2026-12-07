extends "res://game/interiors/room_art.gd"

const WAITING_CHAIR_HEIGHT := 1.30
const INTERIOR := preload("res://game/salon/interior_art/salon-interior.glb")
const WORK_CHAIR := preload("res://game/salon/styling_art/salon-chair.glb")
const POT := preload("res://game/nursery/art/terracotta-pot.glb")
const FLOWERS := preload("res://game/nursery/art/red-flower.glb")

func build(_id: String, _profile: Dictionary) -> void:
	var kit := INTERIOR.instantiate() as Node3D
	var tint := StandardMaterial3D.new()
	tint.vertex_color_use_as_albedo = true
	tint.roughness = .86
	_mount(kit, "SalonShell", self, tint)
	$ExitMat.hide()
	$TownExitSign.hide()
	$WindowGlass.hide()
	# Maintain the existing wall bodies. Pale rose gives the powder room a softer finish.
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color("#edcfce")
	plaster.roughness = .94
	for wall: MeshInstance3D in [$BackWall,$LeftWall,$RightWall,$LeftFrontWall,$RightFrontWall,$DoorLintel]:
		wall.material_override = plaster
	_replace(kit,"Reception",$ReceptionDesk,tint)
	var desk_body := $ReceptionDesk/SolidBody as StaticBody3D
	var desk_collider := desk_body.get_node("BoxCollision") as CollisionShape3D
	var desk_shape := BoxShape3D.new()
	desk_shape.size = Vector3(3.16,.82,1)
	desk_body.position.y = .39
	desk_collider.shape = desk_shape
	for holder: Node3D in [$LeftStylingStation,$RightStylingStation]:
		_replace(kit,"DecoVanity",holder,tint)
	for holder: Node3D in [$LeftTrolley,$RightTrolley]:
		_replace(kit,"LinenTrolley",holder,tint)
	for holder: Node3D in [$LeftLamp,$RightLamp]:
		_replace(kit,"FloorLamp",holder,tint)
	for chair: Node3D in [$LeftWaitingChair,$RightWaitingChair]:
		_replace(kit,"WaitingSeat",chair,tint,0)
		_register_public_seat(chair,WAITING_CHAIR_HEIGHT)
	$LeftRug.hide()
	$RightRug.hide()
	$LeftStylingChair/Model.hide()
	# The playable chair is still owned by the shift. Match it on the idle side.
	var idle_chair := WORK_CHAIR.instantiate() as Node3D
	idle_chair.rotation.y = PI
	$LeftStylingChair.add_child(idle_chair)
	_add_planter($LeftPlant,-.45)
	_add_planter($RightPlant,1.18)
	_solid("SalonClosedDoor",Vector3(0,1.61,7.035),Vector3(3.0,3.22,.25))
	_solid("StylistPlatform",Vector3(0,.0755,-5.70),Vector3(1.68,.151,.82))
	_sign("BEAUTY SALON",Vector3(0,2.75,-6.687),.0062)
	_sign("H A I R   S T U D I O",Vector3(0,2.34,-6.686),.0037)
	_sign("EXIT",Vector3(0,3.13,6.793),.0039,PI)
	kit.free()
	$Stylist.position.y = .151
	conversation_actor = $Stylist
	_play_idle(conversation_actor)
	_play_idle($JobStations/StationBrushClient/Customer)

func _mount(kit: Node3D, key: String, holder: Node3D, tint: StandardMaterial3D) -> MeshInstance3D:
	var original := kit.find_child(key,true,false) as MeshInstance3D
	assert(original != null,"Salon Blender kit is missing " + key)
	var art := MeshInstance3D.new()
	art.name = key
	art.mesh = original.mesh
	art.transform = original.transform
	art.material_override = tint
	holder.add_child(art)
	return art

func _replace(kit: Node3D,key: String,holder: Node3D,tint: StandardMaterial3D, offset_y := -.020) -> void:
	holder.get_node("Model").hide()
	_mount(kit,key,holder,tint).position.y += offset_y

func _add_planter(holder: Node3D,yaw: float) -> void:
	holder.get_node("Model").hide()
	var pot := POT.instantiate() as Node3D
	pot.name = "NurseryPot"
	pot.position.y = -.02
	pot.scale = Vector3.ONE*2.24
	holder.add_child(pot)
	var flowers := FLOWERS.instantiate() as Node3D
	flowers.name = "NurseryFlowers"
	flowers.position.y = .32
	flowers.rotation.y = yaw
	flowers.scale = Vector3.ONE*2.24
	holder.add_child(flowers)

func _solid(key: String, at: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = key
	body.collision_layer = 3
	body.collision_mask = 0
	body.position = at
	var box := BoxShape3D.new()
	box.size = dimensions
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)

func _sign(words: String, at: Vector3, size: float, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 58
	label.modulate = Color("#fce2b4")
	label.outline_size = 0
	label.position = at
	label.rotation.y = yaw
	label.pixel_size = size
	add_child(label)

func _play_idle(actor: Node3D) -> void:
	var animations := actor.find_children("*","AnimationPlayer",true,false)
	if not animations.is_empty():
		var player := animations[0] as AnimationPlayer
		if player.has_animation("idle"):
			player.play("idle")

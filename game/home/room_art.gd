extends "res://game/interiors/room_art.gd"

const TANK:=preload("res://game/home/reef_tank.gd")
var aquarium: TANK
var _tank_layout: Dictionary={}

func redraw_decor(profile: Dictionary) -> void:
	aquarium=null
	_tank_layout={}
	for item: Dictionary in profile.get("furniture",[]):
		if item.get("kind")=="aquarium":
			_tank_layout=TANK.BOOK.from_wire(item.aquarium) if item.has("aquarium") else TANK.BOOK.initial(profile)
			break
	super.redraw_decor(profile)

const LAYOUTS := {
	"starter": preload("res://game/home/layout_starter.tscn"),
	"cottage": preload("res://game/home/layout_cottage.tscn"),
	"family": preload("res://game/home/layout_family.tscn"),
}

func build(_id: String, profile: Dictionary) -> void:
	var variant := String(profile.get("home", {}).get("variant", "starter"))
	var layout: PackedScene = LAYOUTS.get(variant, LAYOUTS.starter)
	var shell := layout.instantiate() as Node3D
	shell.name = "Layout"
	add_child(shell)
	decor = Node3D.new()
	decor.name = "Furniture"
	add_child(decor)
	_add_closed_door(shell,variant)
	_dress_rooms(shell)
	finish_walls(profile.get("roomWorkshop",{}).get("walls",[]))
	redraw_decor(profile)

# These are built by the same entrance recipe as the street facades.
const DOORS := {
	"starter": preload("res://game/home/exterior_art/entry-door-starter.glb"),
	"cottage": preload("res://game/home/exterior_art/entry-door-cottage.glb"),
	"family": preload("res://game/home/exterior_art/entry-door-family.glb"),
}
const SURFACE := preload("res://game/home/finishes.gdshader")
const PAPERS := ["linen","brook","orchard","honey","starglow","petal"]
var _shells: Array[Node3D] = []
var _cut_room := -1
var _moving_id := ""
var _marker: StandardMaterial3D


func _add_closed_door(shell: Node3D, variant: String) -> void:
	var entry := shell.get_node("Room1") as Node3D
	var lintel := entry.get_node("EntryLintel") as MeshInstance3D
	var lintel_size := (lintel.mesh as BoxMesh).size
	var height := lintel.position.y - lintel_size.y*.5
	# Fill the former broad opening with the same wall finish. The closed
	# door seals it, but the in-room interaction zone stays in front of it.
	var insert := box("EntryDoorWall",Vector3(lintel.position.x,height*.5,lintel.position.z),
		Vector3(lintel_size.x,height,lintel_size.z),Color.WHITE,true,1,entry)
	var asset: PackedScene = DOORS.get(variant,DOORS.starter)
	var door := asset.instantiate() as Node3D
	door.name = "ClosedFrontDoor"
	insert.add_child(door)
	door.position = Vector3(0,-height*.5-.33,.004)
	door.rotation.y = PI
	door.scale = Vector3(1.45,1.20,1.0)


func _dress_rooms(shell: Node3D) -> void:
	for part in shell.get_children():
		if not str(part.name).begins_with("Room") or not part.has_node("Floor"): continue
		_shells.append(part)
		for part_mesh in part.get_children():
			if not part_mesh is MeshInstance3D: continue
			var surface := ShaderMaterial.new()
			surface.shader = SURFACE
			surface.set_shader_parameter("kind",1 if part_mesh.name=="Floor" else 2 if part_mesh.name=="Window" else 0)
			surface.set_shader_parameter("center",part_mesh.position)
			part_mesh.material_override = surface
			if part_mesh.name=="Window":
				# Recess the mullions in the 1cm reveal outside the placement limit.
				part_mesh.position.z = -4.907
				part_mesh.scale.z = .05


func finish_walls(walls: Array) -> void:
	for index in _shells.size():
		var own := maxi(0,PAPERS.find(walls[index])) if index < walls.size() else 0
		var adjacent := maxi(0,PAPERS.find(walls[index+1])) if index+1 < walls.size() else 0
		for part in _shells[index].get_children():
			if not part is MeshInstance3D: continue
			var surface := part.material_override as ShaderMaterial
			surface.set_shader_parameter("paper",own)
			surface.set_shader_parameter("other_paper",adjacent if str(part.name).begins_with("Partition") else own)


func cutaway(index: int, angle: float) -> void:
	_cut_room = index
	get_node("Layout/ExitMat").visible = index<=0
	for i in _shells.size():
		for part in _shells[i].get_children():
			if not part is MeshInstance3D: continue
			var show_part := i == index
			var label := str(part.name)
			if label.begins_with("Partition"):
				show_part = (i==index and sin(angle)<-.05) or (i+1==index and sin(angle)>.05)
			elif label=="LeftWall": show_part = show_part and sin(angle)>.05
			elif label=="RightWall": show_part = show_part and sin(angle)<-.05
			elif label=="Window" or label=="BackWall": show_part = show_part and cos(angle)>.05
			elif label.begins_with("Entry") or label=="FrontWall": show_part = show_part and cos(angle)<-.05
			part.visible = index<0 or show_part
	selection(_moving_id)


func selection(id: String) -> void:
	_moving_id = id
	for holder: Node3D in decor.get_children():
		holder.visible = _cut_room<0 or (roundi(holder.position.x/12.0)==_cut_room and (id.is_empty() or holder.get_meta("furniture_id","")!=id))


func piece(file: String, at: Vector3, desired: Vector3, yaw := 0.0, solid := false, target: Node3D = null) -> Node3D:
	if file=="aquarium":
		var stand:=Node3D.new()
		(target if target else self).add_child(stand)
		stand.position=at
		stand.rotation.y=yaw
		var tank:=TANK.new()
		stand.add_child(tank)
		tank.scale=Vector3.ONE*.72
		tank.arrange(_tank_layout if not _tank_layout.is_empty() else TANK.BOOK.initial({}))
		if solid:
			aquarium=tank
			body_box(stand,Vector3.UP*desired.y*.5,desired,3)
		return stand
	if file!="wardrobe": return super.piece(file,at,desired,yaw,solid,target)
	var cabinet := Node3D.new()
	cabinet.name = "WillowWardrobe"
	(target if target else self).add_child(cabinet)
	cabinet.position = at
	cabinet.rotation.y = yaw
	var walnut := Color("784a37")
	var oak := Color("b36f42")
	var enamel := Color("34847c")
	var brass := Color("ffcd67")
	box("Carcass",Vector3(0,1.19,-.045),Vector3(1.68,1.99,.76),walnut,false,1,cabinet)
	box("Crown",Vector3(0,2.25,0),Vector3(1.80,.13,.9),oak,false,1,cabinet)
	box("CrownBead",Vector3(0,2.33,0),Vector3(1.69,.04,.79),walnut,false,1,cabinet)
	box("Plinth",Vector3(0,.20,0),Vector3(1.78,.13,.88),oak,false,1,cabinet)
	for side in [-1,1]:
		for end in [-1,1]:
			box("Foot",Vector3(.72*side,.075,.31*end),Vector3(.14,.15,.15),walnut,false,1,cabinet)
		box("Frame",Vector3(.397*side,1.22,.36),Vector3(.769,1.82,.072),oak,false,1,cabinet)
		box("Inset",Vector3(.397*side,1.22,.398),Vector3(.63,1.67,.014),enamel,false,1,cabinet)
		box("Handle",Vector3(.133*side,1.18,.425),Vector3(.066,.19,.05),brass,false,1,cabinet)
		var crest := box("Diamond",Vector3(.397*side,1.65,.414),Vector3(.214,.214,.016),brass,false,1,cabinet)
		crest.rotation.z = PI*.25
		box("Rail",Vector3(.397*side,.69,.41),Vector3(.63,.06,.024),oak,false,1,cabinet)
	if solid: body_box(cabinet,Vector3.UP*desired.y*.5,desired,3)
	return cabinet


func show_placement_ghost(item: Dictionary, valid: bool) -> void:
	# Keep the actual colors and silhouette. The luminous frame and chevron
	# show the footprint and which way the front will face after rotation.
	var rebuilding: bool = not is_instance_valid(placement_ghost) or _ghost_kind!=item.kind
	if rebuilding:
		if is_instance_valid(placement_ghost):
			placement_ghost.hide()
			placement_ghost.queue_free()
		var def: Dictionary = DATA.data.furnitureCatalog[item.kind]
		_ghost_kind = item.kind
		placement_ghost = piece(def.file,Vector3.ZERO,Vector3(def.width,furniture_height(item.kind),def.depth))
		placement_ghost.name = "PlacementGhost"
		_marker = StandardMaterial3D.new()
		_marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var w := float(def.width)
		var d := float(def.depth)
		for side in [-1,1]:
			for edge: MeshInstance3D in [
				box("Rim",Vector3(side*w*.5,.04,0),Vector3(.055,.038,d),Color.WHITE,false,1,placement_ghost),
				box("Rim",Vector3(0,.04,side*d*.5),Vector3(w,.038,.055),Color.WHITE,false,1,placement_ghost)
			]:
				edge.material_override = _marker
			var arrow := box("Facing",Vector3(side*.095,.042,d*.5+.17),Vector3(.28,.04,.061),Color.WHITE,false,1,placement_ghost)
			arrow.rotation.y = side*.72
			arrow.material_override = _marker
	_marker.albedo_color = Color("74ffd1") if valid else Color("ff615b")
	placement_ghost.position = Vector3(item.room*12.0+item.x,float(item.get("y",0.0))+.005,item.z)
	placement_ghost.rotation.y = int(item.rotation)*PI*.5
	placement_ghost.show()

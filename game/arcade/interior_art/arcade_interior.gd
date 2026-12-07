extends RefCounted
## Visual additions are independent of the cabinet interaction markers and gameplay.
const ART := preload("res://game/arcade/interior_art/arcade-interior.glb")
const SKINS := {"memory":"Memory","road-hop":"Crossing","maze-chase":"Blast","brick-breaker":"Breakout","survivors":"Survivors"}
const COLORS := {"memory":"#89f6ea","road-hop":"#ff9ac8","maze-chase":"#cfafff","brick-breaker":"#ffe28f","survivors":"#a0ebaa"}

static func dress(layout: Node3D) -> void:
	var kit := ART.instantiate() as Node3D
	var matte := StandardMaterial3D.new()
	matte.vertex_color_use_as_albedo = true
	matte.roughness = .92
	var neon := matte.duplicate() as StandardMaterial3D
	neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color("#46435e")
	wall.roughness = .95
	for wall_name in ["BackWall","LeftWall","RightWall","LeftFrontWall","RightFrontWall","DoorHeader"]:
		layout.get_node(wall_name).material_override = wall
	layout.get_node("Floor").material_override = wall
	layout.get_node("Window").hide()
	layout.get_node("ExitLimit").hide()
	layout.get_node("ExitMarker").hide()
	var shell := Node3D.new()
	shell.name = "ArcadeInterior"
	layout.add_child(shell)
	_attach(kit,"ArcadeShell",shell,matte)
	_attach(kit,"ConfettiCarpet",shell,matte)
	_attach(kit,"NeonInlays",shell,neon)
	_label(shell,"HOOPS '88",Vector3(-6,3.14,-6.868),.0067,Color("#ffdf96"))
	_label(shell,"PUZZLES",Vector3(-2,3.14,-6.868),.0059,Color("#89f6ea"))
	_label(shell,"CROSSING",Vector3(2,3.14,-6.868),.0059,Color("#ff9ac8"))
	_label(shell,"SPACE",Vector3(6,3.14,-6.868),.0064,Color("#cfafff"))
	_label(shell,"EXIT",Vector3(0,3.388,6.883),.0071,Color("#aef6ec"),PI)
	for cabinet: Node3D in layout.get_node("Cabinets").get_children():
		var id := str(cabinet.get_meta("cabinet_id"))
		var caption := cabinet.get_node("Caption") as Label3D
		if SKINS.has(id):
			cabinet.get_node("Model").hide()
			_attach(kit,"CabinetCase",cabinet,matte)
			_attach(kit,SKINS[id],cabinet,neon)
			caption.position = Vector3(0,2.253,.612)
			caption.pixel_size = .00186
			caption.font_size = 66
			caption.modulate = Color(COLORS[id])
	kit.free()

static func _attach(kit: Node3D, key: String, parent: Node3D, style: StandardMaterial3D) -> void:
	var part := kit.find_child(key,true,false) as MeshInstance3D
	assert(part != null,"Arcade Blender kit is missing "+key)
	var model := MeshInstance3D.new()
	model.name = key
	model.mesh = part.mesh
	model.transform = part.transform
	model.material_override = style
	parent.add_child(model)

static func _label(parent: Node3D, words: String, at: Vector3, size: float, tint: Color, yaw := 0.0) -> void:
	var tag := Label3D.new()
	tag.text = words
	tag.font_size = 64
	tag.pixel_size = size
	tag.position = at
	tag.rotation.y = yaw
	tag.modulate = tint
	tag.outline_size = 0
	parent.add_child(tag)

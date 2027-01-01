extends RefCounted
## Art for the playable skate park. Keep the editor layout, skate paths and
## shared town assets untouched. Only override materials on local instances.
const WAYFINDER := preload("wayfinder.glb")
const GATE_ART := preload("skate_gate_art.gd")
const SHOP := preload("board-shop.glb")
const SHADE := preload("grandstand.glb")
const PLANTER := preload("flower-box.glb")
const MEADOW := preload("meadow.glb")
const FRAME := preload("mural-frame.glb")
const TRIM := preload("pipe-trim.glb")
const TOWER := preload("water-tower.glb")
const HILLS := preload("foothills.glb")
const GROVE := preload("grove.glb")
const CLOUDS := preload("cloudbank.glb")
const MURAL := preload("brook.svg")
const SUN := preload("daybreak.svg")
const SURFACE_SHADER := preload("plaza.gdshader")
enum Surface { PLAZA, RAMP, BASIN }
const INK := Color("#193952")
const ORANGE := Color("#fc772b")
const TEAL := Color("#087575")

enum Step { SCENERY, GATE, PAVING, OBSTACLES, FURNITURE, SIGNS }

static func apply(park: Node3D, linked := false) -> void:
	for step in Step.size():
		apply_step(park,linked,step)

static func apply_step(park: Node3D, linked: bool, step: int) -> void:
	var layout := park.get_node("SkateParkLayout")
	match step:
		Step.SCENERY: _scenery(layout,linked)
		Step.GATE: _gate(layout.get_node("Arrival"),linked)
		Step.PAVING: _paving(layout)
		Step.OBSTACLES: _obstacles(layout)
		Step.FURNITURE: _furniture(layout)
		Step.SIGNS: _signs(layout,linked)

static func _furniture(layout: Node) -> void:
	_place(layout.get_node("Spectators"), SHADE, Vector3(19.5,0,20.2)).scale.y = .9
	for id in ["PlanterFront","PlanterBack"]:
		var box := layout.get_node("Landscape/"+id)
		box.get_node("Mesh").hide()
		_place(box, PLANTER, Vector3(0,-.27,0))
	for i in range(1,7):
		layout.get_node("Landscape/Shrub%d" % i).hide()

static func _signs(layout: Node, linked: bool) -> void:
	for id: String in ["Warmup", "StreetLines", "HalfPipeCourt", "PoolCourt"]:
		var zone := layout.get_node(id)
		var pool := id == "PoolCourt"
		var label: Label3D = zone.get_node("PoolSignText" if pool else "WayfinderText")
		var face: Node3D = zone.get_node("PoolSignBoard" if pool else "WayfinderFace")
		var post: MeshInstance3D = zone.get_node("PoolSignPost/Mesh" if pool else "WayfinderPost/Mesh")
		# Finish the visible post inside the sleeve, below the lettering.
		# The original StaticBody and its collision shape stay in place.
		var height := post.get_aabb().size.y
		var cut := post.global_position.y + height * .5 - (face.global_position.y - .31)
		post.scale.y = (height - cut) / height
		post.position.y -= cut * .5
		face.get_node("Mesh").hide()
		_wayfinder(face,Vector3.ZERO,label,linked)

	# West Street was a free-floating billboard. Seat its sleeve on the top rail.
	var west: Label3D = layout.get_node("StreetAnnex/AnnexSign")
	var rail: MeshInstance3D = layout.get_node("StreetAnnex/Boundary/South/Rail2")
	var mount := Vector3(rail.to_local(west.global_position).x,rail.get_aabb().end.y + .365,0)
	_wayfinder(rail,mount,west,linked)

static func _wayfinder(parent: Node3D, at: Vector3, original: Label3D, linked: bool) -> void:
	original.hide()
	var plaque := _place(parent,WAYFINDER,at)
	plaque.name = "Wayfinder"
	# Fit the whole caption between the sun and rivets on each face.
	var font_size := 96
	var width := ThemeDB.fallback_font.get_string_size(original.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	for side in [-1,1]:
		var yaw := PI if side < 0 else 0.
		_panel(plaque,SUN,Vector3(-.92*side,0,.078*side),Vector2(.428,.428),linked,yaw)
		var caption := Label3D.new()
		caption.name = "Front" if side > 0 else "Back"
		caption.text = original.text
		caption.font_size = font_size
		caption.pixel_size = minf(.0036,1.64 / width)
		caption.modulate = Color("#fff3d3")
		caption.outline_modulate = caption.modulate
		caption.outline_size = 3
		caption.double_sided = false
		caption.position = Vector3(.21*side,0,.078*side)
		caption.rotation.y = yaw
		plaque.add_child(caption)

static func _place(parent: Node, scene: PackedScene, at: Vector3, yaw := 0.0) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = at
	prop.rotation.y = yaw
	parent.add_child(prop)
	return prop

static func _mat(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = .9
	return result

static func _panel(parent: Node, art: Texture2D, at: Vector3, size: Vector2, linked: bool, yaw := 0.0) -> void:
	var panel := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	var mat := _mat(Color.WHITE)
	mat.albedo_texture = art
	# Match Town's existing opaque and alpha materials on the mainland.
	# Unique anisotropic variants are freed with the last panel on retirement.
	if not linked:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if art != MURAL:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	panel.mesh = quad
	panel.position = at
	panel.rotation.y = yaw
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(panel)

static func _gate(arrival: Node3D, linked: bool) -> void:
	for path in ["GatePost1/Mesh","GatePost2/Mesh","SignFace/Mesh","OverheadBeam/Mesh","ParkSign"]:
		arrival.get_node(path).hide()
	GATE_ART.install(arrival, arrival.get_node("GateInteraction").position - Vector3.UP * .04, 0.0, Vector3.ONE, "BIRCH CROSSING" if linked else "BACK TO TOWN", linked)
	var bench := arrival.get_node("WorkbenchProp")
	for path in ["Top","LeftLeg","RightLeg"]:
		bench.get_node(path).hide()
	var shop := _place(bench,SHOP,Vector3.ZERO)
	for s in [-1,1]:
		_panel(shop,SUN,Vector3(0,.51,s*.456),Vector2(.44,.44),linked,PI if s == -1 else 0.)
		var title := Label3D.new()
		title.text = "BOARD SHOP"
		title.font_size = 60
		title.outline_size = 0
		title.pixel_size = .0031
		title.modulate = Color("#fff2cd")
		title.double_sided = false
		title.position = Vector3(0,2.437,s*.789)
		title.rotation.y = PI if s == -1 else 0.
		shop.add_child(title)

static func _scenery(layout: Node, linked: bool) -> void:
	var land := layout.get_node("Landscape")
	for s in [-1,1]:
		_place(land,MEADOW,Vector3(s*7.1,0,21.3),PI if s<0 else 0.)
		_place(land,MEADOW,Vector3(s*7.5,0,24.4))
		for x in [-22,-13,12,23,36,50]:
			_place(land,MEADOW,Vector3(x,0,s*23.8))
	# Bring the maple canopy above the fabric roof, retaining its trunk.
	land.get_node("Tree13").scale = Vector3(5.45,9.45,5.7)
	var grass := _mat(Color("#78ab52"))
	for tile in ["ParkSurface","PoolNorthLawn","PoolSouthLawn","PoolEastLawn"]:
		layout.get_node("Ground/"+tile+"/Mesh").material_override = grass
	for tile in ["BackdropGrass","EastBackdropGrass","NorthBackdropGrass","SouthBackdropGrass"]:
		if linked: land.get_node(tile).free()
		else: land.get_node(tile).material_override = grass
	for item in ([] if linked else [HILLS,CLOUDS]):
		var distant := _place(land,item,Vector3.ZERO)
		for mesh: MeshInstance3D in distant.find_children("*","MeshInstance3D",true,false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if item == CLOUDS:
				var white := _mat(Color("#fffaf2"))
				white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mesh.material_override = white
	if not linked: _place(land,TOWER,Vector3(11,0,-42))
	for s in [-1,1]:
		for i in range(-3,4):
			if s == 1 and i == 0: continue
			var trees := _place(land,GROVE,Vector3(i*20,0,s*(26.8+abs(i)%3)),PI if s == 1 else 0.)
			trees.scale.y = .76 + .11*posmod(i*s,4)
		if linked and s == -1: continue
		for i in range(-1,2):
			_place(land,GROVE,Vector3(s*65.,0,i*20.),-s*PI/2)
	# Fence art is kept outside the rideable area.
	_mural(land,Vector3(0,2.5,-25.5),0.,linked)
	_mural(land,Vector3(-60.1,2.5,3 if linked else -7),PI/2,linked)
	_mural(land,Vector3(62.6,2.5,4),-PI/2,linked)

static func _mural(land: Node, at: Vector3, yaw: float, linked: bool) -> void:
	var frame := _place(land,FRAME,at,yaw)
	_panel(frame,MURAL,Vector3.ZERO,Vector2(12.04,4.83),linked)
	if linked: _panel(frame,MURAL,Vector3(0,0,-.265),Vector2(12.04,4.83),linked,PI)

# Keep one program for the three painted surfaces. WebGL links multiple
# lighting and depth variants of every distinct shader on the first draw.
static func _surface(kind: Surface) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("surface", kind)
	mat.set_shader_parameter("badge", SUN)
	mat.set_shader_parameter("scene", MURAL)
	return mat

static func _court(mesh: MeshInstance3D, zone: int, base: String, paint: String) -> void:
	var mat := _surface(Surface.PLAZA)
	mat.set_shader_parameter("zone",zone)
	mat.set_shader_parameter("base",Color(base))
	mat.set_shader_parameter("paint",Color(paint))
	var span := mesh.get_aabb().size
	mat.set_shader_parameter("half_span",Vector2(span.x,span.z)*.5)
	mesh.set_surface_override_material(0,mat)

static func _paving(layout: Node) -> void:
	for id in ["Warmup/Guide","StreetLines/StreetDash","HalfPipeCourt/BlueEdge"]:
		for old in layout.get_node(id.get_slice("/",0)).get_children():
			if str(old.name).begins_with(id.get_slice("/",1)): old.hide()
	var plaza: MeshInstance3D = layout.get_node("Ground/MainSlab/Mesh")
	var path: MeshInstance3D = layout.get_node("Ground/EntrancePath/Mesh")
	# These boxes share the same top height and originally overlap by 3 m.
	# Trim only the visible path to the edge of the slab. Keep the far end
	# and both collision shapes fixed so there is no step at the gate.
	var join_z := path.to_local(plaza.to_global(plaza.get_aabb().end)).z
	var overlap := join_z - path.get_aabb().position.z
	if overlap > 0.0 and overlap < path.get_aabb().size.z:
		var paving := path.mesh.duplicate() as BoxMesh
		paving.size.z -= overlap
		path.mesh = paving
		path.position.z += overlap * .5
	_court(plaza,0,"#c7bca7","#c7bca7")
	_court(layout.get_node("Warmup/WarmupPaving"),1,"#60b2a1","#168788")
	_court(layout.get_node("StreetLines/StreetPaving"),2,"#bd8770","#ad503e")
	_court(layout.get_node("HalfPipeCourt/HalfPipePaving"),3,"#6297af","#305c79")
	_court(layout.get_node("Spectators/SpectatorPaving"),4,"#c18a56","#a17248")
	_court(layout.get_node("StreetAnnex/Pavement/Mesh"),5,"#a8b7b0","#5a908a")
	_court(path,6,"#c7bca7","#214357")
	var pool := layout.get_node("PoolCourt/DrainedPool")
	var deck: MeshInstance3D = pool.get_node("Deck/Mesh")
	_court(deck,0,"#c6ad86","#c6ad86")
	deck.set_surface_override_material(1,_mat(Color("#fff1cd")))
	pool.get_node("Basin/Mesh").material_override = _surface(Surface.BASIN)

static func _wood(kind: String, edge: Color) -> ShaderMaterial:
	var mat := _surface(Surface.RAMP)
	mat.set_shader_parameter("edge",edge)
	if kind != "": mat.set_shader_parameter(kind,true)
	return mat

static func _obstacles(layout: Node) -> void:
	var pipe := _wood("pipe",Color("#f45b38"))
	for id in ["NorthTransition","SouthTransition"]:
		var wall := layout.get_node("HalfPipeCourt/"+id)
		_place(wall,TRIM,Vector3.ZERO)
		_finish(wall,pipe)
	layout.get_node("HalfPipeCourt/HalfPipeFlat/Mesh").material_override = _wood("flat_bottom",Color("#f45b38"))
	_finish(layout.get_node("Warmup/PracticeRamp"),_wood("bank",TEAL))
	_finish(layout.get_node("StreetLines/StreetRamp"),_wood("bank",ORANGE))
	var rails := _wood("",ORANGE)
	_finish(layout.get_node("StreetLines/StreetRail"),rails)
	_finish(layout.get_node("StreetLines/StreetLedgeRail"),rails)
	for obstacle in layout.get_node("StreetAnnex/Obstacles").get_children():
		if obstacle.name not in [&"Pallet",&"LowPlank"]: _finish(obstacle,rails)
	layout.get_node("StreetLines/ConcreteLedge/Mesh").material_override = _mat(TEAL)

static func _finish(obstacle: Node, mat: Material) -> void:
	for mesh: MeshInstance3D in obstacle.get_node("Art").find_children("*","MeshInstance3D",true,false):
		mesh.material_override = mat

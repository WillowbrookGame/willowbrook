extends RefCounted
## The .blend source is built by art/tiny/bake.py. Import just one library.
## Draw repeated forms with one instanced surface per type and depth band.
const LIBRARY := preload("craft.glb")
const SILK := preload("satin.gdshader")
const PLANTS := ["Blades","Woodruff","Daisy","Aster","Marigold"]
var shapes := {}
var batches := {}
var glaze := ShaderMaterial.new()
var breeze: ShaderMaterial
var enamel: ShaderMaterial
var shadows: Array[Transform3D]=[]
var palette := PackedColorArray()
var host: Node3D
var halo: ShaderMaterial
var glows: Array[Transform3D]=[]
var hues := PackedColorArray()

func glow(at: Vector3,size: float,c: Color) -> void:
	glows.append(Transform3D(Basis.from_scale(Vector3.ONE*size),at))
	hues.append(c)

func setup(stage: Node3D,room: int,fog: Color) -> void:
	host=stage
	var library := LIBRARY.instantiate()
	for part: MeshInstance3D in library.get_children(): shapes[str(part.name)]=part.mesh
	library.free()
	glaze.shader=SILK
	glaze.set_shader_parameter("mist",fog)
	glaze.set_shader_parameter("garden",room in [0,5])
	glaze.set_shader_parameter("cave",room in [1,4])
	breeze=glaze.duplicate()
	breeze.set_shader_parameter("sways",true)
	enamel=glaze.duplicate()
	enamel.set_shader_parameter("moving",true)

func set_piece(key: String,p: Vector3,s:=1.,yaw:=0.) -> void:
	# Visibility distance is measured to the batch center. A tuft at the exit
	# must never pull the spawn batch out of the tablet's view range.
	var band := floori((11.-p.z)/18.) if key in PLANTS else 0
	var group := key+"_"+str(band)
	if not batches.has(group):
		batches[group]={"key":key,"forms":[]}
	batches[group].forms.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*s),p))

func soft(p: Vector3,w: float,d: float,strength:=.4,tilt:=.0) -> void:
	var b := Basis(Vector3.UP,tilt)*Basis.from_scale(Vector3(w,1.,d))
	shadows.append(Transform3D(b,p+Vector3.UP*.027))
	palette.append(Color(1,1,1,strength))

func actor(parent: Node3D,key: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh=shapes[key]
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rig := ["","Dot","Pip","Skipper","Worker","Nocturne"].find(key)
	if rig>0:
		var skin: ShaderMaterial=enamel.duplicate()
		skin.set_shader_parameter("bug",rig)
		piece.material_override=skin
	else: piece.material_override=enamel
	parent.add_child(piece)
	return piece

func _batch(geometry: Mesh,forms: Array,mat: Material,limit: float,colors:=PackedColorArray()) -> void:
	var batch := MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=not colors.is_empty()
	batch.mesh=geometry
	batch.instance_count=forms.size()
	for i in forms.size():
		batch.set_instance_transform(i,forms[i])
		if batch.use_colors: batch.set_instance_color(i,colors[i])
	var model := MultiMeshInstance3D.new()
	model.multimesh=batch
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.material_override=mat
	model.visibility_range_end=limit
	host.add_child(model)

func finish(lite: bool) -> void:
	for group in batches.values():
		var vegetation: bool=group.key in PLANTS
		var limit := 0.
		if vegetation: limit=47. if lite else 55.
		if group.key=="Woodruff": limit=36. if lite else 41.
		_batch(shapes[group.key],group.forms,breeze if vegetation else glaze,limit)
	if glows.size():
		halo=ShaderMaterial.new()
		halo.shader=preload("glow.gdshader")
		var plane := QuadMesh.new()
		plane.size=Vector2(2,2)
		_batch(plane,glows,halo,0.,hues)
	if shadows.size():
		var shade := ShaderMaterial.new()
		shade.shader=preload("shade.gdshader")
		_batch(PlaneMesh.new(),shadows,shade,0.,palette)
	batches.clear()
	shadows.clear()
	palette.clear()

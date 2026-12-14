extends Node3D
## Shared materials and hinged stained glass. Only the exterior is loaded in Town.
const TRAIL=preload("res://game/firefly/trail.gd")
const ROOFS=preload("res://game/inventory/roof_surfaces.gd")
const SHADER=preload("glasshouse.gdshader")
const PLOT=Vector3(61.7,0,-3.14)
const DOOR=Vector3(61.7,0,-5.92)
const RETURN_AT=Vector3(61.7,.15,-7.39)
var art: Node3D
var mobile := Node3D.new()
var dial: Node3D
var time := 0.
var flourish := 0.


static func plaque(parent: Node3D, at: Vector3, words: String, width: float, angle := 0., max_size := .0061) -> Label3D:
	var title := TRAIL.sign_at(parent,at,words,max_size)
	title.font_size=72
	title.outline_size=9
	title.rotation.y=angle
	title.modulate=Color("fff1b0")
	fit(title,words,width,max_size)
	return title


static func fit(label: Label3D, words: String, width: float, max_size := .0061) -> void:
	var font := ThemeDB.fallback_font
	var size := font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
	label.pixel_size=minf(max_size,width/maxf(size.x,1.))
	label.text=words


func build(street: bool) -> void:
	art=(load("res://game/firefly/bugs/moonwater.glb") if street else load("res://game/firefly/bugs/atrium.glb")).instantiate()
	_finish_meshes(street)
	if street:
		_build_front()
	else:
		mobile.position=Vector3(0,5.45,0)
		mobile.scale=Vector3.ONE*2.24


func build_gate() -> Label3D:
	name="GardenGate"
	art=load("res://game/firefly/bugs/garden_gate.glb").instantiate()
	_finish_meshes(false)
	mobile.position=Vector3(0,4.43,.447)
	mobile.scale=Vector3.ONE*1.08
	plaque(self,Vector3(0,3.452,.44),"Lobby",2.32,0.,.007)
	TRAIL.solid(self,Vector3(0,2.08,.1),Vector3(3.79,4.16,.51))
	return plaque(self,Vector3(0,2.899,.44),"",2.4,0.,.004)


func _finish_meshes(street: bool) -> void:
	add_child(art)
	add_child(mobile)
	for part: MeshInstance3D in art.get_children():
		var mat := ShaderMaterial.new()
		mat.shader=SHADER
		var skin := 0 if street else 1
		match str(part.name):
			"Enamel": skin=2
			"Gilding": skin=3
			"Spring": skin=4
			"Petalwork": skin=5
			"Orrery":
				skin=2
				dial=part
				dial.position.y=5.44
			"Brooch","WingL","WingR":
				part.reparent(mobile,false)
				skin=6
		mat.set_shader_parameter("finish",skin)
		part.material_override=mat
		if not street or skin!=0: part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_front() -> void:
	name="MoonwaterMuseum"
	position=PLOT
	rotation.y=PI
	mobile.position=Vector3(0,4.42,2.82)
	mobile.scale=Vector3.ONE*1.47
	plaque(self,Vector3(0,3.285,2.576),"Bug Museum",3.77,0.,.0077)
	TRAIL.solid(self,Vector3(0,1.97,0),Vector3(8.12,3.94,4.45))
	for side in [-1,1]:
		TRAIL.solid(self,Vector3(2.73*side,.64,2.534),Vector3(2.25,1.35,.794))
	ROOFS.add(self,art)


func flutter(target: Node3D, phase: float, amplitude: float) -> void:
	var angle := (.51+.49*sin(phase))*amplitude
	target.get_node("WingL").rotation.y=angle
	target.get_node("WingR").rotation.y=-angle


func _process(dt: float) -> void:
	if not is_visible_in_tree() or not art:return
	time+=dt
	flourish=move_toward(flourish,0.,dt*.46)
	if not dial:
		flutter(mobile,time*1.69,.21)
		return
	dial.rotation.y=time*.243
	dial.rotation.z=.21*sin(time*.41)
	mobile.position.y=5.344+.219*sin(time*1.61)+flourish*.63
	mobile.rotation.y=.54*sin(time*.67)+.24*sin(time*1.18)
	mobile.rotation.z=.057*sin(time*2.)
	flutter(mobile,time*2.47,.62+flourish*.42)
	for wing in mobile.get_children(): wing.material_override.set_shader_parameter("pulse",flourish)

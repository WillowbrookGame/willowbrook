extends Node3D
## Only the current sky, its transition and the adjacent legs are resident.
const Paint := preload("res://game/snowbell/shapes.gd")
const Panorama := preload("res://game/balloon_climb/panorama.gd")
const GALLERY := "res://game/balloon_climb/art/wonders_%02d.glb"
# Vertical offset and scale of each miniature, relative to the sight line.
const COMPOSITION := [
	[1.0,1.02,-2.4,1.08], [-2.4,1.12,1.0,.87], [1.4,.84,-.6,1.14],
	[.8,.92,.5,1.08], [.2,1.06,-.6,.91], [.8,1.07,-3.6,1.1],
	[.7,1.12,-.5,1.0], [.4,1.03,-1.6,.96], [-3.6,.99,.5,1.0],
	[-3.2,1.1,1.0,1.1], [1.65,1.05,.6,.88], [-.8,1.06,1.7,.9],
	[-1.1,.92,.8,.9], [-.3,.84,1.5,.96], [-1.2,.88,1.3,.94]]
const MIST := ["acdcff","accfff","a4ccfe","95ecf5","ffa1b3","84cdff","ffb079","659efc","6c55ad","ea7d91","67ded5","fbaccd","99abff","ffc47d","8eeafa"]
var lite := false
var current := -1
var actors: Array[Node3D] = []
var paint := ShaderMaterial.new()
var fins: ShaderMaterial
var silk: ShaderMaterial
var fire: ShaderMaterial
var dome := ShaderMaterial.new()
var here: Texture2D
var next_sky: Panorama
var blend := 1.0
var time := 0.0

func setup(low: bool) -> void:
	lite = low
	# glTF stores linear vertex colors. Convert once per vertex on GLES and
	# soften distant silhouettes with the same haze as the painted horizon.
	var glaze := preload("res://game/balloon_climb/pigment.gdshader")
	paint.shader = glaze
	fins = paint.duplicate()
	fins.set_shader_parameter("movement",1)
	silk = paint.duplicate()
	silk.set_shader_parameter("movement",2)
	fire = paint.duplicate()
	fire.set_shader_parameter("movement",3)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D previous : source_color, filter_linear, repeat_enable;
uniform sampler2D horizon : source_color, filter_linear, repeat_enable;
uniform float amount = 1.0;
void vertex() {
	// A translation-free view keeps the sky at infinity even on a long fall.
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
}
void fragment(){
	vec3 sky = texture(horizon, UV).rgb;
	if (amount < 1.0) { sky = mix(texture(previous, UV).rgb, sky, amount); }
	ALBEDO = sky;
}"""
	dome.shader = shader
	dome.render_priority = 120
	var points := PackedVector3Array()
	var coords := PackedVector2Array()
	var triangles := PackedInt32Array()
	for j in 33:
		var t := float(j)/32.0
		var h := (.5-t)*PI*(.65+1.4*(t-.5)*(t-.5))
		for i in 65:
			var u := float(i)/64.0
			var a := TAU*(u-.5)*(.43+2.28*(u-.5)*(u-.5))
			points.append(Vector3(sin(a)*cos(h),sin(h),-cos(a)*cos(h))*194)
			coords.append(Vector2(u,t))
			if i*j>0:
				var k := j*65+i
				triangles.append_array(PackedInt32Array([k-66,k-65,k,k,k-1,k-66]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = coords
	data[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var shell := MeshInstance3D.new()
	shell.name = "PaintedHorizon"
	shell.mesh = mesh
	shell.material_override = dome
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)

func region(index: int) -> void:
	# Prune with the chunk, including on retries and direct checkpoint starts.
	actors = actors.filter(func(a): return is_instance_valid(a) and a.is_inside_tree())
	if index==current: return
	var animate := current>=0 and absi(current-index)==1
	current = index
	for mat in [paint,fins,silk,fire]: mat.set_shader_parameter("mist",Color(MIST[index]))
	if next_sky==null or next_sky.index!=index: next_sky = Panorama.new(index)
	var incoming := next_sky.finish()
	dome.set_shader_parameter("previous",here if animate else incoming)
	here = incoming
	next_sky = null
	dome.set_shader_parameter("horizon",here)
	blend = 0.0 if animate else 1.0
	dome.set_shader_parameter("amount",blend)

func warm(index: int) -> void:
	if index<=current or blend<1.0: return
	if next_sky==null:
		next_sky = Panorama.new(index)
	else:
		next_sky.advance()

func _process(dt: float) -> void:
	time += dt
	if blend<1.0:
		blend = minf(1,blend+dt*.61)
		dome.set_shader_parameter("amount",smoothstep(0,1,blend))
		if blend==1: dome.set_shader_parameter("previous",here)
	for a in actors:
		var origin: Vector3 = a.get_meta("home")
		var offset: float = a.get_meta("offset")
		var t := time*.72+offset
		var mode: int = a.get_meta("motion")
		if mode==1:
			a.rotation.z = -time*.52
		elif mode==2:
			a.rotation.z = time*.125+offset
		else:
			a.position = origin+Vector3(.84*sin(t*.79),.66*sin(t),.54*cos(t*.8))
			a.rotation.z = sin(t*.63)*(.085 if mode==3 else .028)
			if mode==4: a.position.y += sin(t*.6)*1.75

func _move(a: Node3D,mode: int,offset: float) -> void:
	a.set_meta("home",a.position)
	a.set_meta("offset",offset)
	a.set_meta("motion",mode)
	actors.append(a)

func landmark(group: Node3D,origin: Vector3,n: int,index: int,span: float) -> void:
	var packed: PackedScene = load(GALLERY%index)
	var art: Node3D = packed.instantiate()
	group.add_child(art)
	art.set_meta("gallery",packed)
	art.position = origin
	var lead := 1 if n<3 or (n-3)%4 in [0,3] else -1
	var values: Array = COMPOSITION[index]
	var order := 0 if n<3 else (n-3)%4
	var depth := minf(25,span*.55)
	var angle := .42 if index in [2,3,4,5,7,11,14] else .18
	var hero: Node3D
	var wheel: Node3D
	for actor: MeshInstance3D in art.get_children():
		actor.material_override = paint
		actor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var title := String(actor.name).get_slice("_",0)
		if title=="Rotor":
			wheel = actor
			continue
		var main := title=="Hero"
		if (index in [3,5] and main) or (index==3 and title=="Detail"):
			actor.material_override = fins
		if index==10 and title!="Detail": actor.material_override = silk
		if index in [11,14] and title=="Companion": actor.material_override = fire
		var sign_x := lead if main else -lead
		var side := 0 if main else 2
		var scale_factor: float = values[side+1]
		var dist := depth if main else depth+7
		var x := (17.6 if main else 22.4)+order*.82
		var h: float = values[side]-1.15
		var mode := 3 if index in [2,3,4,5,6,7,10,11] else 0
		var bank := angle
		if main:
			hero = actor
			if index in [13,14]: mode = 2
		if title=="Detail":
			if lite:
				actor.hide()
				continue
			sign_x = lead
			dist = span*.92+8
			scale_factor = .63 if index in [3,14] else .96
			h = 8.7
			x = 22.5
			mode = 4
		elif order in [1,3] and n!=50:
			dist += 10 if main else -7
			h += -2.5 if main else 2.5
			scale_factor *= 1.05 if main else .91
		if sign_x<0:
			h -= 4.9 if main else 3.8
		if order==1 and main:
			x += 9
			dist += 9
			scale_factor *= .79
		if order==2:
			x += 3 if main else -2
			scale_factor *= .82 if main else 1.12
		if order==3 and main and n!=50:
			actor.hide()
			continue
		if index==7: bank = 1.16
		if index in [1,2] and main:
			dist += 6
			h -= 1.42
		if index in [3,5] and main:
			x += 3.18
			h -= .78
		if index==11 and main:
			x += 1.8
			bank = -bank
		if index==14 and not main: bank = -.36
		actor.position = Vector3(sign_x*x,h,-dist)
		actor.rotation.y = -sign_x*bank
		actor.scale = Vector3.ONE*scale_factor
		if sign_x>0 and index in [2,3,4,5,6,7]:
			actor.scale.x *= -1
		_move(actor,mode,n*2.44+side*.9)
	if wheel:
		wheel.reparent(hero,false)
		_move(wheel,1,0)
	if n==50:
		# The last platform is beyond the final leg's pair of landmarks.
		var end := Vector3(0,18,-span)
		var port: MeshInstance3D = hero.duplicate()
		art.add_child(port)
		port.position = end+Vector3(20,-4,-26)
		port.scale = Vector3.ONE*1.08
		_move(port,2,.4)
		var ship: MeshInstance3D = art.get_node("Companion_14_Homebound").duplicate()
		art.add_child(ship)
		ship.position = end+Vector3(-21,-11,-23)
		_move(ship,3,2)
	_accents(art,index,n,span)

func _accents(art: Node3D,index: int,n: int,span: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 600+n
	var m := Paint.new()
	var tone := Color(MIST[index])
	for i in (12 if lite else 21):
		var side := 1 if i%2==0 else -1
		var z := -rng.randf_range(.14,1.25)*span
		var p := Vector3(side*rng.randf_range(18,59),rng.randf_range(-34,-18)-z*.13,z)
		if index<10 and i%8==0:
			var r := rng.randf_range(2.4,5.8)
			var pale := tone.lightened(.24 if index>=8 else .78)
			var deep := tone.lerp(Color("#7b74ab"),.46)
			for j in 5:
				var h: float = [0.38,0.73,1.13,.81,.37][j]
				var q := p+Vector3((j-2)*r*.79,(h-.5)*r,rng.randf_range(-.4,.4)*r)
				var scale := Vector3(h+.49,h,h+.21)*r
				for k in 4:
					var low := (k-2)*PI/4
					var high := low+PI/4
					for step in 8:
						var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*step/8)
						var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(step+1)/8)
						var u := q+Vector3.UP*scale.y*sin(low)
						var v := q+Vector3.UP*scale.y*sin(high)
						m.quad(u+a*scale*cos(low),u+b*scale*cos(low),v+b*scale*cos(high),v+a*scale*cos(high),
							deep.lerp(pale,clampf(.5+.58*sin(low),0,1)),deep.lerp(pale,clampf(.5+.58*sin(high),0,1)))
		else:
			var r := rng.randf_range(.1,.58)
			var d := Vector3.RIGHT*r
			var h := Vector3.UP*r
			m.quad(p-d,p-h*.26,p+d,p+h*.26,tone,Color.WHITE)
			m.quad(p-d*.24,p-h*1.67,p+d*.24,p+h*1.67,tone,Color.WHITE)
	m.put(art,"CloudFringe")

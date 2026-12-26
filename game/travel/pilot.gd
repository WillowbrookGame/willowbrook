extends Node3D
## Travel-only puppet. All targets are relative to the seat, deck or board,
## so a shoulder can move independently of a paw holding a fixed object.
var chest := Node3D.new()
var head := Node3D.new()
var eyes: MeshInstance3D
var scarf: MeshInstance3D
var silk := ShaderMaterial.new()
var arms := {}
var legs := {}
var boots := {}
var hands := {}
var t := 0.0
var _paint: ShaderMaterial
var _parts := {}


func build(paint: ShaderMaterial, key: String) -> void:
	_paint = paint
	var source: Node3D = load("res://game/travel/pilot.glb").instantiate()
	for piece: MeshInstance3D in source.get_children():
		_parts[String(piece.name).get_slice("_",0)] = piece.mesh
	source.free()
	add_child(chest)
	chest.add_child(head)
	_part("Body",chest)
	_part("Head",head)
	eyes = _part("Eyes",head)
	scarf = _part("Silk",chest)
	scarf.position = Vector3(-.52,.43,.04)
	scarf.rotation.y = -.28
	silk.shader = preload("res://game/travel/scarf.gdshader")
	scarf.material_override = silk
	if key=="dive":
		_part("Mask",head)
		_part("Oxygen",chest)
		scarf.hide()
	for s in [-1,1]:
		arms[s] = [_part("Sleeve",self),_part("Cuff",self)]
		hands[s] = _part("Paw",self)
		if key in ["town","plane","snowbell"]: continue
		legs[s] = [_part("Leg",self),_part("Leg",self)]
		boots[s] = _part("Shoe",self)
		if key=="dive": _part("Fin",boots[s])
	_parts.clear()


func _part(id: String, parent: Node3D) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = _parts[id]
	piece.material_override = _paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


# Bell-shaped accents have a wind-up, a brief peak and a longer settle.
static func accent(p: float, center: float, before: float, after: float) -> float:
	var x := wrapf(p-center,-.5,.5)
	return 1.0-smoothstep(0.,before if x<0 else after,absf(x))


func animate(p: float, shift: Vector3, lean: Vector3, look: Vector3, blink_at := .36) -> void:
	t = TAU*p
	silk.set_shader_parameter("phase",t)
	var blink := maxf(accent(p,blink_at,.021,.026),accent(p,.873,.013,.025))
	var breath := .021*sin(2*t-.56)+.009*cos(t-.43)
	var posture := Basis.from_euler(lean)
	chest.position = shift + Vector3.DOWN*.37 + posture.y*(.37+breath)
	chest.basis = posture*Basis.from_scale(Vector3(1.-breath*.43,1.+breath,1.-breath*.43))
	head.rotation = look+Vector3(.039*blink-.022*sin(2*t-.91),.018*sin(3*t),.023*cos(2*t+.18))
	head.position = Vector3.UP*.55+head.basis.y*(.611+breath*.55-.033*blink)
	eyes.position = Vector3(.045*clampf(look.y*2.7,-1,1),.082-.042*sin(look.x*2),.769)
	eyes.scale = Vector3(1.+.086*blink,1.-.93*blink,1.-.55*blink)


# A two-link solve bends towards the supplied pole. The soft overlapping
# sleeves and trousers conceal the joint through deep crouches and banks.
func _bend(pair: Array, a: Vector3, b: Vector3, pole: Vector3, length: float) -> void:
	var axis := (b-a).normalized()
	var mid := (a+b)*.5
	var reach := a.distance_to(b)*.5
	var offset := sqrt(maxf(.0025,length*length-reach*reach))
	var joint := mid + pole.slide(axis).normalized()*offset
	_link(pair[0],a,joint)
	_link(pair[1],joint,b)


func _link(piece: MeshInstance3D, start: Vector3, end: Vector3) -> void:
	var segment := end-start
	piece.position = (start+end)*.5
	piece.basis = Basis(Quaternion(Vector3.UP,segment.normalized()))
	piece.scale.y = .45+segment.length()*1.12


func reach_arm(s: int, at: Vector3, cuff_width := 1.0) -> void:
	var shoulder := chest.transform*Vector3(.55*s,.147,.02)
	_bend(arms[s],shoulder,at,Vector3(s*.67,-1,-.61),.542)
	if cuff_width!=1.0:
		var cuff: Node3D = arms[s][1]
		cuff.scale = Vector3(cuff_width,cuff.scale.y,cuff_width)


func reach(s: int, at: Vector3, roll := 0.0) -> void:
	reach_arm(s,at)
	var paw: MeshInstance3D = hands[s]
	paw.position = at
	paw.basis = Basis.from_euler(Vector3(-.13,0,roll))*Basis.from_scale(Vector3(s,1,1))


func foot(s: int, at: Vector3, angle := Vector3.ZERO) -> void:
	var hip := chest.transform*Vector3(.342*s,-.46,0)
	_bend(legs[s],hip,at,Vector3(.47*s,.11,1),.365)
	boots[s].position = at
	boots[s].rotation = angle


func stand() -> void:
	for s in [-1,1]:
		foot(s,Vector3(.414*s,-1.05,.06*s),Vector3(0,.15*s,0))


func greet(p: float, seat: bool, beat: float) -> void:
	# Follow the companion with the eyes, let the body catch up, then lift
	# the wrist. Two small uneven beats and an unhurried return to rest.
	var glance := 1.-smoothstep(.024,.18,p)+smoothstep(.575,.763,p)
	var up := smoothstep(.095,.208,p)-smoothstep(.458,.642,p)
	var wave := accent(p,.241,.06,.064)-.61*accent(p,.307,.06,.058)+.82*accent(p,.382,.07,.08)
	var dip := accent(p,.085,.08,.077)+.62*accent(p,.574,.077,.139)
	var lean := .082*up-.065*glance+.037*sin(TAU*p)
	var swing := sin(PI*up)
	animate(p,Vector3(-.083*up+.06*glance,.061*up-.104*dip,.04*glance),
		Vector3(.077*dip,.14*glance-.085*up,lean),
		Vector3(.102*dip-.13*glance+.051*beat,.369*glance-.008*up,-.126*glance+.068*wave),.59)
	var rest := -.57 if not seat else -.033
	reach(-1,Vector3(-.85-.113*up,rest+.071*beat,.43 if not seat else .744),.24)
	reach(1,Vector3(.846+.286*up+.196*wave+.251*swing,rest+(1.001-rest)*up-.131*wave,.447+.113*up+.145*swing),-.27-.57*wave)
	if not seat: stand()

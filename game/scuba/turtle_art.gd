extends Node3D
## Pebble faces +Z. Fixed details share a mesh, with pivots only for moving parts.
const SKIN := Color("#6bdc88")
const JADE := Color("#239b77")
const BELLY := Color("#fff0a2")
const RIM := Color("#ffc55b")
const ROPE := Color("#ff8744")
const MINT := Color("#9bffc8")
const INK := Color("#122947")
var head := Node3D.new()
var eyes: MeshInstance3D
var fins: Array[MeshInstance3D] = []
var beat := 0.0

class Shape:
	var surface := SurfaceTool.new()
	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_smooth_group(-1)
	func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		surface.set_color(color)
		surface.add_vertex(a)
		surface.add_vertex(b)
		surface.add_vertex(c)
	func band(low: PackedVector3Array, high: PackedVector3Array, color: Color) -> void:
		for i in low.size():
			var j := (i+1)%low.size()
			tri(low[i],high[i],high[j],color)
			tri(low[i],high[j],low[j],color)
	func oval(at: Vector3, radii: Vector3, color: Color, n := 10, tilt := 0.0) -> void:
		var last := PackedVector3Array()
		var rows := maxi(4,n/2)
		for row in rows+1:
			var lat := PI*(float(row)/rows-.5)
			var ring := PackedVector3Array()
			for i in n:
				var a := TAU*i/n
				var v := Vector3(sin(a)*cos(lat),sin(lat),cos(a)*cos(lat))*radii
				ring.append(at+v.rotated(Vector3.BACK,tilt))
			if row: band(last,ring,color)
			last = ring
	# Join successive cross sections with a continuous tube along the curve.
	func tube(points: PackedVector3Array, radius: float, color: Color, taper := 1.0) -> void:
		var last := PackedVector3Array()
		var axis := Vector3.UP
		for i in points.size():
			var tangent := points[maxi(0,i-1)].direction_to(points[mini(i+1,points.size()-1)])
			if absf(axis.dot(tangent))>.99: axis = Vector3.RIGHT if absf(tangent.x)<.95 else Vector3.BACK
			axis = axis.slide(tangent).normalized()
			var ring := PackedVector3Array()
			for j in 7:
				ring.append(points[i]+axis.rotated(tangent,TAU*j/7)*radius*lerpf(1,taper,float(i)/(points.size()-1)))
			if i: band(last,ring,color)
			last = ring
	func build(parent: Node3D, title: String, glow := 0.0) -> MeshInstance3D:
		var result := MeshInstance3D.new()
		result.name = title
		surface.generate_normals()
		result.mesh = surface.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = .85
		if glow > 0:
			mat.emission_enabled = true
			mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission = Color.WHITE
			mat.emission_energy_multiplier = glow
		result.material_override = mat
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(result)
		return result

# The family shares Pebble's finished geometry, never the animated transforms.
func copy_from(pebble: Node3D) -> void:
	for fin in pebble.fins:
		var part := fin.duplicate() as MeshInstance3D
		add_child(part)
		fins.append(part)
	add_child(pebble.get_node("HoneycombShell").duplicate())
	head.position = pebble.head.position
	add_child(head)
	head.add_child(pebble.head.get_node("Pebble").duplicate())
	eyes = pebble.eyes.duplicate() as MeshInstance3D
	head.add_child(eyes)

func _ready() -> void:
	if eyes: return
	var body := Shape.new()
	body.oval(Vector3(0,-.06,0),Vector3(.62,.25,.78),BELLY,16)
	body.oval(Vector3(0,.02,0),Vector3(.72,.13,.87),RIM,20)
	body.oval(Vector3(0,.065,0),Vector3(.68,.31,.83),Color("#17595c"),20)
	body.oval(Vector3(0,-.04,.64),Vector3(.26,.23,.31),SKIN)
	body.oval(Vector3(0,-.07,-.78),Vector3(.11,.08,.2),JADE)
	# Crown and paired scutes sit just proud of the dark seams of the shell.
	for i in 3:
		_plate(body,0,(i-1)*.46,.28,.285,Color("#40b575") if i==1 else Color("#54cd72"))
	for side in [-1,1]:
		for i in 4:
			_plate(body,side*(.25 if i in [0,3] else .414),(i-1.5)*.38,.204,.223,Color("#20997b") if i%2 else Color("#73cf62"))
		for rear in [false,true]:
			var fin := _fin(side,rear)
			fin.position = Vector3(side*(.34 if rear else .43),-.045,-.53 if rear else .35)
			fins.append(fin)
	body.build(self,"HoneycombShell",.15)
	head.position = Vector3(0,.05,.88)
	add_child(head)
	var face := Shape.new()
	var gaze := Shape.new()
	face.oval(Vector3.ZERO,Vector3(.39,.35,.4),SKIN,16)
	face.oval(Vector3(0,-.13,.115),Vector3(.35,.215,.335),BELLY,14)
	face.oval(Vector3(0,-.028,.255),Vector3(.319,.174,.217),SKIN,14)
	for side in [-1,1]:
		var eye := Vector3(.236*side,.07,.292)
		gaze.oval(eye,Vector3(.117,.146,.105),BELLY,12)
		gaze.oval(eye+Vector3(.021*side,0,.034),Vector3(.1,.125,.095),INK,12)
		gaze.oval(eye+Vector3(.013*side,.042,.118),Vector3.ONE*.037,Color.WHITE,8)
		gaze.oval(eye+Vector3(.052*side,-.045,.112),Vector3.ONE*.016,MINT,6)
		face.oval(Vector3(.07*side,.02,.46),Vector3(.02,.015,.012),JADE,6)
		for i in 3:
			face.oval(Vector3(.36*side,.045+.048*(i%2),.122-.103*i),Vector3.ONE*(.044-i*.006),JADE,7)
		face.oval(Vector3(.29*side,-.075,.258),Vector3(.072,.04,.051),Color("#ff9d66"),8)
	face.tube([Vector3(-.16,-.112,.41),Vector3(-.08,-.139,.443),Vector3(0,-.149,.448),Vector3(.08,-.139,.443),Vector3(.16,-.112,.41)],.012,INK)
	face.build(head,"Pebble",.19)
	eyes = gaze.build(head,"Eyes",.24)

func _shell_point(x: float, z: float) -> Vector3:
	var h := sqrt(maxf(.01,1-x*x/.47-z*z/.70))
	return Vector3(x,.079+.32*h,z)

func _plate(body: Shape, x: float, z: float, w: float, h: float, color: Color) -> void:
	var rim := PackedVector3Array()
	var top := PackedVector3Array()
	var center := _shell_point(x,z)+Vector3.UP*.028
	for i in 6:
		var a := TAU*i/6
		var edge := _shell_point(x+w*sin(a),z+h*cos(a))
		rim.append(edge)
		top.append(edge.lerp(center,.19)+Vector3.UP*.018)
	body.band(rim,top,color.darkened(.2))
	for i in 6:
		body.tri(center,top[(i+1)%6],top[i],color)

func _fin(side: int, rear: bool) -> MeshInstance3D:
	var paddle := Shape.new()
	# A broad leading edge sweeps back to a tapered tip.
	var last := PackedVector3Array()
	for p in [Vector3(0,0,.13),Vector3(.21,.04,.23),Vector3(.45,-.02,.245),
			Vector3(.68,-.15,.19),Vector3(.88,-.35,.095),Vector3(.94,-.45,.015)]:
		var ring := PackedVector3Array()
		for j in 10:
			var a := TAU*j/10
			ring.append(Vector3(p.x*side,sin(a)*p.z*.33, p.y+cos(a)*p.z))
		if not last.is_empty(): paddle.band(last,ring,JADE if p.x>.8 else SKIN)
		last = ring
	for i in 4:
		paddle.oval(Vector3(side*(.24+.15*i),.068-.005*i,.09-.026*i*i),Vector3(.073,.018,.055),BELLY if i%2 else JADE,7)
	var part := paddle.build(self,"RearPaddle" if rear else "Flipper",.12)
	if rear:
		part.scale = Vector3(.62,.8,.76)
		part.rotation.y = side*.68
	return part

func stroke(dt: float, swimming: bool, happy: bool) -> void:
	beat += dt*(4.9 if swimming else 2.6)
	var wave := sin(beat)
	for i in 4:
		var side := -1 if i<2 else 1
		var rear := i%2==1
		var fin := fins[i]
		fin.rotation.z = side*((-.13-wave*.13) if rear else -.18+wave*(.64 if swimming else .36))
		if not rear: fin.rotation.y = side*(.1+.25*cos(beat))
	head.rotation.x = -.12+.11*sin(beat+.4)-(.3 if happy else 0.0)
	head.rotation.y = .21*sin(.51*beat)
	eyes.scale.y = clampf(absf(fmod(beat,11)-8)*4,.05,1.0)

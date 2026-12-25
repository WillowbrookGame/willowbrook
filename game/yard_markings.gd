extends RefCounted
## Flat, painted wayfinding. The yard and all collision remain authored separately.
const CORAL := Color("#eb4761")
const AZURE := Color("#087db8")
const GOLD := Color("#ffc740")
const MINT := Color("#36e0c5")
const CREAM := Color("#fffcdf")
var surface := SurfaceTool.new()

# Keep the first shot on the shader variant already drawn by BayPaint.
# On Web, a different set of material flags can block a frame while linking.
static func paint_material(tint := Color.WHITE) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = tint
	return material

func _triangle(a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void:
	surface.set_color(ink)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func _band(a: Vector3, b: Vector3, width: Vector3, ink: Color) -> void:
	_triangle(a, b, a + width, ink)
	_triangle(a + width, b, b + width, ink)

func _drop(at: Vector3, side: Vector3, up: Vector3, radius: float, ink: Color, splash := false) -> void:
	var count := 48 if splash else 12
	var ring := PackedVector3Array()
	for i in count:
		var a := TAU * i / count
		var r := radius
		if splash:
			r *= 1.0 + 0.15*sin(5*a) + 0.12*cos(7*a) + 0.19*pow(maxf(0.0,sin(9*a)),4)
		ring.append(at + (side*cos(a) + up*sin(a))*r)
	for i in count:
		_triangle(at, ring[i-1], ring[i], ink)

func _letter(parent: Node3D, at: Vector3, turn: float, text: String, ink: Color, pixels: float) -> void:
	var signboard := Label3D.new()
	signboard.text = text
	signboard.font_size = 96
	signboard.outline_size = 0
	signboard.pixel_size = pixels
	signboard.position = at
	signboard.rotation.y = turn
	signboard.modulate = ink
	signboard.double_sided = false
	parent.add_child(signboard)

func paint(parent: Node3D) -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0,1.0]:
		var normal := Vector3.RIGHT*s
		var right := Vector3.FORWARD*s
		var team := CORAL if s < 0 else AZURE
		var accent := GOLD if s < 0 else MINT
		var gate := "01" if s < 0 else "02"
		var turn := PI*0.5*s
		_letter(parent, normal*8.33 + Vector3.UP*8.09, turn, "WILLOWBROOK", team, 0.0064)
		# Splashes on the two uninterrupted facade panels by each roll-up.
		for j: float in [-1.0,1.0]:
			var p := normal*8.12 + right*4.69*j + Vector3.UP*3.16
			var out := right*j
			_drop(p, out, Vector3.UP, 0.93, team, true)
			for dot: Vector3 in [Vector3(0.77,1.04,0.15),Vector3(1.16,0.67,0.08),Vector3(-0.86,-1.02,0.17),Vector3(-1.1,-1.40,0.09)]:
				_drop(p + out*dot.x + Vector3.UP*dot.y, out, Vector3.UP, dot.z, team)
			for drip: Vector3 in [Vector3(0.48,1.63,0.105),Vector3(0.22,1.24,0.06)]:
				var tip := p + out*drip.x - Vector3.UP*drip.y
				_band(tip-out*drip.z, p+out*(drip.x-drip.z), out*drip.z*2.0, team)
				_drop(tip, out, Vector3.UP, drip.z, team)
			_drop(p+normal*0.012+out*0.91-Vector3.UP*0.88,out,Vector3.UP,0.22,accent)
			_letter(parent,p+normal*0.04,turn,gate,CREAM,0.011)
		# Center the floor arrows on the opening rather than the camera.
		for j: float in [-1.0,1.0]:
			var edge := right*j
			var floor_at := Vector3.UP*0.023
			var start := normal*9.25 + edge*1.57 + floor_at
			_band(start, start+normal*6.0, edge*0.105,team)
			_band(start+edge*0.15, start+edge*0.15+normal*6.0, edge*0.05,CREAM)
			for i in 3:
				var p := normal*(10.35 + i*0.88) + floor_at
				_band(p, p+edge*0.6+normal*0.4, normal*0.30, CREAM if i==1 else team)
	var paintwork := MeshInstance3D.new()
	paintwork.name = "BayPaint"
	paintwork.mesh = surface.commit()
	paintwork.material_override = paint_material()
	paintwork.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(paintwork)

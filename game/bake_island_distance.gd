extends SceneTree
## Offline Town view of the Island. Only the one opaque vertex-colour mesh ships
## in the distance slot. No collision, gameplay scripts, labels or beach textures.
const DIR := "res://game/ferry_art/"
var out := SurfaceTool.new()


func _initialize() -> void:
	bake.call_deferred()


func face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	out.set_color(color.srgb_to_linear().darkened(.14))
	out.set_normal(Vector3.UP)
	for p in [a,b,c]: out.add_vertex(p)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	face(a,b,c,color)
	face(a,c,d,color)


func block(center: Vector3, size: Vector3, color: Color) -> void:
	var corner := center-size*.5
	var x := Vector3.RIGHT*size.x
	var z := Vector3.BACK*size.z
	var up := Vector3.UP*size.y
	var ring := [corner,corner+x,corner+x+z,corner+z]
	for i in 4:
		var a: Vector3 = ring[i-1]
		var b: Vector3 = ring[i]
		quad(a,b,b+up,a+up,color.darkened(.24 if i%2 else .38))
	quad(corner+up,corner+x+up,corner+x+z+up,corner+z+up,color)


func palm(at: Vector3, height: float, lean: Vector3) -> void:
	var crown := at+Vector3.UP*height+lean
	var width := Vector3.RIGHT*.24
	var bark := Color("976340")
	quad(at-width,at+width,crown+width*.56,crown-width*.56,bark)
	var seed_angle := at.x+at.z
	for i in 9:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,seed_angle+i*2.4)
		var span := height*(.38 if i%2 else .51)
		var side := radial.cross(Vector3.UP)*span*.255
		var peak := crown+radial*span*.49+Vector3.UP*span*(.44 if i%2 else .24)
		var tip := crown+radial*span+Vector3.UP*span*(.18 if i%2 else -.34)
		var paint := [Color("3b9759"),Color("70b83f"),Color("96c847"),Color("288861")]
		quad(crown,peak+side,tip,peak-side,paint[i%4])
		face(peak+side,tip,peak-Vector3.UP*.17,paint[i%4].darkened(.26))


func bake() -> void:
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var beach = load(DIR+"IslandSand.scn").instantiate()
	var ground: Mesh = beach.get_node("Sand").mesh
	var points := ground.get_faces()
	for i in range(0,points.size(),3):
		var wet := minf(points[i].y,minf(points[i+1].y,points[i+2].y))<-.01
		face(points[i],points[i+1],points[i+2],Color("dbb280") if wet else Color("ffe1a3"))
	beach.free()
	var wood := Color("b67352")
	var trim := Color("ffe3ae")
	var blue := Color("23616b")
	block(Vector3(0,.25,41.5),Vector3(5.6,.55,9.6),wood)
	block(Vector3(0,.04,20),Vector3(4.7,.12,36),wood)
	block(Vector3(-5,.04,20),Vector3(77,.12,3.9),wood)
	for side in [-1.,1.]:
		block(Vector3(side*2.84,1.79,32.35),Vector3(.34,3.58,.34),wood)
		for z in [38,41,44,46]:
			block(Vector3(side*2.6,.6,z),Vector3(.24,1.8,.24),trim)
	block(Vector3(0,3.2,32.35),Vector3(6.3,1.02,.32),blue)
	block(Vector3(0,3.74,32.35),Vector3(6.4,.14,.39),trim)
	# The two strings of flags frame the gateway in the landing shot.
	for side in [-1.,1.]:
		for x in [3.1,14.3]:
			block(Vector3(x*side,2.16,25.6),Vector3(.16,4.4,.16),wood)
		for i in 12:
			var t := (i+.5)/12.
			var mid := Vector3((3.1+t*11.2)*side,4.35-3*t*(1.-t),25.6)
			face(mid-Vector3.RIGHT*.44,mid+Vector3.RIGHT*.44,mid-Vector3.UP*.64,
				[Color("ff6249"),Color("ffbd36"),trim,Color("37c5ac")][i%4])
	# Solid rooflines keep the shop shapes readable from the opposite pier.
	block(Vector3(-19,2.23,33.45),Vector3(9.8,4.46,6.8),Color("dc8665"))
	block(Vector3(-19,4.62,33.45),Vector3(10.4,.5,7.5),Color("803f39"))
	block(Vector3(-19,4.91,33.45),Vector3(10.5,.14,7.6),Color("e78157"))
	for i in 9:
		block(Vector3(-23+i,4.99,33.45),Vector3(.94,.1,7.2),trim if i%2 else Color("d64d42"))
	block(Vector3(-25,2.45,8),Vector3(9,4.9,7),Color("489e90"))
	block(Vector3(-25,5.1,8),Vector3(10,.56,8),Color("26485a"))
	block(Vector3(-25,4.54,11.65),Vector3(9.8,.27,.6),trim)
	block(Vector3(24.5,2.1,9),Vector3(7.6,4.2,6.8),Color("62a7ad"))
	block(Vector3(24.5,4.35,9),Vector3(8.4,.4,7.5),blue)
	block(Vector3(-46,1.7,7),Vector3(1.9,3.4,2.3),Color("efaf35"))
	quad(Vector3(-47,3.5,7),Vector3(-45,3.5,7),Vector3(-45,.1,14),Vector3(-47,.1,14),Color("ffe880"))
	# Same palm anchors as the promenade and the corrected beach dressing.
	for item in [[-52,24,7.35],[-42,31,5.65],[-47,18,7.5],[-40,29,7.35],
			[43,25,5.65],[46,31,7.5],[48,19,7.35],[40,36,5.65]]:
		palm(Vector3(item[0],0,item[1]),item[2],Vector3.ZERO)
	for item in [[-5.4,29,6.6,-1.65],[6.7,28,7.3,2],[-7.7,14.2,6.5,1.75],
			[9.3,13.7,7.8,-2.4],[11.4,13,4.6,1.15],[-11.7,7.2,5.1,-1.1],
			[19,6.6,6.2,-1.8],[-31.6,7.4,6.6,-1.4],[-35,25,5.2,-1],
			[-11.5,35,5.5,1.6],[18,29,6,-2],[36,16,5,2]]:
		palm(Vector3(item[0],0,item[1]),item[2],Vector3.RIGHT*item[3])
	for item in [[-52,"ffc94d"],[-15,"f97860"],[14,"49c6b3"],[43,"55bcef"]]:
		var top := Vector3(item[0],2.75,5)
		block(Vector3(item[0],1.375,5),Vector3(.14,2.75,.14),wood)
		for i in 10:
			var spoke := Vector3.RIGHT*2.25
			face(top,top+spoke.rotated(Vector3.UP,i*TAU/10)-Vector3.UP*.7,
				top+spoke.rotated(Vector3.UP,(i+1)*TAU/10)-Vector3.UP*.7,
				trim if i%2 else Color(item[1]))
	out.index()
	var mesh := out.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .9
	mesh.surface_set_material(0,mat)
	print("Distant Island triangles ",mesh.get_faces().size()/3)
	quit(ResourceSaver.save(mesh,DIR+"IslandDistance.res",ResourceSaver.FLAG_COMPRESS))

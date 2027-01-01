extends Node3D
## One continuous walking surface from the Town sign to the back of the deck.
## Positions are Town metres. The last two points lie on the deck centreline.
const Paint := preload("res://game/snowbell/shapes.gd")
const ORIGIN := Vector3(354,0,35)
const PATH := [
	Vector3(76.5,0,46.5), Vector3(79,0,51), Vector3(85,.75,54),
	Vector3(101,4.35,55), Vector3(117,5.6,62), Vector3(132,6.4,70),
	Vector3(149,7.6,78), Vector3(171,9.6,78), Vector3(192,11,71),
	Vector3(215,12.8,70), Vector3(240,14,78), Vector3(258,15.2,79),
	Vector3(279,17.3,72), Vector3(298,18,72), Vector3(316,20,79),
	Vector3(335,21.6,80), Vector3(348,22.5,76), Vector3(354,23.17,68),
	Vector3(354,23.17,60), Vector3(354,23.17,56.3)
]
const HALF := 2.35
var mainland := false
var line := PackedVector3Array()

func _init() -> void:
	for i in PATH.size()-1:
		var a: Vector3 = PATH[i]
		var b: Vector3 = PATH[i+1]
		var before: Vector3 = PATH[maxi(0,i-1)]
		var after: Vector3 = PATH[mini(PATH.size()-1,i+2)]
		var steps := ceili(a.distance_to(b)/3.)
		for j in steps:
			var point := a.cubic_interpolate(b,before,after,float(j)/steps)
			if i==0: point.y = 0
			if i>=17: point.x = ORIGIN.x
			line.append(point)
	line.append(PATH.back())

func _side(i: int) -> Vector3:
	var along := line[mini(line.size()-1,i+1)]-line[maxi(0,i-1)]
	return along.cross(Vector3.UP).normalized()

func _edge(i: int, width: float, lift := 0.) -> Vector3:
	return line[i]+_side(i)*width+Vector3.UP*lift

# A short rocky bank leaves room for the shoreline walk below the
# first bend. Use the same vertices for the render mesh and collision.
func _coast_cut(i: int, side: float) -> float:
	if not mainland or side<0.: return 0.
	return smoothstep(77.,84.,line[i].x)*(1.-smoothstep(110.,135.,line[i].x))

func _verge(i: int, side: float) -> Vector3:
	return _edge(i,side*lerpf(6.,2.65,_coast_cut(i,side)),-.26)

func _foot(i: int, side: float) -> Vector3:
	return _edge(i,side*lerpf(13.,3.45,_coast_cut(i,side)),-line[i].y-3.)

func closest(p: Vector3) -> Vector3:
	var flat := Vector3(1,0,1)
	var best := INF
	var result := line[0]
	for i in line.size()-1:
		var span := line[i+1]-line[i]
		var t := clampf(((p-line[i])*flat).dot(span)/(span*flat).length_squared(),0.,1.)
		var at := line[i]+span*t
		var d := ((p-at)*flat).length_squared()
		if d<best:
			best = d
			result = at
	return result

func _ready() -> void:
	# Continuous collision independent of the batched scenery.
	var faces := PackedVector3Array()
	for i in line.size()-1:
		var a := _edge(i,-HALF)
		var b := _edge(i,HALF)
		var c := _edge(i+1,HALF)
		var d := _edge(i+1,-HALF)
		faces.append_array(PackedVector3Array([a,d,c,a,c,b]))
		if mainland:
			# Only the timber sections drawn by _build are closed.
			for side in [-1.,1.]:
				if not _has_rail(i,side): continue
				var low := _edge(i,HALF*side)
				var high := _edge(i+1,HALF*side)
				faces.append_array(PackedVector3Array([low,high,high+Vector3.UP,low,high+Vector3.UP,low+Vector3.UP]))
		if mainland and i<line.size()-6:
			# The shoulder and sloping side used to be visual only.
			for side in [-1.,1.]:
				var v := _verge(i,side)
				var w := _verge(i+1,side)
				var foot := _foot(i,side)
				var end := _foot(i+1,side)
				var p := _edge(i,side*HALF)
				var q := _edge(i+1,side*HALF)
				faces.append_array(PackedVector3Array([p,v,w,p,w,q,v,foot,end,v,end,w]))
	var surface := ConcavePolygonShape3D.new()
	surface.backface_collision = true
	surface.set_faces(faces)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1 | 4
	var shape := CollisionShape3D.new()
	shape.shape = surface
	floor_body.add_child(shape)
	add_child(floor_body)
	if not mainland: _foothills()

func _foothills() -> void:
	var m := Paint.new()
	# The climb follows the forest edge with a view out over the sea.
	for i in 9:
		var x := 106.+i*24.
		var z := 20.+sin(i*1.8)*7.
		var h := 18.+i*1.5+sin(i*2.1)*4.
		m.ball(Vector3(x,-7,z),Vector3(35,h,24),Color("5b9277") if i%2 else Color("74a66a"),12)
		for j in 4:
			var p := Vector3(x+j*3.-5.,h-9.,z+j)
			m.cone(p,6.+sin(i+j)*2.,2.,.05,Color("387663"),7)
	m.quad(Vector3(78,-1,84),Vector3(650,-1,84),Vector3(650,-1,610),Vector3(78,-1,610),Color("54aebc"))
	m.put(self,"Overlook")

func stream(eye: Vector3) -> void:
	if not mainland: $Overlook.visible = eye.x>82.
	# Retire distant batches independently. Build only one per tick.
	for start in range(0,line.size()-1,8):
		var end := mini(start+8,line.size()-1)
		var dist := eye.distance_to(line[(start+end)>>1])
		var key := "Bend%d"%start
		var part := get_node_or_null(key)
		if part and dist>132.:
			part.queue_free()
		elif not part and dist<106.:
			_build(start,end,key)
			return

func _has_rail(i: int, side: float) -> bool:
	return i>=line.size()-6 or (side>0 and i>4 and i%15<8)


func _build(start: int, end: int, key: String) -> void:
	var m := Paint.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3610+start
	var timber := Color("864a32")
	var gold := Color("ffbb42")
	for i in range(start,end):
		var j := i+1
		var bridge := i>=line.size()-6
		var y := .035
		if bridge:
			for k in 8:
				var a := k/8.
				var b := (k+.98)/8.
				var l := _edge(i,-HALF,y)
				var r := _edge(i,HALF,y)
				var left := _edge(j,-HALF,y)
				var right := _edge(j,HALF,y)
				m.quad(l.lerp(left,a),l.lerp(left,b),r.lerp(right,b),r.lerp(right,a),Color("c68956") if k%2 else Color("dca568"))
		else:
			m.quad(_edge(i,-HALF,y),_edge(j,-HALF,y),_edge(j,HALF,y),_edge(i,HALF,y),Color("eac085"))
		for sign_side in [-1.,1.]:
			var s: float = sign_side
			var p := _edge(i,s*HALF,y)
			var q := _edge(j,s*HALF,y)
			if _has_rail(i,s):
				m.bar(p-Vector3.UP*.32,p+Vector3.UP, .14,timber)
				m.bar(p+Vector3.UP*.86,q+Vector3.UP*.86,.115,timber)
				m.bar(p+Vector3.UP*.49,q+Vector3.UP*.49,.075,Color("ce9052"))
				m.cone(p+Vector3.UP,.12,.13,.08,gold,6)
			if bridge: continue
			var verge := _verge(i,s)
			var far := _verge(j,s)
			m.quad(p,verge,far,q,Color("96c760"),Color("89bc65"))
			var base := _foot(i,s)
			var foot := _foot(j,s)
			m.quad(verge,base,foot,far,Color("709a58").lerp(Color("828076"),_coast_cut(i,s)),Color("708262"))
			if i<3: continue
			if i%15==5 and s>0:
				var top := p+Vector3.UP*3.4
				m.bar(p,top,.09,timber)
				m.tri(top,top-Vector3.UP*.68,top+Vector3(.95,-.36,.36),Color("f15a39"))
				m.cone(top,.14,.12,.07,gold,6)
			if i%2:
				var pebble := _edge(i,s*rng.randf_range(1.84,2.24),.03)
				m.ball(pebble,Vector3(.18,.045,.12),Color("d49e66"),5)
			if _coast_cut(i,s)>.025: continue
			if rng.randf()<.38:
				var inset := rng.randf_range(4.3,5.9)
				var h := rng.randf_range(3.6,7.6)
				# Keep the widest branch clear of the walking surface on bends.
				var tree := _edge(i,s*maxf(inset,HALF+.65+h*.29),-.4)
				m.cone(tree,h*.45,.25,.14,timber,7)
				for tier in 3:
					m.cone(tree+Vector3.UP*h*(.18+tier*.2),h*.5,h*(.29-tier*.045),.04,[Color("246c57"),Color("338760"),Color("58a970")][tier],8)
			else:
				var rock := _edge(i,s*rng.randf_range(3.8,5.5),-.19)
				var size := rng.randf_range(.68,1.45)
				m.ball(rock,Vector3(.72,.58,.62)*size,Color("81918c") if i%2 else Color("649747"),6)
				if i%2==0:
					for k in 3:
						var bloom := rock+Vector3((k-1)*.26,.52,.06)*size
						m.ball(bloom,Vector3.ONE*.13,gold if k==1 else Color("fff8dc"),5)
	var part := m.put(self,key)
	var tool := SurfaceTool.new()
	tool.create_from(part.mesh,0)
	tool.generate_normals()
	part.mesh = tool.commit()
	var mat := part.mesh.surface_get_material(0) as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

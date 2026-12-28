extends SceneTree
## Offline scenery only. Rebuild with --headless --script res://game/firefly/valley_bake.gd
## Each compressed tile contains ground, instance transforms and tree footprints.
const L := preload("res://game/firefly/valley_layout.gd")
const SITES := preload("res://game/network/browser/bug_sites.json")
const CAMP := preload("res://game/network/browser/camp_sites.json")
const CLEARINGS := [[0,64,7],[0,49,6],[1,57,7],[-6,-34,6],[57,-49,9],[-10,47,7],[-19,11,10],[38,-30,8],[-6,-44,9],[50,13,8],[50,23,6],[-54,-16,10],[4,0,8],[20,8,7],[-49,32,8],[17,45,8],[57,-43,9]]
var rng := RandomNumberGenerator.new()
var lines: Array[PackedVector2Array] = []
var new_paths: Array[PackedVector2Array] = []
var trees: Array[Vector3] = []
var heights := PackedFloat32Array()
var stock := {}
var sparks := PackedColorArray()
var trunks := PackedVector3Array()
var canopy := []

func _initialize() -> void:
	rng.seed = 83022
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(L.ROOT))
	for path in L.PATHS:
		var curve := PackedVector2Array()
		for pair in path: curve.append(Vector2(pair[0],pair[1]))
		lines.append(curve)
	# Reuse the surveyed trunk footprints in the hunting grounds.
	for item in SITES.data.cover:
		if item[2] != item[3] or item[2]<.6 or item[2]>1.25: continue
		var p := Vector2(item[0],item[1])
		if distance(p)>2.6 and clear(p): trees.append(Vector3(p.x,item[2]/.78,p.y))
	for i in 2800:
		var p := Vector2(rng.randf_range(-72,72),rng.randf_range(-56,63.9))
		if absf(p.x)<34 and absf(p.y)<30: continue
		if not clear(p) or distance(p)<3.65: continue
		var scale := rng.randf_range(.75,1.44)
		if absf(p.x)>66 or p.y< -51 or p.y>59: scale *= 1.32
		if is_open(p): trees.append(Vector3(p.x,scale,p.y))
	# Carve the new paths after sampling the old forest. Moving one cabin
	# must not reshuffle distant trees or change the hunting grounds.
	for path in L.SANCTUARY:
		var curve := PackedVector2Array()
		for pair in path: curve.append(Vector2(pair[0],pair[1]))
		new_paths.append(curve)
	_bake_lodge()
	for z in range(-56,65):
		for x in range(-72,73):
			heights.append(elevation(Vector2(x,z)))
	# Five shared rows. Adjacent collision strips share one line of samples.
	for j in L.GRID.y:
		var shape := HeightMapShape3D.new()
		shape.map_width = 145
		shape.map_depth = L.TILE+1
		var first := 145*L.TILE*j
		shape.map_data = heights.slice(first,first+145*(L.TILE+1))
		save(shape,L.ROOT+"basin%d.res"%j)
	for j in L.GRID.y:
		for i in L.GRID.x: bake(Vector2i(i,j))
	print("Baked ",trees.size()," firs and ",heights.size()," shared height samples")
	quit()

func save(resource: Resource, path: String) -> void:
	var err := ResourceSaver.save(resource,path,ResourceSaver.FLAG_COMPRESS)
	if err!=OK:
		push_error("Could not write "+path)
		quit(1)

func distance(p: Vector2, paths:=lines) -> float:
	var d := INF
	for path in paths:
		for k in range(1,path.size()):
			var a := path[k-1]
			var b := path[k]
			if absf(p.x-a.x)>absf(b.x-a.x)+5. or absf(p.y-a.y)>absf(b.y-a.y)+5.: continue
			d = minf(d,Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p))
	return sqrt(d)

func village(p: Vector2) -> bool:
	if p.x<26: return false
	if Rect2(32,8,35,13).has_point(p) or Rect2(26,0,8,9).has_point(p): return true
	return p.x>31 and (absf(p.y-26)<3 or absf(p.y-38)<3)

# The original single mesh has a solid cabin and a painted door. Retain
# the shingles, chimney, porch, panes, trim and sign. Rebuild hollow walls.
func _bake_lodge() -> void:
	var model := preload("res://game/rapids/fleet.gd").Library.instantiate()
	var a: Array = model.get_node("Lodge").mesh.surface_get_arrays(0)
	model.free()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,index.size(),3):
		var c := (v[index[i]]+v[index[i+1]]+v[index[i+2]])/3.
		if c.y>3.46 or (c.z>.19 and absf(c.x)>1.2) or (c.y<.09 and c.z>0.18):
			kept.append_array(index.slice(i,i+3))
	a[Mesh.ARRAY_INDEX]=kept
	var shell := ArrayMesh.new()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	save(shell,L.ROOT+"cedar.res")

func clear(p: Vector2) -> bool:
	if absf(p.y-L.channel(p.x))<5.*L.width(p.x): return false
	for c in CLEARINGS:
		if p.distance_to(Vector2(c[0],c[1]))<c[2]: return false
	# Keep both the cable and the rider's sight line clear.
	if Geometry2D.get_closest_point_to_segment(p,Vector2(35,-27),Vector2(20,8)).distance_to(p)<4: return false
	for spot in CAMP.data.spots:
		if p.distance_squared_to(Vector2(spot.x,spot.z))<5: return false
	return true

func is_open(p: Vector2) -> bool:
	for tree in trees:
		if p.distance_squared_to(Vector2(tree.x,tree.z))<15.: return false
	return true

func elevation(p: Vector2) -> float:
	var bank := absf(p.y-L.channel(p.x))/L.width(p.x)
	var floor_y := clampf(bank-4.,-2.,0.)*.425
	# Walkable uplands outside the level activity sites. Fade to a level
	# clearing beneath each landmark and to zero at the trail seam.
	var h := 7.*smoothstep(26,55,p.x)*smoothstep(17,46,-p.y)
	h += 4.*smoothstep(28,49,-p.x)*smoothstep(8,31,p.y)
	h += 1.75*smoothstep(28,48,p.y)*(1.-smoothstep(51,62,p.y))*smoothstep(14,35,absf(p.x))
	h = lerpf(h,4.,1.-smoothstep(6.,13.,p.distance_to(Vector2(-49,32))))
	h *= smoothstep(5.,13.,bank)*smoothstep(6.,12.,p.distance_to(Vector2(38,-30)))
	h *= 1.-smoothstep(28.,34.,p.x)*smoothstep(2.,8.,p.y)
	return floor_y+h

func ground(p: Vector2) -> float:
	var x := clampi(floori(p.x),-72,71)
	var z := clampi(floori(p.y),-56,63)
	var i := x+72+(z+56)*145
	return lerpf(lerpf(heights[i],heights[i+1],p.x-x),lerpf(heights[i+145],heights[i+146],p.x-x),p.y-z)

func paint(p: Vector2) -> Color:
	var river := absf(p.y-L.channel(p.x))/L.width(p.x)
	var mix_value := .46+.26*sin(p.x*.51)+.24*sin(p.y*.72)
	var c := Color("255765").lerp(Color("418477"),mix_value)
	c = c.lerp(Color("579a68"),.72*(1.-smoothstep(5,19,p.distance_to(Vector2(14,45)))))
	c = c.lerp(Color("434678"),.64*smoothstep(20,46,-p.y))
	c = c.lerp(Color("cca478"),1.-smoothstep(3.4,5.4,river+.29*sin(p.x*1.5)))
	c = c.lerp(Color("ac7f74"),1.-smoothstep(1.12,2.34,minf(distance(p),distance(p,new_paths))+rng.randf_range(-.29,.29)))
	c = c.lerp(Color("ff9148"),.83*(1.-smoothstep(1.,6.,p.distance_to(Vector2(-19,13)))))
	c = c.lerp(Color("dc739a"),.72*(1.-smoothstep(2.,11.,p.distance_to(Vector2(-6,-44)))))
	var shade := 1.
	for tree in canopy:
		var d := p.distance_squared_to(Vector2(tree.x,tree.z))
		shade = minf(shade,.56+.44*smoothstep(0.,15.*tree.y,d))
	return c*Color(shade,shade,shade)*Color.WHITE.lerp(Color(.83,.86,.94),rng.randf())

func put(id: String,p: Vector2,size: float,offset := 0.,stretch := Vector3.ONE) -> void:
	var at := Vector3(p.x,ground(p)+offset,p.y)
	var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(stretch*size)
	# Sample first, then omit plants and stones in the new clearings.
	# This keeps the seeded sequence for every other tile identical.
	if p.x>25 and p.y> -1 and (village(p) or distance(p,new_paths)<(3.3 if id.begins_with("Fir") else 1.74)): return
	if not stock.has(id): stock[id] = []
	stock[id].append(Transform3D(basis,at))

func light(p: Vector2, y: float, tint: Color, size: float, speed: float) -> void:
	var phase := rng.randf()
	if village(p): return
	if not stock.has("fly"): stock.fly=[]
	stock.fly.append(Transform3D(Basis.IDENTITY,Vector3(p.x,ground(p)+y,p.y)))
	sparks.append(tint)
	sparks.append(Color(phase,speed,size,0))

func bake(key: Vector2i) -> void:
	var corner := Vector2(L.ORIGIN+key*L.TILE)
	var area := Rect2(corner,Vector2.ONE*L.TILE)
	stock.clear()
	trunks.clear()
	sparks.clear()
	canopy.clear()
	for tree in trees:
		var p := Vector2(tree.x,tree.z)
		var cleared := village(p) or distance(p,new_paths)<3.3
		if not cleared and area.grow(5).has_point(p): canopy.append(tree)
		if not area.has_point(p): continue
		put("Fir%d"%rng.randi_range(0,1),p,tree.y,-.18)
		if not cleared and absf(p.x)<67 and p.y> -53: trunks.append(tree)
		if rng.randf()<.47: put("Rock",p+Vector2(.58,.2),rng.randf_range(.45,1.38),-.25)
	var v := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for z in 25:
		for x in 25:
			var p := corner+Vector2(x,z)
			var i := v.size()
			v.append(Vector3(p.x,ground(p),p.y))
			colors.append(paint(p))
			if x>0 and z>0: indices.append_array([i-26,i-1,i,i-26,i,i-25])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_INDEX]=indices
	arrays[Mesh.ARRAY_COLOR]=colors
	var tile := ArrayMesh.new()
	tile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for j in 235:
		var p := corner+Vector2(rng.randf(),rng.randf())*24.
		var river := absf(p.y-L.channel(p.x))/L.width(p.x)
		if river<4.3 or p.distance_to(Vector2(-19,11))<7.: continue
		var d := distance(p)
		if d<1.8:
			if j%3==0: put("Gravel",p,rng.randf_range(.38,.97),.009)
			continue
		var small := j%4!=0
		put("Brush0" if small else "Brush2",p,rng.randf_range(.56,1.42),-.024)
		if j%9==0: put("Cap1",p,rng.randf_range(.14,.4))
		if j%6==0 or (p.distance_to(Vector2(16,44))<11 and j%2==0):
			var tint := Color("69ffe4") if j%4==0 else (Color("ff93ba") if p.y< -29 else Color("ffe680"))
			light(p,rng.randf_range(.65,2.9),tint,rng.randf_range(.61,1.27),rng.randf_range(.54,1.58))
	for n in 50:
		var x := corner.x+rng.randf()*24
		if x< -49 or absf(x+3)<3 or absf(x-4)<4 or absf(x-24)<2 or absf(x-50)<4: continue
		var sign_y := 1. if n%2 else -1.
		var p := Vector2(x,L.channel(x)+sign_y*L.width(x)*rng.randf_range(2.89,3.52))
		if not area.has_point(p): continue
		put("Rock",p,rng.randf_range(.34,1.06),-.22)
		if n%3:
			p.y -= sign_y*1.43
			put("Pad",p,rng.randf_range(.58,1.09),-.29-ground(p))
	# Broken cliff silhouettes at the spring, lookout and downstream narrows.
	for n in 48:
		var p := corner+Vector2(rng.randf(),rng.randf())*24.
		var wall := absf(p.x)>67 or p.y< -53 or (p.y>61 and absf(p.x)>11)
		if p.x< -54 and absf(p.y+16)<9: wall=true
		if p.distance_to(Vector2(57,-46))<11: continue
		if not wall or (p.x>55 and absf(p.y-L.channel(p.x))<5.1): continue
		put("Rock",p,rng.randf_range(2.2,4.7),-1.,Vector3(1.,rng.randf_range(1.1,2.3),1.))
	# Store transforms, not GPU buffers. A headless renderer cannot read a
	# MultiMesh buffer back, so baking must not depend on a graphics context.
	for id in stock:
		var packed := PackedFloat32Array()
		for pose: Transform3D in stock[id]:
			var b := pose.basis
			var v3 := pose.origin
			packed.append_array([b.x.x,b.y.x,b.z.x,v3.x,b.x.y,b.y.y,b.z.y,v3.y,b.x.z,b.y.z,b.z.z,v3.z])
			if id=="fly":
				var idx := 2*int(packed.size()/20)
				for c in [sparks[idx],sparks[idx+1]]:
					packed.append_array([c.r,c.g,c.b,c.a])
		tile.set_meta(id,packed)
	tile.set_meta("trunks",trunks)
	save(tile,L.tile_name(key))

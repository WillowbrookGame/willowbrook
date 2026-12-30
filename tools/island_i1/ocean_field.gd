extends RefCounted
## O6 uses exactly one chart in both viewports. The compact samples are
## resident so neither the swimmer nor camera can outrun the tile renderer.
const SIZE:=32
const N:=17
const CAP_CM := -8
const BED_OFFSET := .055
var cfg:Dictionary
var mask:PackedByteArray
var bed:PackedByteArray
var original:PackedByteArray
var frame:Transform3D
var layers:={}
var mount_root:Node3D
var material:Material
var cursor:=Vector2i(-9999,-9999)
var queue:Array[Vector2i]=[]
var home:=false
var count:=0
var drops:=0

func setup(cache:Dictionary) -> void:
	if not cache.has("ocean_grid"):
		var file:=load("res://ocean_grid.json") as JSON
		var d:Dictionary=file.data.duplicate()
		for k in ["hw","hh","hx","hz","nw","nh","nx","nz"]: d[k]=int(d[k])
		for k in ["mask","original","bed"]:
			var length:int=d.nw*d.nh if k=="mask" else d.hw*d.hh*(2 if k=="bed" else 1)
			d[k]=Marshalls.base64_to_raw(d[k]).decompress(length,FileAccess.COMPRESSION_DEFLATE)
			assert(d[k].size()==length)
		cache.ocean_grid=d
	cfg=cache.ocean_grid
	mask=cfg.mask
	bed=cfg.bed
	original=cfg.original
	frame=Transform3D(Basis(Vector3.UP,-deg_to_rad(cfg.reef[2])),Vector3(cfg.reef[0],-.16,cfg.reef[1]))

func water(p:Vector3) -> int:
	var i:int=roundi(p.x)-cfg.nx
	var j:int=roundi(p.z)-cfg.nz
	if i<0 or j<0 or i>=cfg.nw or j>=cfg.nh: return 0
	return mask[j*cfg.nw+i]

# Only surveyed beach cells allow a walking stance. The avatar can
# stand up without pushing the network swimmer above the surface.
func wade_floor(town:Vector3) -> float:
	if water(town)!=3: return -100.
	return floor_y(frame.affine_inverse()*town)

func move(before:Vector3,goal:Vector3) -> Vector3:
	if water(goal): return goal
	if water(Vector3(before.x,goal.y,goal.z)): return Vector3(before.x,goal.y,goal.z)
	if water(Vector3(goal.x,goal.y,before.z)): return Vector3(goal.x,goal.y,before.z)
	return Vector3(before.x,goal.y,before.z)

# The survey blocks the floating disk for surface navigation. Its bottom
# has open water, including the observation pane. Keep the adjoining
# jetty solid and leave the ladder cells open all the way to the air.
func _under_deck(town:Vector3) -> bool:
	var ladder:Array=cfg.ladders.reef
	var x:=town.x-float(ladder[0])
	var z:=town.z-float(ladder[1])+8.
	return x*x+z*z<8.5*8.5

func limit(before:Vector3,goal:Vector3) -> Vector3:
	var town:=frame*goal
	if water(town): return goal
	if _under_deck(town) and (goal.y<=-1.4 or before.y<=-1.4):
		goal.y=minf(goal.y,-1.4)
		return goal
	var slide:=move(frame*before,town)
	if not water(slide) and _under_deck(slide): return before
	return frame.affine_inverse()*slide

func _index(x:int,z:int) -> int:
	return ((z-cfg.hz)>>1)*cfg.hw+((x-cfg.hx)>>1)

func old(p:Vector3) -> bool:
	return original[_index(floori(p.x),floori(p.z))]!=0

func floor_y(p:Vector3) -> float:
	var x:=floori(p.x*.5)*2
	var z:=floori(p.z*.5)*2
	var k:=_index(x,z)
	var u:=(p.x-x)*.5
	var v:=(p.z-z)*.5
	var stride:int=cfg.hw
	var middle:int=k+(1 if u>v else stride)
	return .01*(bed.decode_s16(2*k)*(1.-maxf(u,v))+bed.decode_s16(2*middle)*absf(u-v)+bed.decode_s16(2*(k+stride+1))*minf(u,v))

func start(root:Node3D,mat:Material,top:bool) -> void:
	mount_root=root
	material=mat
	home=top

# Clip the continuous chart plane, rather than lowering just the dry corners.
# Reuse a cut within a tile. Order the endpoints by grid index so adjacent
# tiles compute identical vertices even when the shared edge runs backwards.
class ShoreCut:
	var heights := PackedInt32Array()
	var cache := {}
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	func cut(i: int, j: int) -> int:
		if heights[i] == CAP_CM: return i
		if heights[j] == CAP_CM: return j
		var a := mini(i, j)
		var b := maxi(i, j)
		var key := a * N * N + b
		if cache.has(key): return cache[key]
		var t := float(CAP_CM - heights[a]) / (heights[b] - heights[a])
		var at := verts[a].lerp(verts[b], t)
		at.y = CAP_CM * .01 - BED_OFFSET
		var id := verts.size()
		cache[key] = id
		verts.append(at)
		colors.append(colors[a].lerp(colors[b], t))
		normals.append(normals[a].lerp(normals[b], t).normalized())
		return id

	func triangle(a: int, b: int, c: int) -> void:
		var x := heights[a] - CAP_CM
		var y := heights[b] - CAP_CM
		var z := heights[c] - CAP_CM
		if (x >= 0 and y >= 0 and z >= 0) or (x <= 0 and y <= 0 and z <= 0):
			indices.append_array(PackedInt32Array([a,b,c]))
		elif x * y <= 0 and x * z <= 0 and x != 0:
			split(a, b, c)
		elif y * z <= 0 and y * x <= 0 and y != 0:
			split(b, c, a)
		else:
			split(c, a, b)

	func split(a: int, b: int, c: int) -> void:
		# A lies on one side. Preserve winding and skip zero-area pieces
		# if B or C is already on the cap.
		var u := cut(a, b)
		var v := cut(a, c)
		indices.append_array(PackedInt32Array([a,u,v]))
		if u != b: indices.append_array(PackedInt32Array([u,b,c]))
		if v != c: indices.append_array(PackedInt32Array([u,c,v]))


func _tile(key:Vector2i) -> void:
	count+=1
	var verts:=PackedVector3Array()
	var colors:=PackedColorArray()
	var normals:=PackedVector3Array()
	var indices:=PackedInt32Array()
	var heights:=PackedInt32Array()
	var has_land := false
	var has_sea := false
	for j in N:
		for i in N:
			var x:=key.x*SIZE+i*2
			var z:=key.y*SIZE+j*2
			var k:=_index(x,z)
			var cm := bed.decode_s16(2*k)
			heights.append(cm)
			has_land = has_land or cm > CAP_CM
			has_sea = has_sea or cm < CAP_CM
			var y:=.01*cm
			# Positive chart heights are shore barriers, not visible terrain.
			# Let the actual beach own the dry surface above this tile.
			verts.append(Vector3(x,mini(cm,CAP_CM)*.01-BED_OFFSET,z))
			var tone:=Color("ead19a").lerp(Color("619292"),smoothstep(3.,18.,-y))
			var slope:=Vector3(bed.decode_s16(2*(k-1))-bed.decode_s16(2*(k+1)),400.,bed.decode_s16(2*(k-cfg.hw))-bed.decode_s16(2*(k+cfg.hw))).normalized()
			if slope.y<.9: tone=tone.lerp(Color("657b88"),.68)
			colors.append(tone.lightened(.035*(1.+sin(x*2.16+z*3.77))).srgb_to_linear())
			normals.append(slope)
			if i==N-1 or j==N-1 or (original[k] and (not home or (x>=-64 and x<128 and z>=-84 and z<108))): continue
			var a:=j*N+i
			indices.append_array(PackedInt32Array([a,a+1,a+N+1,a,a+N+1,a+N]))
	if not indices:
		layers[key]=null
		return
	if has_land and has_sea:
		# Ordinary ocean tiles use the original single pass.
		var shore := ShoreCut.new()
		shore.heights = heights
		shore.verts = verts
		shore.normals = normals
		shore.colors = colors
		for i in range(0, indices.size(), 3):
			shore.triangle(indices[i], indices[i+1], indices[i+2])
		indices = shore.indices
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var tile:=MeshInstance3D.new()
	tile.mesh=mesh
	tile.material_override=material
	tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers[key]=tile
	mount_root.add_child(tile)

# The walker's next follow() rebuilds only the tiles at the arrival point.
func suspend_tiles() -> void:
	for tile in layers.values():
		if tile: tile.queue_free()
	drops+=layers.size()
	layers.clear()
	queue.clear()
	cursor=Vector2i(-9999,-9999)

func follow(at:Vector3) -> void:
	var focus:=Vector2i(floori(at.x/SIZE),floori(at.z/SIZE))
	if focus!=cursor:
		cursor=focus
		queue.clear()
		var radius:=1 if home else 2
		for key:Vector2i in layers.keys():
			if absi(key.x-focus.x)<=radius and absi(key.y-focus.y)<=radius: continue
			if layers[key]: layers[key].queue_free()
			layers.erase(key)
			drops+=1
		for j in range(-radius,radius+1):
			for i in range(-radius,radius+1):
				var target:=focus+Vector2i(i,j)
				if not layers.has(target): queue.append(target)
		queue.sort_custom(func(a,b): return a.distance_squared_to(focus)<b.distance_squared_to(focus))
		if not layers.has(focus): _tile(queue.pop_front())
	if not queue.is_empty(): _tile(queue.pop_front())

func clip_eye(diver:Vector3,eye:Vector3) -> Vector3:
	var p:=eye
	if not water(frame*eye):
		for j in range(1,9):
			p=eye.lerp(diver,j*.11)
			if water(frame*p): break
	p.y=maxf(p.y,floor_y(p)+.36)
	return p

func clip_town_eye(pivot:Vector3,eye:Vector3) -> Vector3:
	if water(eye): return eye
	for j in range(1,8):
		var p:=eye.lerp(pivot,j*.11)
		if water(p): return p+Vector3.UP*.28
	return pivot+Vector3.UP*.6

func ladders(v,parent:Node3D=null) -> void:
	if not parent: parent=v
	for id in ["home","snow","lantern"]:
		add_ladder(v,parent,id)

func add_ladder(v,parent: Node3D,id: String,origin:=Vector3.ZERO) -> void:
	var xy:Array=cfg.ladders[id]
	var rail:=Node3D.new()
	parent.add_child(rail)
	rail.position=Vector3(xy[0],0,xy[1])-origin
	rail.rotation.y=-deg_to_rad(35.) if id=="snow" else (0. if id=="lantern" else PI)
	for side in [-.58,.58]:
		v.box(rail,Vector3(side,-.15,1.36),Vector3(.11,2.94,.11),Color("f8b84e"))
		v.box(rail,Vector3(side,1.27,1.7),Vector3(.11,.11,.8),Color("f8b84e"))
	for j in 5:
		v.box(rail,Vector3(0,.28-.4*j,1.36),Vector3(1.23,.1,.19),Color("fdf0ca"))
	for mesh in rail.get_children(): mesh.visibility_range_end=76.

# Keep the beach proxy separate from the other islands. The detailed
# coast uses Town coordinates under this same inverse Reef transform.
var coast_root:Node3D
var far_beach:Node3D

func coast_range(at:Vector3) -> float:
	# From the charter ladder the waterfront extends well beyond the normal
	# underwater clip distance. Only widen it for a surfaced approach.
	var eye:=frame*at
	var distance:=Vector2(eye.x+5.,eye.z-122.).length()
	return lerpf(142.,72.,smoothstep(105.,155.,distance))

func scenery(v,art:Node3D) -> void:
	# Borrow the existing far views. The town, rally and charter simulations
	# stay asleep while the diver owns the camera.
	var island:=Node3D.new()
	art.add_child(island)
	island.transform=frame.affine_inverse()
	coast_root=island
	far_beach=Node3D.new()
	island.add_child(far_beach)
	ladders(v,island)
	# Near docks are normally built by the walking simulation. Keep their
	# silhouettes at the same height so the exit is visible from below.
	var docks:=Node3D.new()
	island.add_child(docks)
	v.box(docks,Vector3(94,.23,422.5),Vector3(5,.26,17),Color("b57845"))
	for z in range(414,431,4):
		for side in [-1,1]:
			v.box(docks,Vector3(94+side*2.32,-.48,z+.25),Vector3(.32,3.6,.32),Color("835336"))
	var snow:=Node3D.new()
	docks.add_child(snow)
	snow.position=Vector3(cfg.snow[0],4.34,cfg.snow[1])
	snow.rotation.y=-deg_to_rad(cfg.snow[2])
	v.box(snow,Vector3(-39.4,-4.17,-143),Vector3(3.2,.26,10),Color("b57845"))
	v.box(snow,Vector3(-35,-4.34,-136),Vector3(22,.6,4),Color("b57845"))
	v.box(snow,Vector3(-35,-4.34,-128),Vector3(4,.6,13),Color("b57845"))
	for mesh:MeshInstance3D in docks.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end=100.
	# The coast stream omits the charter pier. Borrow only its static deck,
	# never the moored boat or the walking collider alongside it.
	for source in [v.offshore,v.charter_deck,v.ridge,v.stops.lantern.root]:
		for mesh:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			if not mesh.mesh: continue
			var item:=MeshInstance3D.new()
			item.mesh=mesh.mesh
			item.material_override=mesh.material_override
			item.transform=mesh.global_transform
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.visibility_range_end=125.
			if source==v.offshore: far_beach.add_child(item)
			else: island.add_child(item)

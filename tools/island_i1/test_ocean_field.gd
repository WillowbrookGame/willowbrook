extends SceneTree
## Run headless in the connected stage. Check the chart independently of
## the tessellator, including the deliberate cap and visual separation.
func _init():
	call_deferred("_run")

func _run():
	var field=load("res://ocean_field.gd").new()
	field.setup({})
	var host:=Node3D.new()
	root.add_child(host)
	field.start(host,StandardMaterial3D.new(),false)
	var tested:=0
	var tiles:=0
	var joints:=0
	var worst:=0.
	var walls:={}
	var wet:=0
	var capped:=0
	var cut_joints:=0
	var extra_vertices:=0
	var times:=[]
	var worst_area:=0.
	var cuts:={}
	var probes:={}

	var ladder:=Vector3(field.cfg.ladders.reef[0],-.16,field.cfg.ladders.reef[1])
	var inv:Transform3D=field.frame.affine_inverse()
	if absf((inv*ladder).y)>.00001 or (field.frame*(inv*ladder)).distance_to(ladder)>.0001:
		quit(5)
		return
	var camera := Transform3D(Basis.from_euler(Vector3(-.32,1.4,.01)),ladder+Vector3(3,5,-2))
	var velocity := Vector3(2.6,-.7,4.4)
	var view: Transform3D = field.frame*(inv*camera)
	var target: Vector3 = camera*Vector3(0,0,-8)
	if not view.basis.is_equal_approx(camera.basis) or view.origin.distance_to(camera.origin)>.0001 or (view*Vector3(0,0,-8)).distance_to(target)>.0001 or not (field.frame.basis*(inv.basis*velocity)).is_equal_approx(velocity):
		quit(10)
		return
	var deck := inv*(ladder+Vector3(0,-2,-8))
	var below: Vector3 = field.limit(deck,deck+Vector3.UP*2.)
	var eye: Vector3 = field.clip_eye(inv*ladder,inv*ladder+Vector3.DOWN*50.)
	if absf(below.y+1.4)>.0001 or eye.y<field.floor_y(eye)+.359:
		quit(11)
		return
	if not _check_sand(field):
		quit(12)
		return
	for probe in [Vector3(6,-.16,142.56),Vector3(-48.38093,-.16,142.598)]:
		var local:Vector3=inv*probe
		probes[Vector2i(floori(local.x/32.),floori(local.z/32.))]=local
		if field.water(probe)!=3 or field.wade_floor(probe)<=-1.13:
			quit(6)
			return
	for z in range(-31,18):
		for x in range(-25,19):
			var tile:=Vector2i(x,z)
			var here:=Vector3(x*32+16,0,z*32+16)
			var world:Vector3=field.frame*here
			if world.x< -725 or world.z<25 or world.x>360 or world.z>1170:continue
			var begin:=Time.get_ticks_usec()
			field._tile(tile)
			times.append(Time.get_ticks_usec()-begin)
			var node=field.layers[tile]
			if not node: continue
			tiles+=1
			var mesh=node.mesh.surface_get_arrays(0)
			var verts:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=mesh[Mesh.ARRAY_INDEX]
			var normals:PackedVector3Array=mesh[Mesh.ARRAY_NORMAL]
			if probes.has(tile):
				var hit:Vector3=probes[tile]
				for q in range(0,indices.size(),3):
					var surface=Geometry3D.ray_intersects_triangle(Vector3(hit.x,2.,hit.z),Vector3.DOWN,
						verts[indices[q]],verts[indices[q+1]],verts[indices[q+2]])
					if surface!=null:
						var error:float=absf(surface.y+.055-field.floor_y(hit))
						print("beach ",field.frame*hit," error_m ",error)
						worst=maxf(worst,error)
						probes.erase(tile)
						break
			var area:=0.
			var expected:=0.
			extra_vertices+=verts.size()-289
			for i in verts.size():
				var v:=verts[i]
				if i<289 and i%17<16 and i<272 and not field.old(v): expected+=4.
				if not normals[i].is_normalized() or normals[i].y<=0.:
					quit(7)
					return
				if v.x==x*32 or v.x==(x+1)*32 or v.z==z*32 or v.z==(z+1)*32:
					var key:=Vector2(v.x,v.z)
					if i>=289: cuts[key]=cuts.get(key,0)+1
					if walls.has(key):
						if not is_equal_approx(walls[key][0],v.y) or not normals[i].is_equal_approx(walls[key][1]):
							quit(2)
							return
						joints+=1
						if i>=289: cut_joints+=1
					walls[key]=[v.y,normals[i]]
			for i in range(0,indices.size(),3):
				var a:=verts[indices[i]]
				var b:=verts[indices[i+1]]
				var c:=verts[indices[i+2]]
				var twice:=(b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z)
				if twice<=0.:
					quit(8)
					return
				area+=twice*.5
				# Average in scalar precision before projecting onto the chart.
				var p:=Vector3((a.x+b.x+c.x)/3.,0.,(a.z+b.z+c.z)/3.)
				var raw:float=field.floor_y(p)
				var drawn:=(a.y+b.y+c.y)/3.+.055
				if raw<=-.08: wet+=1
				else: capped+=1
				worst=maxf(worst,absf(drawn-minf(raw,-.08)))
				tested+=1
			worst_area=maxf(worst_area,absf(expected-area))
			node.free()
	field.layers.clear()
	for p in [Vector3(-65,-3,63),Vector3(-63,-3,65),Vector3(-65,-3,63),Vector3(-100,-12,31)]:
		for n in 30:field.follow(p)
		if field.layers.size()!=25:
			quit(3)
			return
		await process_frame
	if not probes.is_empty() or cuts.values().has(1):
		print("Unpaired boundary samples ",cuts.values().count(1)," missed probes ",probes.size())
		quit(9)
		return
	times.sort()
	print(JSON.stringify({"render_tiles":tiles,"edge_vertices":joints,"cut_joints":cut_joints,
		"triangle_centers":tested,"wet":wet,"capped":capped,"extra_vertices":extra_vertices,
		"max_error_m":worst,"max_area_error_m2":worst_area,"resident":field.layers.size(),
		"tile_us_p50":times[times.size()/2],"tile_us_p95":times[int(times.size()*.95)],"tile_us_max":times.back()}))
	quit(0 if worst<.001 and worst_area<.001 and joints>20000 and cut_joints>0 and wet>200000 and capped>0 else 4)

# Measure the second layer too. The flat island used to mask the feet even
# with a geometrically correct bed. Probe the actual streamed sand asset.
func _check_sand(field) -> bool:
	var scene := (load("res://game/ferry_art/IslandSand.scn") as PackedScene).instantiate()
	var sand := scene.get_node("Sand") as MeshInstance3D
	var original := sand.mesh.get_faces()
	var wet := load("res://connected_coast.gd").sea_sand(sand.mesh).get_faces() as PackedVector3Array
	var ok := original == sand.mesh.get_faces()
	var hidden := 0.
	var samples := 0
	for x in [-48.38093,6.]:
		for step in range(0,46):
			var at := Vector3(x,-.16,142.5+.04*step)
			var feet: float = field.wade_floor(at)-.16
			if feet < -1.45: continue
			var ray := Vector3(-5.-x,1.,144.-at.z)
			for i in range(0,wet.size(),3):
				var hit = Geometry3D.ray_intersects_triangle(ray,Vector3.DOWN,wet[i],wet[i+1],wet[i+2])
				if hit != null:
					hidden = maxf(hidden,hit.y-feet)
					samples+=1
	for i in range(0,wet.size(),3):
		var normal := (wet[i+1]-wet[i]).cross(wet[i+2]-wet[i])
		if normal.y>.00001: ok=false
	var worst_at := Vector3.ZERO
	var sweep := 0
	for i in range(0,wet.size(),3):
		var a := wet[i]
		var b := wet[i+1]
		var c := wet[i+2]
		if minf(a.y,minf(b.y,c.y))>-.001: continue
		var steps := maxi(1,ceili(maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))*20.))
		for j in range(steps+1):
			for k in range(steps-j+1):
				var p := a+((b-a)*j+(c-a)*k)/steps
				var town := Vector3(-5.-p.x,p.y,144.-p.z)
				var feet: float = field.wade_floor(town)-.16
				if feet < -1.44: continue
				sweep+=1
				if town.y > feet+hidden:
					hidden=town.y-feet
					worst_at=town
	print("Rim samples ",sweep," worst at ",worst_at)
	print("Wet sand contacts ",samples," buried_m ",hidden," faces ",wet.size()/3," winding ",ok)
	scene.free()
	return ok and samples>0 and sweep>50000 and hidden<.001

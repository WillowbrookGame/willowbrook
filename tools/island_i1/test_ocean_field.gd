extends SceneTree
## Run headless in an O6 stage. Check generated vertices against the actual
## movement sampler, then cross tile corners and reverse without losing ground.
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
	for z in range(-31,18):
		for x in range(-25,19):
			var tile:=Vector2i(x,z)
			var here:=Vector3(x*32+16,0,z*32+16)
			var world:Vector3=field.frame*here
			if world.x< -725 or world.z<25 or world.x>360 or world.z>1170:continue
			field._tile(tile)
			var node=field.layers[tile]
			if not node: continue
			tiles+=1
			var mesh=node.mesh.surface_get_arrays(0)
			var verts:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=mesh[Mesh.ARRAY_INDEX]
			for i in verts.size():
				var v:=verts[i]
				if i%17 in [0,16] or i<17 or i>=272:
					var key:=Vector2i(int(v.x),int(v.z))
					if walls.has(key):
						if not is_equal_approx(walls[key],v.y):
							quit(2)
							return
						joints+=1
					walls[key]=v.y
			for i in range(0,indices.size(),3):
				var p:Vector3=(verts[indices[i]]+verts[indices[i+1]]+verts[indices[i+2]])/3.
				var delta:float=absf(p.y+.055-field.floor_y(p))
				worst=maxf(worst,delta)
				tested+=1
			node.free()
	field.layers.clear()
	for p in [Vector3(-65,-3,63),Vector3(-63,-3,65),Vector3(-65,-3,63),Vector3(-100,-12,31)]:
		for n in 30:field.follow(p)
		if field.layers.size()!=25:
			quit(3)
			return
		await process_frame
	print(JSON.stringify({"render_tiles":tiles,"edge_vertices":joints,"triangle_centers":tested,"max_error_m":worst,"resident":field.layers.size(),"created":field.count-tiles,"released":field.drops}))
	quit(0 if worst<.001 and joints>20000 and tested>200000 else 4)

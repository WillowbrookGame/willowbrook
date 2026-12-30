extends SceneTree
## Offline only. Run against a staged, imported voyage project with survey and routes.
## Store water-filtered linear color premultiplied by visibility. No live Reef nodes.
const SIZE := Vector2i(1024,1536)
# The two regions meet in deep water. Give coral four times the linear
# resolution of the larger, gently changing southern sand and ice shelves.
const NORTH := Vector2(-184,48)
const SOUTH := Vector2(-640,368)
const SPLIT := 960
const DETAIL := 3.
const SHELF := .75
const KIT := "res://game/scuba/reef_kit/"
var seabed := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
var depth := PackedFloat32Array()
var noise := FastNoiseLite.new()
var chart: Dictionary

func read(id: String):
	return JSON.parse_string(FileAccess.get_file_as_string("res://"+id+".json"))

func point(pair: Array) -> Vector2:
	return Vector2(pair[0],pair[1])

func place(p: Vector2,pose: Array) -> Vector2:
	return point(pose)+p.rotated(deg_to_rad(pose[2]))

func tint(x: int,y: int,c: Color,a: float) -> void:
	if a > seabed.get_pixel(x,y).a:
		seabed.set_pixel(x,y,Color(c.r*a,c.g*a,c.b*a,a))

# Land without a submerged mesh gets an irregular sand apron measured
# from its real outline. Distance is for appearance only, never collision.
func bank(a: Vector2,b: Vector2,radius := 0.0) -> void:
	var north := a.y<SOUTH.y
	var scale := DETAIL if north else SHELF
	var origin := NORTH if north else SOUTH-Vector2(0,SPLIT/SHELF)
	var margin := Vector2.ONE*(radius+40.)
	var lo := Vector2i(((a.min(b)-margin-origin)*scale).floor()).max(Vector2i(0,0 if north else SPLIT))
	var hi := Vector2i(((a.max(b)+margin-origin)*scale).ceil()).min(Vector2i(SIZE.x,SPLIT if north else SIZE.y))
	for y in range(lo.y,hi.y):
		for x in range(lo.x,hi.x):
			var p := origin+(Vector2(x,y)+Vector2.ONE*.5)/scale
			var near := a if a==b else Geometry2D.get_closest_point_to_segment(p,a,b)
			var d := p.distance_to(near)-radius
			var i := y*SIZE.x+x
			if d<depth[i]: depth[i] = d

func coast() -> void:
	var beach: Array = read("coast")
	for i in beach.size(): bank(point(beach[i-1]),point(beach[i]))
	for island in read("voyage_ports").islands:
		# A floating deck has no shoreline. Keep the Reef visible below it.
		if island.shape=="platform": continue
		var center := point(island.center)
		bank(center,center,island.radius)
	var survey: Dictionary = read("survey")
	var basin: Dictionary = read("voyage_basin")
	var omit: Array = read("routes").omit+basin.runwayOmissions
	for i in survey.peaks.size():
		var peak: Array = survey.peaks[i]
		if float(i) not in omit:
			var p := place(point(peak),chart.snow)
			bank(p,p,peak[2])
	for floe in survey.floes:
		var p := place(point(floe),chart.snow)
		bank(p,p,floe[2])
	for i in basin.rim.size():
		bank(place(point(basin.rim[i-1]),chart.snow),place(point(basin.rim[i]),chart.snow))
	for i in depth.size():
		var d := depth[i]
		if d>39.: continue
		var x := i%SIZE.x
		@warning_ignore("integer_division")
		var y := i/SIZE.x
		var grain := noise.get_noise_2d(x*5,y*5)
		var tide := noise.get_noise_2d(x,y)
		var edge := maxf(0.,d+8.*tide+2.*grain)
		var grass := smoothstep(.23,.55,noise.get_noise_2d(x*2,y*2)+grain*.31)*smoothstep(1.,8.,edge)
		var sand := Color(.68,.85,.56) if y<SPLIT+170 else Color(.54,.88,.92)
		var c := sand.lerp(Color(.06,.64,.57),smoothstep(0.,21.,edge))
		c = c.lerp(Color(.016,.21,.18),grass)
		tint(x,y,c*(.93+.14*grain+.06*sin(edge*3.+grain)),.84*(1.-smoothstep(2.,32.,edge)))

# Rasterize just the uppermost visible triangles of each static shallow sector.
# Clip the broad sand sheet softly inside its edges so it never draws a rectangle.
func project(mesh: Mesh, transform: Transform3D, sand: bool) -> void:
	var a := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = transform*a[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var points := PackedVector2Array()
	for v in vertices:
		points.append((place(Vector2(v.x,v.z),chart.reef)-NORTH)*DETAIL-Vector2.ONE*.5)
	for j in range(0,indices.size(),3):
		var ia := indices[j]
		var ib := indices[j+1]
		var ic := indices[j+2]
		var p := points[ia]
		var q := points[ib]
		var r := points[ic]
		var area := (q-p).cross(r-p)
		if absf(area)<.00001: continue
		var low := Vector2i(p.min(q).min(r).ceil()).max(Vector2i.ZERO)
		var high := Vector2i(p.max(q).max(r).floor()).min(Vector2i(SIZE.x-1,SPLIT-1))
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var offset := Vector2(x,y)-p
				var u := offset.cross(r-p)/area
				var v := (q-p).cross(offset)/area
				if minf(minf(u,v),1.-u-v)<-.0001: continue
				var pos := vertices[ia]*(1.-u-v)+vertices[ib]*u+vertices[ic]*v
				var i := y*SIZE.x+x
				if pos.y<=-depth[i]: continue
				depth[i] = -pos.y
				var weight := 1.-smoothstep(3.,16.,-pos.y)
				var c := colors[ia]
				if sand:
					var edge := minf(minf(pos.x+64.,128.-pos.x),108.-pos.z)
					var pattern := noise.get_noise_2d(x,y)
					weight *= .76*smoothstep(0.,19.,edge+pattern*8.)*(.87+.21*pattern)
					c = Color(.32,.82,.61)*(.96+.07*noise.get_noise_2d(x*5,y*5))
				else:
					c = Color(.014,.135,.17)+c*Color(.76,.68,.64)
				# Fade the last faint deep rocks before the atlas scale changes.
				tint(x,y,c,weight*smoothstep(0.,6.,float(SPLIT-1-y)))

func _initialize() -> void:
	chart = read("geography")
	noise.seed = 722
	noise.frequency = .055
	depth.resize(SIZE.x*SIZE.y)
	depth.fill(50.)
	coast()
	depth.fill(16.)
	for group in ["sand","bay","shoals","kingdom","kingdom-gardens","sanctuary","sanctuary-gardens"]:
		var stem: String = KIT+"reef-"+group
		var files := [stem+".glb"]
		if ResourceLoader.exists(stem+".tscn"):
			var sector = load(stem+".tscn").instantiate()
			files.clear()
			for file in sector.pieces: files.append(KIT+file)
			sector.free()
		for file in files:
			var root := (load(file) as PackedScene).instantiate()
			for part: MeshInstance3D in root.find_children("*","MeshInstance3D"):
				project(part.mesh,part.transform,group=="sand")
			root.free()
	seabed.generate_mipmaps()
	var texture := ImageTexture.create_from_image(seabed)
	var result := ResourceSaver.save(texture,"res://voyage_shallows.res",ResourceSaver.FLAG_COMPRESS)
	quit(0 if result==OK else 1)

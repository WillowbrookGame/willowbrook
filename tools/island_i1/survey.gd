extends SceneTree

const Course = preload("res://game/snowbell/course.gd")
const Events = preload("res://game/scuba/reef_events.gd")
const SEA := -0.16 # TownBayWater. Snowbell's local surface is -4.5, Scuba's is 0.
const LIFT := SEA + 4.5

static func in_town(pose: Array, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(pose[2])), Vector3(pose[0],y,pose[1]))

static func xyz(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func _initialize() -> void:
	var chart = JSON.parse_string(FileAccess.get_file_as_string("res://geography.json"))
	var snow := in_town(chart.snow,LIFT)
	var reef := in_town(chart.reef,SEA)
	var scan := {"sea":SEA,"snow_origin":xyz(snow.origin),"reef_origin":xyz(reef.origin),
		"reef_center":xyz(reef*Vector3(58,0,-81)),"launch":xyz(reef*Vector3(-6.8,0,22.4)),
		"spawn":xyz(reef*Vector3(0,-3.25,14.6)),"peaks":[],"floes":[],"track":[],
		"supports":[],"kestrel":[],"version":Engine.get_version_info().string}
	# Same draw order as Snowbell._harbor. Exclusions are applied after generation.
	var rng := RandomNumberGenerator.new()
	rng.seed = 783091
	for i in 510:
		rng.randf_range(-200,200)
		rng.randf_range(-207,201)
		rng.randf_range(1.5,8)
	for i in 37:
		var p := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/37)*rng.randf_range(174,238)
		var r := rng.randf_range(21,49)
		var h := rng.randf_range(26,82)
		scan.peaks.append([p.x,p.z,r,h])
	for i in 19:
		rng.randf_range(41,82)
	for i in 28:
		var p := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/28)*rng.randf_range(110,170)
		scan.floes.append([p.x,p.z,8])
	var course := Course.new()
	var n := course.frames.size()
	for i in range(0,n,3):
		var a := course.frames[i]
		var b := course.frames[(i+3)%n if i+3<n else 0]
		var t := float(i)/n
		var bridge := (t>.21 and t<.39) or (t>.675 and t<.898)
		if course.divided(i):
			scan.track.append([xyz(a.origin),xyz(b.origin),8,true])
			scan.track.append([xyz(course.fork_frame(i,true).origin),xyz(course.fork_frame(i+3,true).origin),8,true])
		else:
			scan.track.append([xyz(a.origin),xyz(b.origin),8.1 if bridge else 16.,bridge])
			if bridge and i%15==0:
				scan.supports.append(xyz(a.origin))
	for i in range(1421):
		scan.kestrel.append(xyz(reef*Events.vessel(i*.1).origin))
	var boat := (load("res://island-offshore-charter.glb") as PackedScene).instantiate() as Node3D
	boat.scale = Vector3.ONE*1.9
	var bounds := AABB()
	for part: MeshInstance3D in boat.find_children("*","MeshInstance3D",true,false):
		var xf := part.transform
		var parent := part.get_parent()
		while parent is Node3D:
			xf = parent.transform*xf
			parent = parent.get_parent()
		var piece := xf*part.get_aabb()
		bounds = bounds.merge(piece) if bounds.has_volume() else piece
	scan.hull_min = xyz(bounds.position)
	scan.hull_max = xyz(bounds.end)
	scan.hull_size = xyz(bounds.size)
	boat.free()
	var out := FileAccess.open("res://survey.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(scan,"",false,true))
	out.close()
	print("I1 survey ",scan.hull_size," ",scan.reef_center)
	quit()

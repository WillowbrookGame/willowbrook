extends Node3D
## An optional walk to Ember Camp through the first stretch of the Woods. Local -Z points through the Town arch.
## The Town floor already extends beneath the entire route. Keep its collision.
const CAMP := preload("res://game/firefly/trail_camp.gd")
var camp: CAMP
var _camp_backdrop: Node3D
const TRAIL := preload("res://game/firefly/trail.gd")
const KIT := "res://game/firefly/woodland.glb"
const BROOK := "res://game/firefly/dusk.wav"
const START := 32.0
const RELEASE := 45.0
const END := 16.0
const WIDTH := 2.65
const WOODS_GATE := Vector3(0,0,30)
enum Step { EMPTY, GROUND, TREES, DETAIL, READY, FAILED }

var stage := Step.EMPTY
var inside := false
var _town: Node3D
var _backdrop: Node3D
var _pack: PackedScene
var _fire_mesh: Mesh
var _section: Node3D
var _brook: AudioStreamPlayer
var _lights: MultiMeshInstance3D
var _paint := TRAIL.paint()
var _env: Environment
var _sun: DirectionalLight3D
var _sunlight: Color
var _ambient: Color
var _fog: Vector2
var _fog_color: Color
var _horizon: Color
var _zenith: Color
var _tint := 0.0
var _elapsed := 0.0
var _seeded := RandomNumberGenerator.new()
var _timings := {}
var _builds := 0
var _drops := 0
var _changes := 0
var _fallbacks := 0


static func full_enabled() -> bool:
	if OS.has_feature("web"):
		var query: String = JavaScriptBridge.get_interface("window").location.search
		return "woods-full=1" in query.trim_prefix("?").split("&")
	return "--woods-full" in OS.get_cmdline_user_args()


static func enabled() -> bool:
	if full_enabled(): return true
	if OS.has_feature("web"):
		var query: String = JavaScriptBridge.get_interface("window").location.search
		return "woods-trail=1" in query.trim_prefix("?").split("&")
	return "--woods-trail" in OS.get_cmdline_user_args()


func setup(town: Node3D, gate: Node3D, backdrop: Node3D, env: Environment, sun: DirectionalLight3D) -> void:
	name = "FireflyCrossing"
	_town = town
	_backdrop = backdrop
	_camp_backdrop = town.get_node("BalloonFestival").camp_backdrop
	_env = env
	_sun = sun
	_sunlight = sun.light_color
	_ambient = env.ambient_light_color
	_fog = Vector2(env.fog_density,env.fog_sky_affect)
	town.add_child(self)
	global_transform = gate.global_transform
	TRAIL.sign_at(self,Vector3(0,4.15,-.26),"Willowbrook",.0096).rotation.y = PI


# Keep the old action on late/failed preparation and beyond the bend.
func offers_travel() -> bool:
	var p := to_local(_town.player.global_position)
	if inside: return p.x > -3 and -p.z >= END-3.0 and _town.player.transform.basis.z.dot(global_basis.z)>0
	return (stage != Step.READY or not _walking()) and p.length_squared() < 3.25*3.25


func travel() -> void:
	if not inside: _fallbacks += 1
	_town._change_zone("res://game/firefly/woods.tscn")


func _walking() -> bool:
	if _town.skydive != null or (_town.town_flight != null and _town.town_flight.active()): return false
	if _town.flight_gear != null and (_town.flight_gear.flying or _town.flight_gear.falling): return false
	if _town.town_skating != null and _town.town_skating.riding: return false
	var vehicles = _town.vehicles
	return vehicles == null or not (vehicles.is_driving() or vehicles.vehicle_sitting())


# Follow the first four points of Forest._paths, relative to its gate at z=30.
static func centre(d: float) -> float:
	return -2.0 * clampf(1.0-absf(d-12.0)/6.0,0.0,1.0)


# Share the same footprint between walking and multiplayer visibility.
func _on_branch(p: Vector3) -> bool:
	return is_instance_valid(camp) and camp.step == CAMP.JOBS.size() and p.x < -2.0 and p.x >= -26.0 and is_equal_approx(CAMP.limit(p.x,-p.z),-p.z)


func constrain(previous: Vector3, next: Vector3, bounds: Vector2) -> Vector3:
	var p := to_local(next)
	var old := to_local(previous)
	# Late preparation can finish while the player is already under the arch.
	if not inside and p.z <= 0 and p.z < old.z and absf(p.x)<1.86 and _walking():
		_cross(true)
	elif inside and p.z > 0:
		_cross(false)
	if inside:
		# Use the union of the old corridor and the fork. Slide along its
		# edges without snapping a camper back onto the main path.
		if _on_branch(p): return next
		if _on_branch(old) and (p.x<centre(-p.z)-WIDTH or -p.z>END):
			p.x = maxf(-26.0,p.x)
			p.z = -CAMP.limit(p.x,-p.z)
			return to_global(p)
		p.z = maxf(p.z,-END)
		var x := centre(-p.z)
		var radius := lerpf(1.84,WIDTH,smoothstep(.25,3.0,-p.z))
		p.x = clampf(p.x,x-radius,x+radius)
		return to_global(p)
	# Outside the posts the regular Town limits still apply.
	next.x = clampf(next.x,-bounds.x,bounds.x)
	next.z = clampf(next.z,-bounds.y,bounds.y)
	return next


func _cross(entering: bool) -> void:
	inside = entering
	_changes += 1
	var key := "/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession"
	var session := get_node_or_null(key)
	if session != null:
		session.cross_trail(_town,self if entering else null)


func to_woods(sample: Dictionary) -> Dictionary:
	sample.position = WOODS_GATE + to_local(sample.position)
	sample.yaw = wrapf(sample.yaw-global_rotation.y,-PI,PI)
	return sample


func from_woods(peer: Dictionary) -> Dictionary:
	# Only show Woods visitors within the two sections that exist here.
	var p: Vector3 = peer.position-WOODS_GATE
	if not _on_branch(p) and (-p.z < 0 or -p.z > END or absf(p.x-centre(-p.z)) > WIDTH): return {}
	var copy := peer.duplicate()
	copy.position = to_global(p)
	copy.yaw = wrapf(peer.yaw+global_rotation.y,-PI,PI)
	return copy


func _process(delta: float) -> void:
	var pos: Vector3 = _town.player.global_position
	var gap := global_position.distance_squared_to(pos)
	if stage == Step.EMPTY and gap > START*START: return
	if gap > RELEASE*RELEASE:
		_release()
		return
	if stage == Step.FAILED: return
	if stage != Step.READY:
		var start := Time.get_ticks_usec()
		var job: String = ["kit","ground","trees","detail"][stage]
		_prepare()
		_timings[job] = Time.get_ticks_usec()-start
		return
	if gap < 22*22 and not is_instance_valid(camp):
		camp = CAMP.new()
		camp.position = -WOODS_GATE
		_section.add_child(camp)
		_camp_backdrop.position.x += 23.0
	if is_instance_valid(camp) and not camp.failed:
		if camp.step < CAMP.JOBS.size():
			var job: String = CAMP.JOBS[camp.step]
			var start := Time.get_ticks_usec()
			camp.prepare(_paint,_fire_mesh)
			_timings[job] = Time.get_ticks_usec()-start
		else:
			camp.update(delta,_town.player,inside)
	var amount := smoothstep(0,12.0,-to_local(pos).z) if inside else 0.0
	_blend(amount)
	_elapsed += delta
	_lights.position.y = .12*sin(_elapsed*1.4)
	_lights.position.x = .15*sin(_elapsed*.87)


func _prepare() -> void:
	# One optional job per rendered frame, even during physics catch-up.
	match stage:
		Step.EMPTY:
			_pack = load(KIT) as PackedScene
			if _pack == null:
				stage = Step.FAILED
				return
			_seeded.seed = 650
			_section = Node3D.new()
			_section.name = "FirstBend"
			add_child(_section)
			stage = Step.GROUND
		Step.GROUND:
			_ground()
			stage = Step.TREES
		Step.TREES:
			_plant(true)
			_backdrop.position.x += 19.0
			stage = Step.DETAIL
		Step.DETAIL:
			_plant(false)
			var geo := preload("res://game/zone_geometry.gd")
			geo.box(_section,"TrailPost",Vector3(-2.15,1,-17),Vector3(.18,2,.18),Color("a55b3e"))
			geo.box(_section,"TrailSign",Vector3(-2.15,1.86,-17),Vector3(3.25,.78,.2),Color("18495a"))
			# Draw the pointer with wood pieces. The Web font lacks arrow glyphs.
			TRAIL.sign_at(_section,Vector3(-1.88,1.86,-16.88),"Ember Camp",.0065)
			for side in [-1,1]:
				geo.box(_section,"Arrow",Vector3(-3.45,1.86+side*.1,-16.87),Vector3(.34,.08,.035),Color("fff4ba"))
				_section.get_child(-1).rotation.z = side*.75
			_brook = AudioStreamPlayer.new()
			_brook.stream = load(BROOK)
			_brook.volume_db = -80
			_section.add_child(_brook)
			_town.player.trail_boundary = constrain
			stage = Step.READY
			_builds += 1


func _exit_tree() -> void:
	if is_instance_valid(_brook): _brook.stop()


func _release() -> void:
	if inside: _cross(false)
	_blend(0)
	_town.player.trail_boundary = Callable()
	if stage in [Step.DETAIL,Step.READY]: _backdrop.position.x -= 19.0
	if is_instance_valid(camp):
		_camp_backdrop.position.x -= 23.0
		camp = null
	if is_instance_valid(_section): _section.queue_free()
	_fire_mesh = null
	_pack = null
	stage = Step.EMPTY
	_drops += 1


func _blend(amount: float) -> void:
	if amount == _tint: return
	var sky := _env.sky.sky_material as ShaderMaterial
	if _tint == 0.0:
		_fog_color = _env.fog_light_color
		_horizon = sky.get_shader_parameter("horizon")
		_zenith = sky.get_shader_parameter("zenith")
	sky.set_shader_parameter("horizon",_horizon.lerp(Color("e89db4"),amount))
	sky.set_shader_parameter("zenith",_zenith.lerp(Color("443f86"),amount))
	_env.fog_light_color = _fog_color.lerp(Color("7368ac"),amount)
	_tint = amount
	# Leave clock, weather palette and light energy under Town's control.
	_env.fog_density = lerpf(_fog.x,.017,amount)
	_env.fog_sky_affect = lerpf(_fog.y,.16,amount)
	_env.ambient_light_color = _ambient.lerp(Color("b3b5ff"),amount)
	_sun.light_color = _sunlight.lerp(Color("887ed8"),amount)
	if amount > 0:
		_brook.volume_db = linear_to_db(maxf(.0001,amount)) - 18
		if not _brook.playing: _brook.play()
	else:
		_brook.stop()


func _ground() -> void:
	# One coloured strip over Town's floor, matching the arch gravel at its lip.
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for d in 26:
		for x in range(-34,14):
			var i := verts.size()
			var offset := x+_seeded.randf_range(-.23,.23)
			var bend := centre(d)+smoothstep(17,25,d)*5.5
			var path := 1.0-smoothstep(1.0,2.1,absf(offset-bend))
			if offset < -1.0:
				path = maxf(path,1.0-smoothstep(1.1,2.35,absf(d-CAMP.depth(offset))))
			var grass := Color("255765").lerp(Color("418477"),_seeded.randf())
			var shade := grass.lerp(Color("a07879"),path)
			var lip := Color("649e4a").lerp(Color("d7a963"),path)
			var col := lip.lerp(shade,smoothstep(0,7,d))
			var pit := Vector2(offset+19,d-17).length()
			col = col.lerp(Color("ce743b"),.9*(1.0-smoothstep(.8,5.6,pit)))
			colors.append(col.lerp(Color("649e4a"),smoothstep(8,13,maxf(offset,-offset-21))))
			verts.append(Vector3(offset,.034,-d))
			if x>-34 and d>0: indices.append_array([i-49,i-1,i,i-49,i,i-48])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var meadow := MeshInstance3D.new()
	meadow.mesh = mesh
	meadow.material_override = _paint
	meadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_section.add_child(meadow)


func _plant(trees: bool) -> void:
	var kit := _pack.instantiate()
	if trees: _fire_mesh = kit.find_child("Flame",true,false).mesh
	var species := ["Fir0","Fir1","Rock"] if trees else ["Brush0","Brush1","Cap1","Gravel","Star"]
	for id: String in species:
		var model := kit.find_child(id,true,false) as MeshInstance3D
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = model.mesh
		batch.instance_count = 18 if trees else 42
		for i in batch.instance_count:
			var d := _seeded.randf_range(1,24)
			var side := -1.0 if i%2 else 1.0
			var offset := side*_seeded.randf_range(2.4,8.5)
			var size := _seeded.randf_range(.55,1.15)
			var height := .035
			if id.begins_with("Fir"):
				d = 2.0+2.5*(i/2)+_seeded.randf()
				offset = side*((5.35 if id=="Fir0" else 8.5)+_seeded.randf_range(-.65,.65))
				size += .18
			elif id=="Rock":
				offset = side*_seeded.randf_range(3.45,5.9)
				size *= .78
			elif id=="Cap1": size *= .38
			elif id=="Gravel":
				offset *= .19
				size *= .65
			elif id=="Star":
				height = _seeded.randf_range(.5,3.3)
				offset *= .64
				size *= .155
			# Open the side trail and frame the tents with a second treeline.
			var x := centre(d)+offset
			if x < -1.75 and absf(d-CAMP.depth(x)) < (4.4 if trees else 2.25) and id!="Star" and id!="Gravel":
				x = _seeded.randf_range(-28,-9)
				d = _seeded.randf_range(3,7) if i%4==1 else _seeded.randf_range(22,24)
			if i%6==0:
				x = _seeded.randf_range(-32,-27) if trees else _seeded.randf_range(-24,-11)
				d = _seeded.randf_range(7,23) if trees else _seeded.randf_range(7,9)
			# Keep the camera boom clear when looking left at the fork.
			if trees and x>0 and d>7 and d<21: x += 5
			if trees and x<0 and x>-12 and d>6.5 and d<21: d = 5.0 if d<12 else 23.5
			if x < -11 and x > -26 and d>12 and id!="Star":
				d = 5.5 if trees else 9.0
			var basis := Basis(Vector3.UP,_seeded.randf_range(-PI,PI)).scaled(Vector3.ONE*size)
			batch.set_instance_transform(i,Transform3D(basis,Vector3(x,height,-d)))
		var cluster := MultiMeshInstance3D.new()
		cluster.name = id
		cluster.multimesh = batch
		cluster.material_override = _paint
		cluster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_section.add_child(cluster)
		if id=="Star": _lights = cluster
	kit.free()


func stats() -> Dictionary:
	return {"stage":Step.keys()[stage],"jobs_us":_timings,"loads":_builds,"drops":_drops,
		"crossings":_changes,"fallbacks":_fallbacks,"inside":inside,
		"camp_step":camp.step if is_instance_valid(camp) else -1,
		"pets":camp.pets if is_instance_valid(camp) else 0}

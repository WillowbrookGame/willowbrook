extends Node
## The travel server flies the aircraft. Town retains its world, lens, clock
## and walker while the two airport streams prepare their landing surfaces.
const AirArt = preload("res://voyage_bay_art.gd")
const Coast = preload("res://connected_coast.gd")
const XZ := Vector3(1,0,1)
var link
var town
var camera: Camera3D
var state := {}
var stage := 0
var seated := false
var landing := ""
var reporting := ""
var next_report := -1
var next_input := 0
var root: Node3D
var plane: Node3D
var prop: Node3D
var landscape: Node3D
var peaks: MeshInstance3D
var ocean: ShaderMaterial
var shelf: Node3D
var hud
var old_far: float
var old_fov: float
var old_fog: float
var hidden: Array[Node3D] = []
var ground_mode := -1
var origin := Transform3D.IDENTITY
var blend := 0.
var target := Vector3.ZERO
var shown := Vector3.INF
var yaw := 0.
var pitch := 0.
var bank := 0.
var home_ready := false
var snow_ready := false
var check_at := 0
var landmarks := false
var waiting_exit := false

func setup(host) -> void:
	link=host
	town=host.town
	camera=town.camera
	state=link.snapshot
	old_far=camera.far
	old_fov=camera.fov
	old_fog=town.shared_world.sky.environment.fog_density
	origin=camera.global_transform
	root=town.shared_world.mount_region(&"AirRoute",Transform3D.IDENTITY)
	root.hide()
	# Preserve the departure viewpoint until the player selects a ride.
	if link.desk: link._refresh_desk()

func _send(op: String, data := {}) -> bool:
	data.type="islandTravel"
	data.op=op
	data.flight=state.air.flight
	return link.net._send_packet(data)

func receive(s: Dictionary) -> void:
	state=s
	if s.air.pilot or s.air.rider:
		var b: Dictionary=s.air.plane
		target=Vector3(b.x,b.y,b.z)
		if not seated:
			seated=true
			_drop_desk()
	elif seated or (not link.desk and not waiting_exit):
		landing=s.port
	elif link.desk: link._refresh_desk()

func _drop_desk() -> void:
	if link.desk:
		link.desk.hide()
		link.desk.queue_free()
		link.desk=null
	link._reset_prep()
	link.controller.reset()

func _hide(node: Node3D) -> void:
	if is_instance_valid(node) and node.visible:
		hidden.append(node)
		node.hide()

func _prepare() -> void:
	match stage:
		0:
			plane=load("res://game/airfield/courier_0.glb").instantiate()
			root.add_child(plane)
			prop=load("res://game/airfield/propeller.glb").instantiate()
			plane.add_child(prop)
			prop.position=Vector3(0,1.22,1.76)
		1:
			landscape=Node3D.new()
			root.add_child(landscape)
			AirArt.new().mainland(landscape)
		2:
			peaks=Coast.skyline(root,true)
			peaks.get_node("HorizonWater").hide()
			peaks.scale=Vector3.ONE
			peaks.global_position=peaks.get_meta("origin")
			shelf=Node3D.new()
			root.add_child(shelf)
			shelf.global_transform=peaks.global_transform
			AirArt.new().snow_land(shelf,JSON.parse_string(FileAccess.get_file_as_string("res://survey.json")))
		3:
			var sea := MeshInstance3D.new()
			var mesh := PlaneMesh.new()
			mesh.size=Vector2(6200,6200)
			mesh.subdivide_width=80
			mesh.subdivide_depth=92
			sea.mesh=mesh
			var chart: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://geography.json"))
			ocean=preload("res://connected_shallows.gd").surface(chart.reef,false,true,false,true)
			sea.material_override=ocean
			sea.position=Vector3(-140,-.16,400)
			sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sea)
		4:
			hud=load("res://flight_controls.gd").new()
			add_child(hud)
			hud.setup(self)
			hud.hide()
	stage+=1

func _start_view() -> void:
	# Flight owns its aerial landmarks. The real Town must be ready again
	# when we descend to the home runway.
	if link.skyline: link.skyline.restore()
	root.show()
	hud.show()
	town.arena_avatar.hide()
	_hide(town.outdoor_pets)
	_hide(town.get_node("TownLayout/TownScenery/Waterfront/TownBayWater"))
	if link.shore:
		link.shore.field.suspend_tiles()
		for item in [link.shore.ring,link.shore.pane,link.shore.region]: _hide(item)
	_hide(link.horizon)
	_hide(link.pilot)
	camera.far=2050.
	town.shared_world.sky.environment.fog_density=.00135

func _field_art() -> void:
	var field=town.air_link.field
	if not field or ground_mode>=0: return
	var base=field.get_node("Field")
	ground_mode=base.process_mode
	# Desk pause suspends the walker. The strip still needs live collision.
	base.process_mode=Node.PROCESS_MODE_ALWAYS
	for child in field.get_children():
		if child is Node3D and child!=base: _hide(child)
	_hide(base.get_node("Plane"))

func _stage_coast() -> void:
	var ferry=town.ferry_link
	if ferry._failed: return
	if not ferry.strip or (not ferry.on_island and ferry.stage<=ferry.LAST_STAGE):
		link._prepare_coast(ferry)
		if ferry.strip:
			ferry.strip.hide()
			ferry.distant.show()
		return
	if not link.shore:
		link.shore=load("res://game/shared_beach.gd").new()
		link.add_child(link.shore)
		link.shore.setup(link)
		if not is_instance_valid(link.horizon):
			link.horizon=Coast.skyline(ferry.coast,true)
			_hide(link.horizon)
		return
	var shore=link.shore
	if shore.stage<5:
		if shore.stage>=0: shore._prepare()
		return
	if not shore.safety:
		shore.safety=load("res://game/scuba/shared_safety.gd").new()
		shore.panel.add_child(shore.safety)
		shore.safety.attach(shore)

func _landmarks(shore) -> void:
	if not landmarks:
		landmarks=true
		var lantern=load("res://game/scuba/shared_key.gd").new()
		root.add_child(lantern)
		lantern.mount(shore.key_port,link.net)
		var platform=load("res://game/scuba/shared_platform.gd").new()
		root.add_child(platform)
		platform.setup(shore.offshore+Vector3.BACK*29.)

func _solid(node: Node3D, snow: bool) -> bool:
	# Check the real walking floors, never a proxy or unrelated collider.
	var space := node.get_world_3d().direct_space_state
	var points := [Vector3(4,0,32),Vector3(4,0,30)]
	if snow: points=[Vector3(7,0,5),Vector3(8.5,0,5),Vector3(8,0,7)]
	for x in [-4,0,4]:
		for z in [-41,-21,0,21,41]: points.append(Vector3(x,0,z))
	for local in points:
		var p := node.to_global(local)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.35,p-Vector3.UP*.38,1))
		if hit.is_empty() or not node.is_ancestor_of(hit.collider) or hit.normal.y<.9 or absf(hit.position.y-p.y)>.14: return false
	return true

func _stream() -> void:
	var air=town.air_link
	var p := target
	if not seated: p=AirArt.FIELD if state.port=="home" else peaks.global_position
	var ahead: Vector3= p+Vector3.FORWARD.rotated(Vector3.UP,state.air.plane.yaw)*state.air.plane.speed*6.
	var from_home := ((p-AirArt.FIELD)*XZ).length()
	var from_snow := ((p-peaks.global_position)*XZ).length()
	if not air._ready_to_walk and not air.failed and (landing=="home" or minf(from_home,((ahead-AirArt.FIELD)*XZ).length())<390.):
		link.building_field=true
		air._advance()
	if air._ready_to_walk: _field_art()
	if not link.shore or not link.shore.safety: _stage_coast()
	var shore=link.shore
	if shore and shore.safety:
		_landmarks(shore)
		if landing=="snow" or (not seated and state.port=="snow"):
			p=shore.snow_origin
			ahead=p
			from_snow=0.
		shore._stream_snow(p,ahead,580.)
		if shore.snow:
			var snow=shore.snow
			snow.process_mode=Node.PROCESS_MODE_ALWAYS
			if snow.festival and snow.festival.prepared:
				var art=snow.festival.art
				if art.airship: art.airship.position.x=-94.+65.*cos(art.clock*.096)
			snow.visible=snow.detail_ready
		shelf.visible=not shore.snow or not shore.snow.detail_ready
	var near_home: bool= air._ready_to_walk and (from_home<350. or landing=="home")
	var near_snow: bool= shore!=null and shore.snow!=null and shore.snow.detail_ready and from_snow<450.
	if not near_home: home_ready=false
	if not near_snow: snow_ready=false
	if state.tick>=check_at:
		check_at=state.tick+9
		home_ready=near_home and _solid(air.field,false)
		snow_ready=near_snow and _solid(shore.snow,true)
	var strip := "snow" if snow_ready else ("home" if home_ready else "")
	if reporting!=strip or state.tick>=next_report:
		reporting=strip
		next_report=state.tick+10
		_send("strip",{"port":strip})
	if not root.visible: return
	ocean.set_shader_parameter("night",maxf(0.,link._bay_moon))
	var high := p.y>24. or from_home>170.
	landscape.visible=high
	town.get_node("TownLayout").visible=not high
	town.air_link.visible=from_home<410.
	var ferry=town.ferry_link
	if ferry.strip and ferry.stage>ferry.LAST_STAGE:
		var close: bool= ((p-ferry.global_position)*XZ).length()<165.
		ferry.strip.visible=close
		ferry.distant.visible=not close

func _draw(dt: float) -> void:
	var b: Dictionary=state.air.plane
	if not shown.is_finite():
		shown=target
		yaw=b.yaw
	else:
		var f := 1.-exp(-16.*dt)
		shown=shown.lerp(target,f)
		yaw=lerp_angle(yaw,b.yaw,f)
		pitch=lerpf(pitch,b.pitch,f)
		bank=lerpf(bank,b.bank,f)
	var heading := Basis(Vector3.UP,yaw)
	var tilt := heading*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,bank)
	plane.global_transform=Transform3D(tilt*Basis(Vector3.UP,PI),shown+Vector3.UP*1.22-tilt.y*1.22)
	prop.rotation.z+=dt*(10.+b.speed*1.34)
	var rise := smoothstep(4.,32.,shown.y)
	var eye := shown+heading*Vector3(0,5.1+rise*3.,11.+rise*3.)
	var shot := Transform3D(Basis.IDENTITY,eye).looking_at(shown-heading.z*6.+Vector3.UP)
	blend=minf(1.,blend+dt/.78)
	camera.fov=lerpf(old_fov,62.+smoothstep(14.5,22.5,b.speed)*8.,blend)
	camera.global_transform=origin.interpolate_with(shot,smoothstep(0.,1.,blend))

func tick(dt: float) -> void:
	link._update_bay()
	if link.desk and (link.desk.leaving or not link.choice): return
	if stage<5:
		_prepare()
		if link.desk:
			link.prep=int(stage*(link.TRAVEL_SCRIPTS.size()+link.LAST_STEP)/5.)
			link._refresh_desk()
		return
	if seated and not root.visible: _start_view()
	_stream()
	if landing:
		if landing=="snow" and snow_ready: _finish_snow()
		elif landing=="home" and home_ready and not waiting_exit:
			waiting_exit=_send("exit")
		return
	if link.desk:
		if link.boarding:
			if Time.get_ticks_msec()>link.boarding:
				link.boarding=0
				link._pick("exit")
		elif not link._choice_available(): link._pick("exit")
		elif reporting==state.port and _send(link.choice):
			link.boarding=Time.get_ticks_msec()+3000
			link._refresh_desk()
		return
	if seated:
		hud.refresh()
		_draw(dt)
		if state.air.pilot and not state.air.guided and state.air.phase=="fly" and Time.get_ticks_msec()>=next_input:
			next_input=Time.get_ticks_msec()+33
			_send("input",hud.controls())

func pad_event(event: InputEvent, down: bool) -> void:
	if hud and hud.visible: hud.pad_event(event,down)

func _release() -> void:
	_drop_desk()
	if root.visible:
		camera.fov=old_fov
		camera.far=old_far
		town.shared_world.sky.environment.fog_density=old_fog
		town.arena_avatar.show()
		town.get_node("TownLayout").show()
		town.air_link.show()
	for item in hidden:
		if is_instance_valid(item): item.show()
	if ground_mode>=0 and town.air_link.field:
		town.air_link.field.get_node("Field").process_mode=ground_mode
	root.hide()
	root.queue_free()
	if hud: hud.hide()
	link.flight=null
	queue_free()

func close_snow_desk() -> void:
	_release()
	link.shore.phase="snow"
	link._resume_walk(false)

func _finish_snow() -> void:
	var shore=link.shore
	var snow=shore.snow
	var foot: Dictionary={}
	for row in state.riders:
		if row.id==state.player: foot=row.foot
	if foot.is_empty(): return
	_release()
	if town.air_link.inside:
		town.air_link._cross(false)
		town.air_link._release()
	link.building_field=false
	var ferry=town.ferry_link
	ferry.strip.show()
	ferry.distant.hide()
	link._enter_beach(ferry)
	link._resume_walk(false)
	if not shore.body.shore_step.is_valid():
		shore.start=ferry.to_global(link.PIER)
		shore.equipped=link.net.wearing_dive_gear
		shore._take_body()
	shore.prepare_helm()
	shore.helm.receive(state)
	shore.phase="snow"
	shore.up.hide()
	shore.down.hide()
	snow.foot=Vector3(foot.x,foot.y+.06,foot.z)
	snow.heading=foot.yaw
	shore.body.global_position=snow.to_global(snow.foot)
	shore.body.velocity=Vector3.ZERO
	shore.body.reset_physics_interpolation()
	shore.point=shore.body.global_position
	town.look_pitch=-.24
	town.restore_walking_camera(snow.rotation.y+PI)
	shore.next_packet=0

func _drop_water() -> void:
	if link.shore:
		if link.shore.body.shore_step.is_valid(): link.shore.cancel()
		elif link.shore.snow: link.shore.snow.queue_free()
		link.active=true
		link.shore.release()
		link.shore=null

func finish_home() -> void:
	var boarded := seated
	_release()
	_drop_water()
	if boarded: link._land("airfield")
	else: link.cancel()

func abort() -> void:
	_release()
	_drop_water()
	link.cancel()

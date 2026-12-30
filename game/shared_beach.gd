extends Node
## Opt-in shared view for the south beach. Travel still owns the ticket,
## the dry destination and any dive credit. No local progress is stored.
const Swim = preload("res://game/scuba/animation/swim_animation.gd")
const Water = preload("res://connected_shallows.gd")
const Coast = preload("res://connected_coast.gd")
const SEA := -.16
const SPEED := 5.6
# Metres south of the island origin. Keep the fishing pier live out to its tip.
const BEACH_FAR := 38.
const BEACH_NEAR := 30.
const BEACH_MESH := "res://game/ferry_art/SwimBeach.res"
var distant_beach: MeshInstance3D
var beach_details: Array[Node3D] = []
var hidden_details: Array[Node3D] = []
var link
var town
var net
var body: CharacterBody3D
var field
var region: Node3D
var reef
var platform
var lantern
var snow
var snow_origin := Vector3.ZERO
var key_port := {}
var key_origin := Vector3.ZERO
var hunt
var mission := {}
var mission_at := 0
var use_platform: Button
var reef_script: Script
var reef_sand: PackedScene
var reef_layout: PackedScene
var reef_trial := "--shared-reef" in OS.get_cmdline_user_args()
var bay: MeshInstance3D
var sand: MeshInstance3D
var dry_mesh: Mesh
var opening := 0.
var pane: MeshInstance3D
var ring: MeshInstance3D
var filler: MeshInstance3D
var clear: ShaderMaterial
var bed: ShaderMaterial
var panel: CanvasLayer
var up: Button
var down: Button
var status: Label
var fog: Environment
var before_fog: Environment
var fog_blend := 0.
var stage := 0
var phase := ""
var equipped := false
var wading := false
var start := Vector3.ZERO
var point := Vector3.ZERO
var fingers := {}
var shore_goal := Vector3.ZERO
var restore_mask := 0
var restore_layer := 0
var offshore := Vector3.ZERO
var rescue := {}
var timeout := 0
var next_packet := 0
var stroke := false
var moon := -1.
var tween_height := 1.48
var last_input := Vector3.ZERO
var occluded := {}
var boat_bounds := {}
var helm
var safety
var gear
var dive_meter: Label
var dive_metres := 0
var charters := {}
var idle_hulls: Array = []
var berth_prop: Node3D

func setup(owner_link) -> void:
	link = owner_link
	town = link.town
	net = link.net
	body = town.player
	bay = town.get_node("TownLayout/TownScenery/Waterfront/TownBayWater")
	sand = town.ferry_link.strip.get_node("IslandSand/Sand")
	dry_mesh = sand.mesh
	if not link.coast_check:
		link.coast_check = load("res://ocean_field.gd").new()
		link.coast_check.setup({})
	field = load("res://ocean_field.gd").new()
	field.setup({"ocean_grid":link.coast_check.cfg})
	var at: Array = field.cfg.ladders.reef
	offshore = Vector3(at[0],0,at[1]-29.)
	if reef_trial:
		snow_origin=Vector3(field.cfg.snow[0],4.34,field.cfg.snow[1])
		for port in preload("res://voyage_ports.json").data.islands:
			if port.id=="lantern":
				key_port=port
				key_origin=Vector3(port.dock[0],0.,port.dock[1])
	region = town.shared_world.mount_region(&"BeachWater",field.frame)
	region.hide()
	bed = ShaderMaterial.new()
	if reef_trial:
		bed.shader = load("res://game/scuba/shared_floor.gdshader")
	else:
		bed.shader = Shader.new()
		bed.shader.code = """
shader_type spatial;
render_mode unshaded;
uniform float night = 0.;
varying vec3 local;
void vertex(){ local = VERTEX; }
void fragment(){
	float depth = smoothstep(.4,12.,-local.y);
	float bars = sin(local.x*1.74+sin(local.z*1.5+TIME*.5));
	float light = .95+.047*bars+.05*sin(local.z*3.1+local.x);
	vec3 sand = mix(COLOR.rgb*light,vec3(.035,.39,.51),.09+.79*depth);
	sand *= mix(vec3(1.),vec3(.18,.36,.66),night);
	ALBEDO = OUTPUT_IS_SRGB ? pow(sand,vec3(.4545)) : sand;
}"""
	field.start(region,bed,true)

func _surface(clear_patch: bool) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if clear_patch:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE*Water.HALF*2.
		plane.subdivide_width = 20
		plane.subdivide_depth = 20
		item.mesh = plane
		clear = Water.surface(field.cfg.reef,true,true,true)
		clear.set_shader_parameter("opening",1.)
		item.material_override = clear
	else:
		item.mesh = Water.new()._ring()
		item.material_override = link._bay
	town.shared_world.add_child(item)
	item.hide()
	return item

func _button(text: String, offset: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",23)
	panel.add_child(b)
	b.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	b.offset_left = -147.
	b.offset_right = -23.
	b.offset_top = offset
	b.offset_bottom = offset+60.
	return b

func mission_input(event: InputEvent) -> bool:
	if not hunt or phase!="swim" or town._world_input_blocked(): return false
	return hunt.command(event)

func handle_input(event: InputEvent) -> bool:
	if not body.shore_step.is_valid(): return false
	if safety and safety.handle(event): return true
	if gear and gear.handle(event): return true
	if helm and helm.handle(event): return true
	if not equipped and not helm and not safety: return false
	if not event is InputEventScreenTouch: return mission_input(event)
	if fingers.has(event.index):
		if not event.pressed or event.canceled: fingers.erase(event.index)
		return true
	if event.pressed:
		if mission_input(event):
			fingers[event.index]=0
			return true
		if use_platform.is_visible_in_tree() and use_platform.get_global_rect().has_point(event.position):
			fingers[event.index]=0
			interact()
			return true
		for button in [up,down]:
			if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
				fingers[event.index] = 1 if button==up else -1
				return true
	return false

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: fingers.clear()

func _prepare() -> void:
	match stage:
		0: ring = _surface(false)
		1: pane = _surface(true)
		2:
			Coast.sea_sand(dry_mesh)
			fog = town.shared_world.sky.environment.duplicate()
		3:
			_prepare_beach_view()
			panel = CanvasLayer.new()
			panel.layer = 5
			add_child(panel)
			panel.hide()
			up = _button("Up", -77.)
			down = _button("Down", -9.)
			use_platform = _button("", -156.)
			use_platform.offset_left = -259.
			use_platform.hide()
			use_platform.pressed.connect(interact)
			status = Label.new()
			panel.add_child(status)
			status.set_anchors_preset(Control.PRESET_CENTER_TOP)
			status.offset_left = -160
			status.offset_top = 60
			status.add_theme_font_size_override("font_size",22)
			status.add_theme_color_override("font_outline_color",Color.BLACK)
			status.add_theme_constant_override("outline_size",5)
			if reef_trial:
				dive_meter=status.duplicate()
				panel.add_child(dive_meter)
				dive_meter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
				dive_meter.offset_left=-288.
				dive_meter.offset_right=-24.
				dive_meter.offset_top=94.
				dive_meter.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
				dive_meter.hide()
		4:
			if not town.arena_animation.has_animation(Swim.STROKE):
				var clip: StringName = town.arena_animation.current_animation
				if not Swim.bind(town.arena_avatar):
					stage = -1
					return
				if clip: town.arena_animation.play(clip)
	stage += 1


func _prepare_beach_view() -> void:
	var ferry = town.ferry_link
	if not ResourceLoader.exists(BEACH_MESH): return
	var mesh := load(BEACH_MESH) as ArrayMesh
	if not mesh or mesh.get_surface_count()!=1: return
	# Keep the live sand, cove, fishing pier, hulls and collision. The
	# seabirds and small signs are omitted from the distant view.
	for path in ["FerryPier","Shoreline","IslandPromenade"]:
		var group: Node3D = ferry.strip.get_node_or_null(path)
		if not group: return
		beach_details.append(group)
	for path in ["IslandCharter","IslandServices","IslandHorizon/BeachSeabirds"]:
		var group: Node3D = ferry.coast.get_node_or_null(path)
		if not group: return
		beach_details.append(group)
	# The dock's small wayfinding pieces sit behind the island. The boat stays live.
	for child in ferry.island.get_children():
		if child is Node3D and child!=ferry.island._boat:
			beach_details.append(child)
	distant_beach = MeshInstance3D.new()
	distant_beach.name = "BeachFromSea"
	distant_beach.hide()
	distant_beach.mesh = mesh
	distant_beach.material_override = ferry.distant.mesh.surface_get_material(0)
	distant_beach.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ferry.strip.add_child(distant_beach)


func _beach_view(south: float) -> void:
	if not is_instance_valid(distant_beach): return
	if distant_beach.visible:
		if south > BEACH_NEAR: return
		distant_beach.hide()
		for group in hidden_details:
			if is_instance_valid(group): group.show()
		hidden_details.clear()
	elif south >= BEACH_FAR:
		for group in beach_details:
			if is_instance_valid(group) and group.visible:
				group.hide()
				hidden_details.append(group)
		distant_beach.show()


# The Web loader is synchronous. Read the script, sand and rest of the layout
# on different frames of the equipped swim. Keep the sand referenced until
# the layout takes ownership so its mesh isn't read twice.
func _approach_reef() -> void:
	if not reef_script:
		reef_script = load("res://game/scuba/shared_reef.gd")
	elif not reef_sand:
		reef_sand = load("res://game/scuba/reef_kit/reef-sand.glb")
	elif not reef_layout:
		reef_layout = load("res://game/scuba/reef_layout.tscn")
	elif point.z >= 154.:
		reef = reef_script.new(reef_layout)
		reef.name = "SharedReef"
		region.add_child(reef)
		_clear_reef_prep()

func _clear_reef_prep() -> void:
	reef_script = null
	reef_sand = null
	reef_layout = null

func tick(_dt: float) -> void:
	if stage < 0: return
	# Start with just the water. The island streamer owns the detail
	# nodes and the walking animation until the passenger steps ashore.
	var ferry = town.ferry_link
	var riding: bool = ferry.ride.landing != null
	if stage < 2 or (stage < 5 and not riding): _prepare()
	if timeout and Time.get_ticks_msec() > timeout:
		# Only the host knows whether an in-flight change committed.
		# Resume from its last safe checkpoint on a lost acknowledgment.
		timeout = 0
		if net._web: net._web.close()
		return
	# During the crossing only the visible passenger moves. The real
	# body stays dry at the last confirmed dock until cross_ferry.
	var p: Vector3 = ferry.ride.foot if riding else body.global_position
	if busy(): _beach_view(-town.ferry_link.to_local(p).z)
	field.follow(field.frame.affine_inverse()*p)
	if reef_trial and (equipped or helm or safety) and busy():
		dive_meter.visible=equipped and phase=="swim" and not dive_meter.text.is_empty()
		if helm: helm.refresh()
		_stream_platform()
		_stream_key()
		_stream_snow(p)
		if phase=="deck" and helm and not gear:
			gear=load("res://game/scuba/shared_gear.gd").new()
			add_child(gear)
			gear.setup(self)
		if gear:
			if phase=="deck": gear.tick()
			elif phase=="helm":
				gear.release()
				gear=null
			else: gear.change.hide()
		var action := _prompt()
		use_platform.visible = not action.is_empty()
		if use_platform.text!=action: use_platform.text=action
	if reef_trial and equipped and (phase=="swim" or (gear and gear.pose)) and not reef and point.z >= 150. and point.distance_to(key_origin)>110. and point.distance_to(snow_origin)>340.:
		_approach_reef()
	elif reef:
		# Leave a frame between mounting the sand and building the first rock.
		reef.follow(point,maxf(0.,link._bay_moon),_dt)
		_update_mission(_dt)
	if stage < 2 or (not region.visible and not field.queue.is_empty()): return
	if not region.visible:
		bay.hide()
		region.show()
		ring.show()
		pane.show()
	if is_instance_valid(link.horizon):
		if not is_instance_valid(filler):
			filler = link.horizon.get_node_or_null("HorizonWater")
			if filler: filler.hide()
		# Keep the distant island anchored while the beach owns the input.
		if busy():
			var eye: Vector3 = town.camera.global_position
			eye.y = SEA
			# Scale around the eye until the distant ridge becomes the real shoreline.
			var origin: Vector3=link.horizon.get_meta("origin")
			var factor := lerpf(1.,.35,smoothstep(340.,600.,eye.distance_to(origin)))
			link.horizon.scale=Vector3.ONE*factor
			link.horizon.global_position = eye.lerp(origin,factor)
	var center := Vector3(p.x,SEA,p.z)
	ring.global_position = center
	pane.global_position = center
	clear.set_shader_parameter("center",Vector2(p.x,p.z))
	# Fade back to the normal Town bay at the inner end of the pier.
	var goal := smoothstep(55.,61.,p.z) if riding else 1.
	opening = move_toward(opening,goal,_dt*3.)
	clear.set_shader_parameter("opening",opening)
	if moon != link._bay_moon:
		moon = link._bay_moon
		clear.set_shader_parameter("night",maxf(moon,0.))
		bed.set_shader_parameter("night",maxf(0.,moon))
	if busy() and net.world_light.active:
		link._update_bay()

func release() -> void:
	if busy(): cancel()
	if is_instance_valid(distant_beach): distant_beach.queue_free()
	if is_instance_valid(bay): bay.show()
	if is_instance_valid(filler): filler.show()
	for item in [region,ring,pane]:
		if is_instance_valid(item): item.queue_free()
	queue_free()

func ready_for_entry() -> bool:
	return stage == 5 and (region.visible or field.queue.is_empty())

func covers(p: Vector3, dir: Vector3) -> bool:
	return stage >= 0 and p.x > -51. and p.x < 11. and p.z > 137. and dir.z > .5

func busy() -> bool:
	return phase != ""

# Keep a single visitor registry. The session converts beach-local rows to
# Town once, so bring incoming Reef poses into the beach frame first.
func append_visitors(visible: Array, visitors: Array, beach: Node3D) -> void:
	var frame: Transform3D = beach.global_transform.affine_inverse()*field.frame
	if safety: safety.peer_targets.clear()
	for peer: Dictionary in visitors:
		var p := Vector3(peer.x,peer.y,peer.z)
		var wet: bool = peer.zone=="reef"
		var surface: bool = peer.get("surfaceSwim",false)
		var yaw: float = peer.yaw
		if wet:
			p = frame*p
			yaw += frame.basis.get_euler().y
			if surface: p.y -= .41 if peer.moving else .87
		if safety and peer.get("tender",false):
			var hull_pos := beach.to_global(p)
			hull_pos.y=SEA
			safety.peer_targets[peer.id]=Transform3D(Basis(Vector3.UP,yaw+beach.global_rotation.y),hull_pos)
		visible.append({"zone":"beach","id":int(peer.id),"alias":String(peer.alias),
			"character":peer.get("character","male-a"),"style":peer.get("style","-----"),
			"wornSuit":peer.get("wornSuit",""),"diveLook":peer.get("diveLook","00000"),
			"companionSpecies":peer.get("companionSpecies") if not wet else null,
			"surfaceHeight":SEA,"waterMode":("surface" if surface else "diver") if wet else "",
			"seaScooter":peer.get("seaScooter",""),"position":p,"yaw":yaw,
			"moving":peer.moving,"grounded":peer.grounded})

# The browser stays in Town while its approved server pose is in the Reef.
# Keep the latest event snapshot independently of the streamed actor.
func observe_mission(packet: Dictionary) -> void:
	if not equipped or phase!="swim" or packet.get("zone")!="reef": return
	# Match the Reef log. Only the server knows how many metres counted.
	if dive_meter and packet.has("reefMeters"):
		var goal := int(preload("res://game/scuba/dive_log.gd").RULES.data.meters)
		dive_metres=clampi(int(packet.reefMeters),0,goal)
		dive_meter.text="Ready to log!" if dive_metres==goal else "Dive log   %d / %d m" % [dive_metres,goal]
	var slot: Dictionary=packet.get("reefEvent",{})
	if slot.get("id")!="gear":
		mission={}
		return
	mission=slot
	mission_at=Time.get_ticks_msec()-int(packet.reefElapsedMs)

func _update_mission(dt: float) -> void:
	var here: Vector3=reef.to_local(point)
	var center: Array=preload("res://game/network/browser/reef_events.json").data.gear.center
	var gap:=here.distance_to(Vector3(center[0],center[1],center[2]))
	if phase!="swim" or mission.is_empty() or gap>58.:
		if hunt:
			hunt.queue_free()
			hunt=null
		if phase!="swim": mission={}
		return
	if not hunt and gap<46.:
		hunt=load("res://game/scuba/shared_hunt.gd").new()
		reef.add_child(hunt)
		hunt.attach(self)
		return
	if hunt:
		hunt.follow(dt,here,mission,(Time.get_ticks_msec()-mission_at)*.001)

# The chart frame and camera stay mounted throughout the ladder trip.
func _stream_platform() -> void:
	var gap := body.global_position.distance_to(offshore+Vector3.BACK*21.)
	# Rescue may return a crew to the Reef from beyond the streaming radius.
	if phase=="disembark" and helm and helm.state.port=="reef": gap=0.
	if not platform and gap<85.:
		platform=load("res://game/scuba/shared_platform.gd").new()
		platform.name="SharedPlatform"
		town.shared_world.add_child(platform)
		if not platform.setup(offshore+Vector3.BACK*29.):
			platform.queue_free()
			platform=null
			push_error("Platform and ocean chart disagree")
			return
	elif platform and gap>103.:
		platform.queue_free()
		platform=null
	elif platform and gap<45. and not platform.detail_ready:
		platform.add_detail()

# The host still enforces the surveyed water and coastline. All island
# destinations south of the beach now have a shared landing.
func shared_water(p: Vector3, margin:=0.) -> bool:
	return p.z>=107.+margin and not key_port.is_empty()

func _stream_snow(p: Vector3, ahead := Vector3.INF, release_at := 455.) -> void:
	var gap := minf(p.distance_to(snow_origin),ahead.distance_to(snow_origin))
	if phase=="disembark" and helm and helm.state.port=="snow": gap=0.
	if not snow and gap<395.:
		snow=load("res://game/scuba/shared_snow.gd").new()
		snow.name="Snowbell"
		town.shared_world.add_child(snow)
		snow.mount(self,snow_origin)
	elif snow and gap>release_at:
		snow.queue_free()
		snow=null
	elif snow:
		snow.stream(p)

func _stream_key() -> void:
	if key_port.is_empty(): return
	var gap := body.global_position.distance_to(key_origin)
	if phase=="disembark" and helm and helm.state.port=="lantern": gap=0.
	if not lantern and gap<235.:
		lantern=load("res://game/scuba/shared_key.gd").new()
		lantern.name="LanternKey"
		town.shared_world.add_child(lantern)
		lantern.mount(key_port,net)
	elif lantern and gap>255.:
		lantern.queue_free()
		lantern=null
	elif lantern:
		lantern.stream(field,gap)

func dock_walk():
	if phase=="snow": return snow
	return lantern if phase=="key" else platform

func prepare_helm() -> void:
	if helm: return
	helm=load("res://game/scuba/shared_helm.gd").new()
	add_child(helm)
	helm.setup(self)

func board_at_pier(state: Dictionary) -> void:
	prepare_helm()
	start=body.global_position
	equipped=net.wearing_dive_gear
	_take_body()
	helm.receive(state)

func _prompt() -> String:
	if phase=="snow" and snow and not helm.at_berth():
		var prompt: String=snow.prompt()
		if prompt=="Sky Pilot" and not helm.state.air.gate: return ""
		return prompt
	if phase=="swim":
		var port=rescue.get("exit",{}).get("port")
		if port=="lantern" and lantern and lantern.detail_ready: return "Climb ladder"
		if port=="snow" and snow and snow.detail_ready: return "Climb ladder"
	if safety and phase=="swim" and safety.near_boat: return "Board charter"
	if gear and phase=="deck":
		if gear.modal() or gear.storing: return ""
		if gear.pose: return "Finish gearing up"
		if gear.near(): return "Dive locker"
	if helm:
		var label: String=helm.prompt()
		if label or phase=="helm": return label
	if not platform: return ""
	if phase=="swim" and platform.can_climb(point): return "Climb ladder"
	if phase=="deck":
		if platform.looking: return "Look up"
		if equipped and platform.near_ladder() and helm.in_reach("reef",platform.at(platform.port.deck.ladder),2.45): return "Dive"
		if platform.near_window(): return "Look through glass"
	return ""

func interact() -> void:
	if town._world_input_blocked() or _prompt().is_empty(): return
	if helm and (phase=="helm" or (helm.at_berth() and helm.prompt())):
		helm.interact()
	elif phase=="snow":
		if snow.prompt()=="Sky Pilot":
			link.open_snow_pilot()
			return
		# Only the race activities still use the isolated view.
		_send_foot()
		link.resume_voyage(helm.state,snow.prompt(),snow.foot)
	elif gear and gear.pose: gear.finish()
	elif gear and gear.near(): gear.open()
	elif phase=="swim":
		if safety and rescue.get("exit",{}).get("port") in ["lantern","snow"]:
			safety.land_island()
			return
		if safety and safety.near_boat:
			safety.reboard()
			return
		_pose()
		if not equipped:
			if _send("stand"): _wait("landing")
		elif _send("surface"): _wait("climbing")
	elif platform.near_ladder():
		_send_foot()
		if _send("descend"): _wait("diving")
	else:
		platform.looking=not platform.looking

func _send_foot() -> void:
	var dock=dock_walk()
	_send("walk",{"x":dock.foot.x,"y":dock.foot.y,"z":dock.foot.z,"yaw":dock.heading})
	next_packet=Time.get_ticks_msec()+66

func _deck_step(dt: float, dir: Vector3) -> void:
	var before := body.global_position
	if phase in ["up_ladder","down_ladder"]:
		var climbing := phase=="up_ladder"
		body.global_position=platform.cross(dt,climbing)
		if platform.elapsed>=1.:
			phase="deck" if climbing else "swim"
			next_packet=0
			up.visible=not climbing
			down.visible=not climbing
	elif phase in ["deck","key","snow"]:
		if gear and (gear.modal() or gear.pose or gear.storing): dir=Vector3.ZERO
		var dock=dock_walk()
		var start_foot: Vector3=dock.foot
		dock.walk(dir,dt)
		var port := "snow" if phase=="snow" else ("lantern" if phase=="key" else "reef")
		var step: Vector3=helm.reconcile_walk(port,start_foot,dock.foot)
		if phase=="snow" and step!=dock.foot: body.velocity=Vector3.ZERO
		dock.foot=step
		body.global_position=dock.to_global(step)
		if phase!="deck": point=body.global_position
		if Time.get_ticks_msec()>=next_packet: _send_foot()
	if phase!="snow": body.velocity=(body.global_position-before)/dt
	body.active=Vector2(body.velocity.x,body.velocity.z).length_squared()>.001
	wading=phase!="swim"
	stroke=false
	_present(dt,body.active)
	if phase not in ["key","snow"]: platform.lens(town.camera,town.arena_avatar,dt)
	if gear and gear.pose: gear.animate()

func _send(op: String, data := {}) -> bool:
	data.type = "islandTravel"
	data.op = op
	return net._send_packet(data)

func _wait(next: String) -> void:
	phase = next
	timeout = Time.get_ticks_msec()+6000

func request() -> void:
	if busy() or not net.admitted: return
	start = body.global_position
	net._send_pose()
	if _send("open",{"surf":true}):
		_wait("request")
		link.surf_after = Time.get_ticks_msec()+750

func _take_body() -> void:
	if reef_trial and not safety:
		safety=load("res://game/scuba/shared_safety.gd").new()
		panel.add_child(safety)
		safety.attach(self)
	link.active = true
	restore_mask = body.collision_mask
	restore_layer = body.collision_layer
	body.collision_mask = 0
	body.collision_layer = 0
	body.shore_step = advance
	body.velocity = Vector3.ZERO
	before_fog = town.camera.environment
	sand.mesh = Coast.sea_sand(dry_mesh)
	tween_height = 1.48
	wading = true
	panel.show()
	up.visible = equipped
	down.visible = equipped
	if is_instance_valid(town.outdoor_pets): town.outdoor_pets.hide()
	timeout = 0
	next_packet = 0
	phase = "enter"

# Active packets use Town metres. Reuse the same two display hulls on
# the platform and while swimming without a dive ticket.
func _surface_traffic(state: Dictionary) -> void:
	var ships := []
	var frame: Transform3D = field.frame.affine_inverse()
	for boat in state.ships:
		var at := Vector3(boat.x,SEA,boat.z)
		var own: bool=state.get("aboard",false) and boat.id==state.craft
		var gap := -1. if own else body.global_position.distance_to(at)
		if gap>=36.: continue
		var pos := frame*at
		var row := {"id":boat.id,"x":pos.x,"z":pos.z,
			"yaw":boat.yaw+frame.basis.get_euler().y,"gap":gap,"seats":[]}
		if gap<22.:
			for rider in state.riders:
				# JSON gives us floats. Array membership checks the type as well.
				var seat := int(rider.seat)
				if rider.boat!=boat.id or seat not in [1,2]: continue
				if own and rider.id==state.player: continue
				var person := {"seat":seat,"character":rider.character}
				if rider.has("suit"): person.suit=rider.suit
				row.seats.append(person)
		ships.append(row)
	if snow:
		if state.aboard: snow.free_berth=false
		elif state.port=="snow": snow.free_berth=not state.busy
	if lantern:
		if state.aboard: lantern.free_berth=false
		elif state.port=="lantern": lantern.free_berth=not state.busy
	ships.sort_custom(func(a,b): return a.gap<b.gap)
	_traffic(state.tick,ships.slice(0,2))

# Match by server craft ID even when two boats trade places. Drop stale
# seats and effects before reusing a slot. Never create a third display hull.
func _traffic(tick: int, ships: Array) -> void:
	var incoming := {}
	for row in ships: incoming[int(row.id)]=row
	# The swimmer receives a Reef packet instead of a pier packet. Keep
	# the same parked model until a real crew needs this berth or slot.
	var parked=snow if snow and snow.free_berth else lantern
	if tick>0 and parked and parked.detail_ready and parked.free_berth and incoming.size()<2:
		var frame: Transform3D=field.frame.affine_inverse()
		var pos: Vector3=frame*parked.mooring
		var free := true
		for ship in ships:
			if Vector2(ship.x-pos.x,ship.z-pos.z).length()<12.: free=false
		if free:
			incoming[-1]={"id":-1,"x":pos.x,"z":pos.z,"yaw":frame.basis.get_euler().y+parked.global_rotation.y,"seats":[]}
	for id in charters.keys():
		if incoming.has(id): continue
		var old = charters[id]
		old.clear()
		idle_hulls.append(old)
		charters.erase(id)
	var occupied := false
	for id in incoming:
		if not charters.has(id):
			if idle_hulls.is_empty():
				var hull=load("res://game/scuba/shared_charter.gd").new()
				region.add_child(hull)
				hull.mount(self)
				idle_hulls.append(hull)
			charters[id]=idle_hulls.pop_back()
		var hull = charters[id]
		var row: Dictionary=incoming[id]
		hull.push(tick,row)
		var at: Vector3=field.frame*Vector3(row.x,0,row.z)
		if at.distance_to(Vector3(-48,SEA,151))<12.: occupied=true
	if occupied:
		for boat in town.ferry_link.coast._boats:
			if is_instance_valid(boat) and boat.name==&"Speedboat":
				berth_prop=boat
				boat.hide()
	elif is_instance_valid(berth_prop):
		if not occluded.has(berth_prop.get_instance_id()): berth_prop.show()
		berth_prop=null

func receive(m: Dictionary) -> bool:
	if not busy(): return false
	match m.status:
		"denied":
			cancel()
		"active":
			var s: Dictionary = m.state
			if reef_trial and (s.aboard or (s.port=="reef" and phase in ["landing","up_ladder","deck"])): prepare_helm()
			if safety: safety.active(s)
			if phase=="tender" and s.get("rescue",{}).get("phase")=="riding": return true
			if helm:
				if s.aboard and not shared_water(Vector3(s.boat.x,0,s.boat.z)):
					link.resume_voyage(s)
					return true
				helm.receive(s)
				if phase=="disembark" and s.port in ["lantern","snow"]: _surface_traffic(s)
				if phase in ["helm","disembark"]: return true
			if reef_trial and not s.aboard and (phase in ["up_ladder","deck","key","snow","diving","landing"] or (not equipped and phase=="swim")):
				_surface_traffic(s)
			if phase=="landing" and s.port=="reef" and not s.has("rescue"):
				for visitor in s.riders:
					if visitor.id!=s.player or not visitor.has("foot"): continue
					var pose: Dictionary=visitor.foot
					platform.foot=Vector3(pose.x,.36,pose.z)
					platform.heading=pose.yaw
					platform.begin(body.global_position)
					timeout=0
					phase="up_ladder"
					return true
			if s.port == "home" and phase == "land":
				if _send("exit"): _wait("exit")
				return true
			if phase == "exit" or phase == "walk": return true
			rescue = s.get("rescue",{})
			for row in s.riders:
				if row.id != s.player or not row.has("rest") or row.rest.kind != "swim": continue
				var actual := offshore + Vector3(row.rest.x,SEA,row.rest.z)
				if phase=="key_entry":
					point=actual
					if equipped and row.get("suit",""):
						if _send("submerge"): _wait("key_suit")
					else: safety.splash(actual,false)
				elif phase == "request":
					point = actual
					equipped = row.has("suit") and not str(row.suit).is_empty()
					if equipped:
						if _send("submerge"): _wait("suit")
					else: _take_body()
				elif phase == "swim" and point.distance_to(actual)>1.6:
					point = actual
				break
		"wet":
			if dive_meter:
				dive_metres=0
				dive_meter.text=""
			if safety and phase in ["helm","key_suit"] and m.get("entry"):
				safety.splash(field.frame*Vector3(m.entry.x,0.,m.entry.z),true)
			elif phase=="diving":
				point=platform.launch()
				rescue={}
				timeout=0
				platform.begin(body.global_position)
				phase="down_ladder"
				_send("watchCharter",{"enabled":true,"crew":true})
				_pose()
			elif phase == "suit":
				point = field.frame * Vector3(m.entry.x,0.,m.entry.z)
				_take_body()
				_send("watchCharter",{"enabled":true,"crew":true})
				_pose()
		"overhead":
			if phase in ["enter","swim","splash","land"]:
				rescue = m.get("rescue",{}) if m.get("rescue") else {}
				if safety: safety.overhead(m)
				var ships := []
				if m.hull: ships.append(m.hull)
				if m.has("second"): ships.append(m.second)
				_traffic(m.tick,ships)
		"dry":
			_traffic(0,[])
			if phase=="climbing":
				_wait("landing")
				up.hide()
				down.hide()
				fingers.clear()
			elif phase == "land" and _send("exit"): _wait("exit")
		"tooFar":
			if phase in ["climbing","land","pickup"]:
				phase = "swim"
				timeout = 0
				rescue = {}
		"blocked":
			if phase=="key_entry":
				phase="snow" if helm.state.port=="snow" else "key"
				timeout=0
				return true
			if phase=="key_suit":
				safety.splash(point,false)
				return true
			if phase=="helm" and safety:
				safety.armed=""
				return true
			if phase=="diving":
				phase="deck"
				timeout=0
			elif phase == "suit":
				# A rejected suit still has a server-confirmed surface ticket.
				equipped = false
				_take_body()
			else: cancel()
		"exit":
			if phase=="disembark" and helm:
				timeout=0
				helm.home_confirmed=true
				helm.elapsed=0.
			elif phase == "exit":
				var dry: Array = m.get("walk",[])
				shore_goal = town.ferry_link.to_global(Vector3(dry[0],0.,dry[1])) if dry.size()==2 else start
				phase = "walk"
				next_packet = 0
				timeout = 0
				up.hide()
				down.hide()
	return true

func _pose() -> void:
	var yaw: float = atan2(last_input.x,last_input.z) if last_input.length_squared()>.01 else town.look_yaw+PI
	if equipped:
		var local: Vector3 = field.frame.affine_inverse()*point
		net._send_packet({"type":"move","zone":"reef","x":local.x,"y":local.y,"z":local.z,
			"yaw":wrapf(yaw-field.frame.basis.get_euler().y,-PI,PI),"moving":stroke,
			"grounded":false,"stroke":stroke})
	else:
		_send("paddle",{"x":point.x-offshore.x,"z":point.z-offshore.z,"yaw":wrapf(yaw,-PI,PI)})
	next_packet = Time.get_ticks_msec()+70

func _land(dir: Vector3, early := false) -> void:
	var dest: Dictionary = rescue.get("exit",{})
	if not dest.has("walk") or dest.port!="home" or (not early and not wading): return
	var goal: Vector3 = town.ferry_link.to_global(Vector3(dest.walk[0],0.,dest.walk[1]))
	var offset := (goal-point)*Vector3(1,0,1)
	if dir.dot(offset.normalized())<.16 or (not early and offset.length()>3.45 and field.water(point+offset.normalized()*.68)): return
	# Each descent starts a new trip. Use the ticket paired with this exit.
	var ticket := int(rescue.get("ticket",0))
	if not ticket: return
	_pose()
	if _send("surface" if equipped else "pickup",{"ticket":ticket,"action":"land","dock":"home"}):
		_wait("land")

func advance(dt: float, motion: Vector2) -> void:
	if safety and phase in ["splash","tender"]:
		safety.advance(dt)
		return
	if helm and phase in ["helm","disembark"]:
		helm.advance(dt,motion)
		return
	var dir := Vector3(motion.x,0,motion.y).rotated(Vector3.UP,town.look_yaw)
	body.shore_motion = dir
	if town._world_input_blocked(): dir = Vector3.ZERO
	if phase in ["key_entry","key_suit"]: return
	if phase in ["climbing","landing","up_ladder","deck","key","snow","diving","down_ladder"]:
		_deck_step(dt,dir)
		return
	var before := body.global_position
	var speed := SPEED if equipped else 2.6
	var local: Vector3 = field.frame.affine_inverse()*point
	var floor_y: float = field.floor_y(local)
	var vertical := 0.
	if equipped and not wading and not town._world_input_blocked():
		vertical = float(Input.is_physical_key_pressed(KEY_SPACE) or 1 in fingers.values() or up.button_pressed or town._gamepad.jump_held())
		vertical -= float(Input.is_physical_key_pressed(KEY_SHIFT) or -1 in fingers.values() or down.button_pressed or town._gamepad.primary_held)
	if phase=="enter" and Time.get_ticks_msec()>=next_packet: _pose()
	if phase=="enter" and dir.z<-.18 and rescue.get("exit",{}).has("walk"):
		# Reversing on the lip can return directly on this same ticket.
		_land(dir,true)
	if phase == "swim":
		last_input = dir
		var goal := point+(dir*speed*(.48 if equipped and wading else 1.) + Vector3.UP*vertical*.72*speed).limit_length(speed)*dt
		var limit_z := offshore.z+72. if reef_trial and equipped else 171.
		if safety and safety.in_channel:
			if not safety._channel(goal,0.): goal=point
		else:
			goal.x = clampf(goal.x,-52.,12.)
			goal.z = clampf(goal.z,136.,limit_z)
		status.text = "Turn toward shore" if goal.is_equal_approx(point) and dir.length_squared()>.1 else ""
		goal = field.frame*field.limit(local,field.frame.affine_inverse()*goal) if platform else field.move(point,goal)
		point = reef.limit(point,goal) if reef else goal
		local = field.frame.affine_inverse()*point
		floor_y = field.floor_y(local)
		point.y = clampf(point.y,SEA+minf(0.,floor_y+.48),SEA)
		wading = field.water(point)==3 and floor_y > (-1.28 if wading else -1.13)
		if wading: point.y = SEA
		stroke = not wading and (dir.length_squared()>.01 or vertical!=0.)
		if Time.get_ticks_msec()>=next_packet: _pose()
		_land(dir)
	var target := shore_goal if phase=="walk" else point
	var crossing := phase=="enter" or phase=="walk" or phase=="land" or phase=="exit"
	if crossing:
		# The server returns a legal position beyond the sand collider.
		# Follow the grade under the feet, never the depth at that far end.
		var under: float = field.floor_y(field.frame.affine_inverse()*before)
		wading = under > -1.13 or phase=="walk"
		target.y = clampf(SEA+under,-.89,0.)
		stroke = not wading and dir.length_squared()>.01
	else:
		target.y = SEA+floor_y if wading else maxf(SEA+floor_y,point.y-(.41 if stroke else .87))
	var stride := (target-before)*Vector3(1,0,1)
	var pace := speed
	if phase=="enter": pace = clampf(dir.z*6.,0.,4.2)
	if phase=="walk": pace = 3.6
	if phase in ["land","exit"]: pace = 0.
	var step := stride.limit_length(dt*pace)
	var moving := step.length_squared()>.0000001
	body.global_position = before+step+Vector3.UP*(move_toward(before.y,target.y,dt*4.3)-before.y)
	body.velocity = (body.global_position-before)/dt
	body.active = moving
	if phase=="enter" and stride.length()<.08:
		phase = "swim"
		wading = field.water(point)==3 and floor_y > -1.13
	_present(dt,moving)
	# The server has approved the landing. Publish the actual wading steps
	# until the regular beach controller takes over at the dry endpoint.
	if phase=="walk" and Time.get_ticks_msec()>=next_packet:
		var beach: Node3D = town.ferry_link
		var at := beach.to_local(body.global_position)
		var yaw := atan2(stride.x,stride.z)-beach.global_rotation.y
		net._send_packet({"type":"move","zone":"beach","sharedReef":reef_trial,
			"x":at.x,"y":at.y,"z":at.z,"yaw":wrapf(yaw,-PI,PI),"moving":moving,"grounded":true})
		next_packet = Time.get_ticks_msec()+90
	if phase=="walk" and stride.length()<.08:
		body.global_position = shore_goal
		_restore()
		net._send_pose()

# A walkable hull collider omits the windows and cabin. Use the actual
# streamed boat art to cut away only the prop between this lens and swimmer.
func _sightline(pivot: Vector3, eye: Vector3) -> void:
	for boat in town.ferry_link.coast._boats:
		if not is_instance_valid(boat): continue
		var id: int = boat.get_instance_id()
		if not boat_bounds.has(id):
			var box := AABB()
			for mesh in boat.find_children("*","MeshInstance3D",true,false):
				var frame: Transform3D = boat.global_transform.affine_inverse()*mesh.global_transform
				box = box.merge(frame*mesh.get_aabb())
			boat_bounds[id] = box.grow(.14)
		var bounds: AABB = boat_bounds[id]
		var blocked := bounds.intersects_segment(boat.to_local(pivot),boat.to_local(eye)) != null
		if blocked and boat.visible:
			occluded[id] = boat
			boat.hide()
		elif not blocked and occluded.erase(id) and boat!=berth_prop:
			boat.show()

func _present(dt: float, moving: bool) -> void:
	var avatar: Node3D = town.arena_avatar
	var anim: AnimationPlayer = town.arena_animation
	var clip: StringName = ("walk" if moving else "idle") if wading else (Swim.STROKE if stroke else Swim.AQUATIC_IDLE)
	if anim.current_animation != clip: anim.play(clip,.16)
	anim.speed_scale = 1.
	anim.advance(dt)
	if moving and Vector2(body.velocity.x,body.velocity.z).length_squared()>.001:
		var yaw := atan2(body.velocity.x,body.velocity.z)
		avatar.rotation.y = lerp_angle(avatar.rotation.y,yaw-body.rotation.y,1.-exp(-14.*dt))
	var camera: Camera3D = town.camera
	tween_height = lerpf(tween_height,1.48 if wading else .92,1.-exp(-7.*dt))
	var pivot := body.global_position + Vector3.UP*tween_height
	var basis := Basis(Vector3.UP,town.look_yaw)
	var boom: Vector3 = town.camera_arm
	if hunt and phase=="swim" and not town.first_person:
		# Blend to a shoulder position, leaving the usual camera sweep intact.
		boom.x=lerpf(boom.x,2.15*hunt.shoulder,hunt.framing)
		boom.y+=.68*hunt.framing
	var arm: Vector3 = basis*Basis(Vector3.RIGHT,clampf(town.look_pitch,-.68,.58))*boom
	var eye := pivot+arm
	if town.first_person:
		eye = pivot
	else:
		var allowed: float = town._camera_clear_distance(pivot,arm)
		town.camera_distance = move_toward(town.camera_distance,allowed,dt*9.)
		eye = pivot+arm.normalized()*minf(allowed,town.camera_distance)
	avatar.visible = not town.first_person and eye.distance_to(pivot)>1.
	var local: Vector3 = field.frame.affine_inverse()*eye
	eye.y = maxf(eye.y,SEA+field.floor_y(local)+.22)
	if platform and phase=="swim" and point.y<SEA-1. and field._under_deck(eye):
		eye.y=minf(eye.y,SEA-.65)
	_sightline(pivot,eye)
	camera.global_transform = Transform3D(basis*Basis(Vector3.RIGHT,town.look_pitch),eye)
	var depth := SEA-eye.y
	fog_blend = lerpf(fog_blend,smoothstep(-.04,.35,depth),1.-exp(-10.*dt))
	if fog_blend>.005:
		fog.fog_enabled = true
		fog.fog_light_color = Color(.16,.65,.74).lerp(Color(.08,.29,.42),maxf(moon,0.))
		fog.fog_density = fog_blend*(.008+.09*smoothstep(.45,4.5,depth))
		fog.fog_sky_affect = fog_blend
		camera.environment = fog
	else: camera.environment = before_fog

func _restore() -> void:
	if safety:
		safety.queue_free()
		safety=null
	if gear:
		gear.release()
		gear=null
	if helm:
		helm.reset_controls()
		helm.queue_free()
		helm=null
		link.snapshot={}
		use_platform.hide()
	_traffic(0,[])
	for hull in idle_hulls: hull.queue_free()
	idle_hulls.clear()
	_beach_view(0.)
	mission={}
	hunt=null
	if snow:
		snow.queue_free()
		snow=null
	if is_instance_valid(link.horizon): link.horizon.scale=Vector3.ONE*.35
	if lantern:
		lantern.queue_free()
		lantern=null
	if platform:
		platform.queue_free()
		platform=null
	_clear_reef_prep()
	if reef:
		reef.queue_free()
		reef = null
	for boat in occluded.values():
		if is_instance_valid(boat): boat.show()
	occluded.clear()
	boat_bounds.clear()
	# Shore controls use the camera yaw directly. Town walks in the body's
	# frame, so hand back the current heading before the next stick input.
	body.rotation.y = town.look_yaw
	body.shore_step = Callable()
	body.collision_layer = restore_layer
	body.collision_mask = restore_mask
	body.velocity = Vector3.ZERO
	town.camera.environment = before_fog
	town.arena_avatar.rotation.y = PI
	town.arena_avatar.show()
	sand.mesh = dry_mesh
	panel.hide()
	if dive_meter:
		dive_meter.hide()
		dive_meter.text=""
	fingers.clear()
	status.text = ""
	fog_blend = 0.
	stroke = false
	link.active = false
	link.surf_after = Time.get_ticks_msec()+450
	phase = ""
	timeout = 0

func cancel() -> void:
	_beach_view(0.)
	if body.shore_step.is_valid():
		body.global_position = start
		_restore()
	phase = ""
	timeout = 0

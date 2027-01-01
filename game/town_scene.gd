extends "res://game/map.gd"
## Town owns its layout, home exteriors, progression and vehicle mounts.

const CROSSING := preload("res://game/firefly/crossing.gd")
var crossing: CROSSING
var _full_trail := false
var _trail_env: Environment
var _trail_sun: DirectionalLight3D
const MUSEUM := preload("res://game/firefly/bugs/glasshouse.gd")
const ARENA := "res://game/arena.tscn"
const TOWN_LAYOUT = preload("res://game/town_layout.gd")
const SKYHILL_LINK := preload("res://game/skyhill/town_link.gd")


const MAKER_BARN := preload("res://game/maker_barn/workshop.gd")
var maker_barn: MAKER_BARN
const FLIGHT_DECK := preload("res://game/skyhill/town_flight_deck.gd")
@onready var flight_deck: FLIGHT_DECK = $TownLayout/TownScenery/ShopsAndLots/WillowBank/BankFlightDeck
const SKATE_TOWN := preload("res://game/skatepark/skate_town.gd")
const SKATE_QUEST := preload("res://game/skatepark/skate_quest.gd")
var skate_town: SKATE_TOWN
const GUARD_DIALOGUE := preload("res://game/town_guard_dialogue.gd")
const SKATE_PERMIT_REFERRAL := "Nice board! You'll need a permit to skate in Town. Talk to Riley at the skate park workbench to find out how to get one."
var _guard_dialogue: GUARD_DIALOGUE
const SKATE_PRESENCE := preload("res://game/skatepark/skate_presence.gd")
const TOWN_SKATING := preload("res://game/skatepark/skate_town_riding.gd")
var town_skating: TOWN_SKATING
const NURSERY := preload("res://game/nursery/potting_bench.gd")
var nursery: NURSERY
const STARLIGHT := preload("res://game/starlight/stage_performance.gd")
var starlight: STARLIGHT
const STREET_PROPS := preload("res://game/town_assets/street-props/town_street_props.gd")
const GREEN_ART := preload("res://game/park/green_art/green_art.gd")
const FESTIVAL := preload("res://game/town_assets/jubilee/festival.gd")
const MOWING := preload("res://game/park/mowing_preview.gd")
var mowing: MOWING
const PARK_BENCHES := preload("res://game/park/public_benches.gd")
var park_benches: PARK_BENCHES

var paintball_lobby_view: Node
const NEIGHBORHOOD_PICKER := preload("res://game/home/neighborhood/neighborhood_picker.gd")
var _neighborhood_picker: Control
var lite_graphics := false
var skydive: Node3D
var _flight_queued := false

var interiors
var cedar
var mainland
var library_link
var air_link
var ferry_link
var island_link
var shared_world
var skyhill_trail


func _mount_sky(sky: WorldEnvironment, sun: DirectionalLight3D) -> void:
	var stream := get_node_or_null("TownLayout/TownStream")
	if stream == null or not "--shared-world" in OS.get_cmdline_user_args():
		super._mount_sky(sky, sun)
		return
	shared_world = load("res://game/shared_world.gd").new()
	shared_world.name = "SharedWorld"
	add_child(shared_world)
	shared_world.mount_sky(sky, sun)
	# The existing stream owns its tick. Doors can still suspend it.
	stream.focus_source = shared_world.stream_eye


func _mount_camera(lens: Camera3D) -> void:
	if shared_world:
		shared_world.mount_camera(lens)
	else:
		super._mount_camera(lens)


func _at_field() -> bool:
	return air_link != null and air_link.inside


func show_pilot(remote: Dictionary, pos: Vector3, delta: float) -> bool:
	return _at_field() and air_link.field.show_pilot(remote,pos,delta)


# Only fixed walk-up activities can resume a pose. Boats, flights, rooms
# and missions continue to use their own validated arrivals.
func activity_departure(path: String) -> Dictionary:
	if not shared_world or indoor or not player.is_on_floor(): return {}
	if vehicles and (vehicles.is_driving() or vehicles.vehicle_sitting()): return {}
	if town_skating and town_skating.riding: return {}
	var marker: StringName
	match path:
		"res://game/balloon_climb/climb.tscn" when _at_balloon(): marker = &"balloon_return"
		"res://game/mail_dash/dash.tscn" when _near_dash(): marker = &"dash_return"
		ARENA when _near_door(): marker = &"paintball_town_return"
		SKATE_QUEST.PARK when skate_town and skate_town._target()==0: marker = SKATE_QUEST.RETURN
		_: return {}
	return {"marker":marker,"position":player.global_position,"field":_at_field(),
		"yaw":look_yaw,"pitch":look_pitch,"shoulder":look_shoulder,"first":first_person,
		"third_pitch":_third_person_pitch}


func _resume_activity(back: Dictionary) -> void:
	if back.is_empty() or not shared_world or back.field!=_at_field(): return
	# The normal marker has already selected a safe landing and loaded the
	# correct region. Discard obsolete positions if the entrance moved.
	var pos: Vector3 = back.position
	if not pos.is_finite() or pos.distance_to(player.global_position)>5.: return
	player.global_position = pos
	player.reset_physics_interpolation()
	first_person = back.first
	look_pitch = back.pitch
	_third_person_pitch = back.third_pitch
	look_shoulder = back.shoulder
	restore_walking_camera(back.yaw)


func _ready() -> void:
	# Consume even on a redirect (for example a skydive from the balloon).
	var tree := get_tree()
	var back: Dictionary = tree.get_meta(TRAVEL.ACTIVITY_RETURN,{})
	if tree.has_meta(TRAVEL.ACTIVITY_RETURN): tree.remove_meta(TRAVEL.ACTIVITY_RETURN)
	if not back.is_empty() and not tree.has_meta(back.marker): back = {}
	super._ready()
	var enabled := "--ferry-stream" in OS.get_cmdline_user_args()
	if enabled:
		ferry_link = load("res://game/ferry_link.gd").new()
		if shared_world:
			ferry_link.name = "WillowbrookIsland"
			shared_world.add_child(ferry_link)
		else:
			add_child(ferry_link)
		ferry_link.setup(self)
		if get_tree().has_meta("island_ferry_return"):
			get_tree().remove_meta("island_ferry_return")
			ferry_link.return_from_shop()
	if $TownLayout.has_meta("walk_library"):
		library_link = load("res://game/library/entrance.gd").new()
		library_link.setup(self,$TownLayout/TownScenery/ShopsAndLots/WillowLibrary)
	var walk_in := "--interiors-stream" in OS.get_cmdline_user_args()
	if walk_in:
		interiors = load("res://game/interiors/town_interiors.gd").new()
		add_child(interiors)
		interiors.setup(self)
		if interiors.home and "--cedar-grove" in OS.get_cmdline_user_args():
			cedar = load("res://game/home/neighborhood/cedar_grove.gd").new()
			add_child(cedar)
			cedar.setup(self,interiors.home)
	var stream_air := "--airfield-stream" in OS.get_cmdline_user_args()
	if stream_air:
		if shared_world and _full_trail: _mount_mainland()
		air_link = load("res://game/airfield/link.gd").new()
		add_child(air_link)
		air_link.setup(self)
	if stream_air and enabled and OS.has_feature("web") and "--island-travel" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://connected_link.gd"):
		island_link = load("res://connected_link.gd").new()
		add_child(island_link)
		island_link.setup(self)
	if shared_world:
		skyhill_trail = load("res://game/skyhill/shared_trail.gd").new()
		shared_world.add_child(skyhill_trail)
		skyhill_trail.setup(self)
	_resume_activity(back)
	if _full_trail and get_tree().has_meta("valley_return"):
		get_tree().remove_meta("valley_return")
		crossing.call("return_to_landing")
	if get_tree().has_meta("balloon_dive"):
		_apply_player_avatar(get_tree().get_meta("balloon_dive"))
		get_tree().remove_meta("balloon_dive")
		skydive = load("res://game/balloon_climb/dive.gd").new()
		add_child(skydive)
		skydive.setup(self)

func _process(delta: float) -> void:
	if skydive == null: super._process(delta)
	if _at_field(): air_link.field._process(delta)


func _sync_town_home_exteriors() -> void:
	$NeighborhoodLane.visible = _neighborhood_gate_block() >= 0
	TOWN_LAYOUT.TOWN_ROAD_ART.set_neighborhood_lane_visible($TownLayout/TownScenery/Roads, $NeighborhoodLane.visible)
	var town_layout := get_node_or_null("TownLayout")
	if town_layout == null:
		return
	var rows: Array = []
	var account := _pets_account()
	if OS.has_feature("web") and account != null and account.pets_available():
		rows = account.town_home_exteriors()
	else:
		var own: Variant = profile_snapshot().get("home")
		if own is Dictionary and own.get("variant") in ["starter", "cottage", "family"]:
			rows.append({"plot": own.get("plot",-1),"variant":own.variant,"paint":own.get("paint","default")})
	if rows != _home_exterior_rows:
		_home_exterior_rows = rows.duplicate(true)
		town_layout.set_home_exteriors(rows)
		if interiors and interiors.home: interiors.home.bind_facades()

func _build_town(env: Environment, sun: DirectionalLight3D) -> void:
	TOWN_WEATHER.dress_sky(env, sun)
	if CROSSING.enabled():
		_trail_env = env
		_trail_sun = sun
	lite_graphics = OS.has_feature("web") and JavaScriptBridge.eval("window.willowbrookLite === true",true)
	# The Web renderer draws sunlit surfaces darker with the Town shadows off.
	# Set the daylight values before the weather controller records its defaults.
	sun.shadow_enabled = false
	if OS.has_feature("web") and not lite_graphics:
		sun.light_energy = 1.5
		sun.light_color = Color("#fffbef")
	door_position = TOWN_LAYOUT.ARENA_DOOR
	var town := $TownLayout
	var museum := MUSEUM.new()
	town.add_child(museum)
	museum.build(true)
	playground.bind_layout(town)
	_sync_town_home_exteriors()


func _build_town_features(hud: CanvasLayer) -> void:
	maker_barn = MAKER_BARN.new()
	maker_barn.name = "MakerBarn"
	add_child(maker_barn)
	maker_barn.setup(self,hud)
	# Roof jump guards affect the player but not the camera sweep.
	player.set_collision_mask_value(3, true)
	flight_deck.setup(self, player, hud)
	_setup_personal_flight(hud,flight_deck)
	skate_town = SKATE_TOWN.new()
	skate_town.name = "SkateTownQuest"
	add_child(skate_town)
	skate_town.setup(self, hud)
	town_skating = TOWN_SKATING.new()
	add_child(town_skating)
	town_skating.setup(self, hud)
	_touches.extra_button_row = town_skating._tricks
	_ensure_nursery()
	_ensure_starlight()
	var scenery := $TownLayout/TownScenery as Node3D
	GREEN_ART.apply_to(scenery.get_node("VillageGreen"), not STREET_PROPS.install(scenery))
	var festival := FESTIVAL.new()
	festival.name = "BalloonFestival"
	add_child(festival)
	festival.install(self, scenery)
	preload("res://game/firefly/trail.gd").install(self, $FireflyTrail)
	if _trail_env != null:
		_full_trail = CROSSING.full_enabled()
		crossing = preload("res://game/firefly/full_crossing.gd").new() if _full_trail else CROSSING.new()
		crossing.setup(self,$FireflyTrail,festival.trail_backdrop,_trail_env,_trail_sun)
	var account := get_node_or_null("/root/WillowbrookBrowserSession")
	if not OS.has_feature("web") or (account != null and account.has_method("park_mowing_action")):
		mowing=MOWING.new()
		mowing.name="ParkMowing"
		add_child(mowing)
		mowing.setup(self,hud,account if OS.has_feature("web") else null)
	if $TownLayout.has_node("TownStream"):
		$TownLayout/TownStream.refresh_centers()
		for label: Label3D in scenery.find_children("*", "Label3D", true, false):
			if label.visibility_range_end == 0 and label.get_aabb().size.x < 2.5:
				label.visibility_range_end = 42
				label.visibility_range_end_margin = 3
	_limit_town_details(scenery)
	park_benches=PARK_BENCHES.new()
	park_benches.name="VillageGreenBenches"
	add_child(park_benches)
	park_benches.setup(self,$TownLayout/TownScenery/VillageGreen)
	var progression_path := "res://game/progression/town_progression.gd"
	if ResourceLoader.exists(progression_path):
		town_progress = load(progression_path).new()
		town_progress.name = "TownProgression"
		add_child(town_progress)
		town_progress.setup(self,player,hud)
	var home_path := "res://game/progression/home_lot.gd"
	if ResourceLoader.exists(home_path):
		home_lot = load(home_path).new()
		home_lot.name = "HomeLot"
		add_child(home_lot)
		home_lot.setup(self,player,hud,TOWN_LAYOUT.HOME_DOORS)
	var vehicle_path := "res://game/vehicles/town_vehicles.gd"
	if ResourceLoader.exists(vehicle_path):
		vehicles = load(vehicle_path).new()
		vehicles.name = "TownVehicles"
		add_child(vehicles)
		vehicles.setup(self,player,arena_avatar,hud)
		vehicles.dialog_opened.connect(_on_beach_dialog_opened)
		vehicles.dialog_closed.connect(_on_beach_dialog_closed)


# Distance-cull small decorative meshes in the renderer. Keep the building
# shells, bench seats, activity prompts and every interaction anchor intact.
func _limit_town_details(scenery: Node3D) -> void:
	for pattern in ["Planter*", "RoadFacingMailbox_*"]:
		for prop in scenery.get_node("ShopsAndLots").find_children(pattern, "Node3D", false, false):
			_detail_range(prop, 37)
	for bed in scenery.get_node("VillageGreen").find_children("BenchFlowerBed", "Node3D", true, false):
		_detail_range(bed, 26)
	if mowing != null:
		_detail_range(mowing.mower, 25)
		var tufts := mowing.get_node("ParkGrassTufts") as MultiMeshInstance3D
		# Draw the instanced grass once behind web sign-in. Its shader variants
		# otherwise compile mid-stride when the camera crosses the 30 m limit.
		if OS.has_feature("web") and not get_tree().has_meta("park_grass_warmed"):
			# Include the side streets in the hidden first draw. Restore the
			# player's normal view before the sign-in overlay can close.
			var normal_fov := camera.fov
			camera.fov = 135.0
			await RenderingServer.frame_post_draw
			if not is_inside_tree(): return
			camera.fov = normal_fov
			if not is_instance_valid(tufts): return
			get_tree().set_meta("park_grass_warmed", true)
		tufts.visibility_range_end = 30


func _detail_range(prop: Node, distance: float) -> void:
	for mesh: GeometryInstance3D in prop.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_end = distance
		mesh.visibility_range_end_margin = 2.0


# Only opt into district traversal with a matching local field.
func _mount_mainland() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--mainland-dir="): continue
		var folder := arg.trim_prefix("--mainland-dir=")
		if not FileAccess.file_exists(folder+"/mainland.scn") or not FileAccess.file_exists(folder+"/groves.bin"): return
		var scene: PackedScene = load(folder+"/mainland.scn")
		if not scene: return
		var field := scene.instantiate()
		if not field.has_node("Valley"):
			field.free()
			return
		mainland = load("res://game/mainland/terrain.gd").new()
		shared_world.add_child(mainland)
		mainland.install(self,folder,field)
		if mainland.park: town_skating.link_park(mainland.park)
		player.trail_boundary = mainland.coast.step if mainland.coast else mainland.dry_step
		crossing._make_room()
		return


func cedar_enabled() -> bool:
	return cedar!=null and cedar.account.neighborhood_available() and cedar.account.home_visits_available()


func neighborhood_block_id() -> int:
	return cedar.current if cedar else 0


func _neighborhood_gate_block() -> int:
	var account := _pets_account()
	if account == null or account.neighborhood_count() <= 0: return -1
	var address: Dictionary = account.saved_home().get("address",{})
	var own_block := int(address.get("block",0))
	return own_block if own_block >= 0 and own_block < account.neighborhood_count() else 0


func _choose_neighborhood(by_car: bool) -> bool:
	var account := _pets_account()
	if account == null or account.neighborhood_count() <= 0: return false
	if is_instance_valid(_neighborhood_picker): return true
	if account.neighborhood_count()==1:
		return _enter_neighborhood_from_street(0,by_car)
	_neighborhood_picker = NEIGHBORHOOD_PICKER.new()
	get_node("WorldHUD").add_child(_neighborhood_picker)
	var home: Dictionary = account.saved_home()
	var preferred := int(home.get("address",{}).get("block",-1))
	_neighborhood_picker.setup(account.neighborhood_count(),preferred,"Choose a neighborhood")
	set_zone_modal(true)
	_neighborhood_picker.completed.connect(func(block: int):
		_neighborhood_picker.hide()
		_neighborhood_picker.queue_free()
		_neighborhood_picker = null
		set_zone_modal(false)
		if block>=0: _enter_neighborhood_from_street(block,by_car))
	return true


func _enter_neighborhood_from_street(block: int, by_car: bool) -> bool:
	if by_car: return vehicles != null and vehicles.request_map_travel(block)
	var arrival: Marker3D = $NeighborhoodLane/TownArrival
	return _travel_to_neighborhood(block,{"at":arrival.global_position,"yaw":arrival.global_rotation.y})


func _try_vehicle_route() -> bool:
	return not _vehicle_route_prompt().is_empty() and _choose_neighborhood(true)


func _near_neighborhood_gate() -> bool:
	if cedar and cedar.known and cedar.all_connected(): return false
	return $NeighborhoodLane.visible and _near_at($NeighborhoodLane.global_position,3.0)


func _vehicle_route_prompt() -> String:
	if cedar and cedar.known and cedar.all_connected(): return ""
	if not $NeighborhoodLane.visible or vehicles == null or not vehicles.can_travel_map(): return ""
	var car: Vector3 = vehicles.driven.position
	return "Drive to the neighborhood" if car.x <= -74.6 and absf(car.z+12.0) <= 2.65 else ""


func _near_airmail() -> bool:
	if air_link and not air_link.failed: return false
	return is_instance_valid(get_node_or_null("AirMail")) and _near_at($AirMail/Board.global_position, 2.8)


func _at_balloon() -> bool:
	var p: Vector3 = player.global_position - $BalloonStop/Board.global_position
	return absf(p.y)<1.25 and Vector2(p.x,p.z).length()<2.65

func _near_dash() -> bool:
	if air_link and not air_link.failed: return _at_field() and _near_at($DashDepot/Board.global_position,2.65)
	return _near_at($DashDepot/Board.global_position, 2.65)

func _in_forest() -> bool:
	return _full_trail and crossing.inside


func _forest():
	return crossing.get("world")


func river_packet(packet: Dictionary) -> void:
	if _in_forest():
		var village = _forest().forest.get("village")
		if village: village.river_packet(packet)


func sync_camp(data: Dictionary, id: int) -> void:
	if _in_forest():
		_forest().sync_camp(data,id)
		return
	if crossing != null and crossing.inside and is_instance_valid(crossing.camp):
		crossing.camp.sync(data,id)


func _near_maple() -> bool:
	return crossing != null and crossing.inside and is_instance_valid(crossing.camp) and crossing.camp.nearby(player)


func _can_travel_to_woods() -> bool:
	if crossing != null: return crossing.offers_travel()
	return _near_at($FireflyTrail.position, 3.25)

func _town_extra_prompt() -> String:
	if _near_maple(): return "Pet Maple"
	if _near_dash(): return "Air Mail Dash"
	if _at_balloon(): return "Balloon Climb"
	if _near_at(MUSEUM.DOOR,2.64):
		return interiors.prompt("museum") if interiors and interiors.frames.has("museum") else "Enter Bug Museum"
	if _can_travel_to_woods(): return "Firefly Woods"
	if is_instance_valid(park_benches) and park_benches.seated: return park_benches.STAND
	if is_instance_valid(mowing):
		var mower_prompt := mowing.prompt()
		if not mower_prompt.is_empty(): return mower_prompt
	if is_instance_valid(maker_barn) and maker_barn.nearby(): return "Marble run"
	if is_instance_valid(starlight):
		var stage_prompt := starlight.prompt()
		if not stage_prompt.is_empty(): return stage_prompt
	if is_instance_valid(nursery):
		var detail := nursery.prompt()
		if not detail.is_empty(): return detail
	if is_instance_valid(park_benches):
		var bench_prompt := park_benches.prompt()
		if not bench_prompt.is_empty() and (town_progress == null or town_progress.interaction_prompt().is_empty()): return bench_prompt
	if _near_airmail(): return "To the airfield"
	if _near_neighborhood_gate(): return "Visit the neighborhood"
	if town_skating != null and town_skating.can_recover_board():
		return "Pick up your skateboard"
	if mainland and mainland.park and mainland.park.at_counter():
		return mainland.park.visit.prompt()
	var skate_prompt := skate_town.prompt() if skate_town != null else ""
	if not skate_prompt.is_empty():
		return skate_prompt
	return "Talk to " + $TownSecurityGuard.DISPLAY_NAME if $TownSecurityGuard.can_talk(player) else ""

func _board_balloon() -> void:
	var tree := get_tree()
	var net := get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	var cover = JavaScriptBridge.get_interface("WillowbrookTakeoff") if OS.has_feature("web") else null
	if cover!=null:
		changing = true
		cover.begin(true)
		# Let Chrome submit the moving layers before starting a blocking map load.
		tree_exiting.connect(_cancel_departure,CONNECT_ONE_SHOT)
		await tree.create_timer(.19,true,false,true).timeout
		if not is_inside_tree() or tree.current_scene!=self: return
		tree_exiting.disconnect(_cancel_departure)
		cover.stage("Lifting off…",.28)
	tree.set_meta("balloon_arrival",{"character":arena_avatar.get_meta("avatar_id"),"style":arena_avatar.get_meta("style","-----")})
	await _change_zone("res://game/balloon_climb/climb.tscn")
	if not changing:
		tree.remove_meta("balloon_arrival")
		_cancel_departure()
	elif net!=null:
		net.suspend_zone_for(self)

func _cancel_departure() -> void:
	if OS.has_feature("web"):
		var cover = JavaScriptBridge.get_interface("WillowbrookTakeoff")
		if cover!=null: cover.cancel()

func _enter_dash() -> void:
	if _at_field(): get_tree().set_meta("airfield_dash",true)
	var tree := get_tree()
	tree.set_meta("mail_runner",{"character":arena_avatar.get_meta("avatar_id"),"style":arena_avatar.get_meta("style","-----")})
	await _change_zone("res://game/mail_dash/dash.tscn")
	if not changing:
		tree.remove_meta("mail_runner")
		tree.remove_meta("airfield_dash")


func _town_extra_interact() -> bool:
	if _near_maple():
		crossing.camp.pet(player)
		return true
	if _near_dash():
		if not changing: _enter_dash()
		return true
	if _at_balloon():
		if not changing: _board_balloon()
		return true
	if _near_at(MUSEUM.DOOR,2.64):
		if interiors and interiors.frames.has("museum"): interiors.open("museum")
		else: _change_zone("res://game/firefly/bugs/lobby.tscn")
		return true
	if _can_travel_to_woods():
		if crossing != null: crossing.travel()
		else: _change_zone("res://game/firefly/woods.tscn")
		return true
	if is_instance_valid(mowing) and mowing.interact(): return true
	if is_instance_valid(maker_barn) and maker_barn.nearby():
		maker_barn.enter()
		return true
	if is_instance_valid(starlight) and starlight.prompt() == "Start stage performance":
		starlight.start()
		return true
	if is_instance_valid(nursery) and nursery.near_bench() and nursery.hired():
		nursery.open()
		return true
	if is_instance_valid(park_benches) and (town_progress == null or town_progress.interaction_prompt().is_empty()) and park_benches.interact(): return true
	if _near_airmail():
		_change_zone("res://game/airfield/airfield.tscn")
		return true
	if _near_neighborhood_gate() and _choose_neighborhood(false):
		return true
	if mainland and mainland.park and mainland.park.at_counter():
		if not mainland.park.visit.interact(): town_skating.toggle()
		return true
	if skate_town != null and skate_town.interact():
		return true
	if is_instance_valid(_guard_dialogue) or not $TownSecurityGuard.begin_conversation(player):
		return false
	set_zone_modal(true)
	_guard_dialogue = GUARD_DIALOGUE.new()
	_guard_dialogue.name = "GuardConversation"
	_guard_dialogue.speaker_name = $TownSecurityGuard.DISPLAY_NAME
	var skate := SKATE_QUEST.state(self)
	if skate.permit:
		_guard_dialogue.message = "You're all set to skate in Town. Have fun and watch out for folks on foot!"
	elif skate.certificate:
		_guard_dialogue.message = "Back from Riley? Let me see your certificate and I'll issue your Town skating permit."
		_guard_dialogue.action_label = "Show certificate"
		_guard_dialogue.accepted.connect(town_skating.award_permit)
	elif skate.claimed:
		_guard_dialogue.message = SKATE_PERMIT_REFERRAL
	_guard_dialogue.dismissed.connect(_end_guard_conversation)
	get_node("WorldHUD").add_child(_guard_dialogue)
	return true

func _end_guard_conversation() -> void:
	_guard_dialogue = null
	$TownSecurityGuard.end_conversation()
	set_zone_modal(false)

func _consume_zone_input(event: InputEvent) -> bool:
	if _at_field(): return air_link.field._consume_zone_input(event)
	if _in_forest(): return false
	if is_instance_valid(_neighborhood_picker) and event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: _neighborhood_picker.cancel()
			KEY_UP: _neighborhood_picker.cycle(-1)
			KEY_DOWN: _neighborhood_picker.cycle(1)
			KEY_ENTER, KEY_E: _neighborhood_picker.confirm()
			_: return false
		return true
	if is_instance_valid(_guard_dialogue) and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		_guard_dialogue.dismiss()
		return true
	return super._consume_zone_input(event)

func _input(event: InputEvent) -> void:
	if island_link and island_link.shore and island_link.shore.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if indoor and room_id=="museum" and room.bugs.pack.input(event):
		get_viewport().set_input_as_handled()
		return
	if indoor:
		super._input(event)
		return
	if _at_field():
		super._input(event)
		return
	if _at_island_pier():
		super._input(event)
		return
	if _in_forest():
		var woods = _forest()
		if woods.guide.handle(event) or (woods.bugs and woods.bugs.pack.input(event)) or (woods.camp.host and woods.camp.input(event)):
			get_viewport().set_input_as_handled()
			return
		super._input(event)
		return
	if skydive != null:
		if skydive.handle(event): get_viewport().set_input_as_handled()
		return
	if is_instance_valid(maker_barn) and maker_barn.focused:
		maker_barn.handle(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B and flight_deck.notice.visible:
		_route_gamepad(event)
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(starlight) and starlight.open:
		if starlight.handle(event): get_viewport().set_input_as_handled()
		return
	if is_instance_valid(nursery) and nursery.opened:
		if nursery.handle(event): get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_neighborhood_picker) and event is InputEventJoypadButton:
		_route_gamepad(event)
		get_viewport().set_input_as_handled()
		return
	# Town's extra skating controls also claim B and Y. Let the active
	# flight or backpack handle those buttons before the skating router.
	var bag_button: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y
	if (town_flight != null and town_flight.active()) or (backpack != null and (backpack.is_open() or (bag_button and not town_skating.riding))):
		super._input(event)
		return
	if GAMEPAD.accepts(event, true) and not GAMEPAD.accepts(event):
		_route_gamepad(event)
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _route_gamepad(event: InputEvent) -> void:
	if _at_field():
		air_link.field._route_gamepad(event)
		return
	if flight_deck.notice.visible:
		_gamepad.update(event, true)
		if event is InputEventJoypadButton and event.pressed and event.device == _gamepad.device and not _gamepad_blurred:
			if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]:
				flight_deck.dismiss()
		return
	if is_instance_valid(_neighborhood_picker):
		if event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP: _neighborhood_picker.cycle(-1)
				JOY_BUTTON_DPAD_DOWN: _neighborhood_picker.cycle(1)
				JOY_BUTTON_A, JOY_BUTTON_X: _neighborhood_picker.confirm()
				JOY_BUTTON_B: _neighborhood_picker.cancel()
		return
	if not is_instance_valid(_guard_dialogue):
		if town_skating == null or (not town_skating.riding and GAMEPAD.accepts(event)):
			super._route_gamepad(event)
			return
		var blocked := _gamepad_input_blocked()
		var skate_action := _gamepad.update(event, blocked, true, town_skating.riding)
		player.gamepad_motion = Vector2.ZERO if blocked else _gamepad.move()
		if skate_action == "skate_toggle":
			town_skating.toggle(true)
		elif town_skating.riding:
			if skate_action == "grind":
				town_skating.request_grind()
			elif skate_action == "invert":
				town_skating.request_invert()
			else:
				town_skating.motion.skate_pad_action(skate_action)
		return
	var action := _gamepad.update(event, _gamepad_blurred, true)
	_gamepad.suspend()
	if action == "interact" and not _guard_dialogue.action_label.is_empty():
		_guard_dialogue.confirm()
	elif action in ["jump", "interact", "skate_back"]:
		_guard_dialogue.dismiss()


func current_zone_id() -> String:
	if _at_field(): return "airfield"
	if indoor: return super.current_zone_id()
	if cedar and cedar.inside(): return "neighborhood"
	return "beach" if _at_island_pier() else super.current_zone_id()


func _at_island_pier() -> bool:
	return ferry_link != null and ferry_link.on_island


func _beach_position() -> Vector3:
	if _at_island_pier(): return ferry_link.to_local(player.global_position)
	return super._beach_position()


func _ferry_landing() -> FERRY:
	if _at_island_pier(): return ferry_link.island
	return super._ferry_landing()


func _take_ferry() -> void:
	if changing: return
	super._take_ferry()
	if ferry_link and ferry_crossing.landing: ferry_link.begin()


func _physics_process(delta: float) -> void:
	if indoor:
		super._physics_process(delta)
		return
	if _at_field():
		var field = air_link.field
		if not field.airborne() and not field._zone_blocks_world(): super._physics_process(delta)
		field._physics_process(delta)
		return
	if ferry_link and ferry_crossing.landing:
		ferry_link.advance(delta)
		return
	if _at_island_pier():
		super._physics_process(delta)
		return
	if _in_forest():
		super._physics_process(delta)
		return
	if skydive != null:
		skydive.advance(delta)
		return
	# Pilots can clear the waterfront rail and descend beyond the ground mesh.
	# Keep the ferry and glider in charge while they own the player's motion.
	if (player.is_physics_processing() and not changing
			and player.global_position.y < (-2. if mainland else -.5)
			and not (mainland and mainland.coast and mainland.coast.active)
			and not (mainland and mainland.park and mainland.park.in_pool(player.global_position))):
		_reset_input_context()
		player.global_position = TOWN_ROUTES.BEACH_RETURN
		player.velocity = Vector3.ZERO
		flight_gear.recover_from_water()
	if town_skating != null and town_skating.reward.active:
		town_skating.tick_reward(delta)
		return
	if is_instance_valid(park_benches): park_benches.prepare()
	super._physics_process(delta)
	if is_instance_valid(park_benches): park_benches.match_avatar()

func _turn_arena_view(relative: Vector2, sensitivity: float) -> void:
	if _at_field() and air_link.field.airborne():
		air_link.field._turn_arena_view(relative,sensitivity)
		return
	if _in_forest(): _forest()._framing = false
	super._turn_arena_view(relative, sensitivity)
	if town_skating != null and town_skating.riding and not relative.is_zero_approx():
		town_skating.camera_follow.note_look()

func _reset_zone_inputs() -> void:
	if skydive != null: skydive.reset_controls()
	super._reset_zone_inputs()
	if is_instance_valid(maker_barn): maker_barn.cancel_pointer()
	if town_skating != null:
		town_skating.motion.grind.buffer = 0.0

func _ensure_nursery() -> void:
	if is_instance_valid(nursery): return
	if OS.has_feature("web"):
		var account := get_node_or_null("/root/WillowbrookBrowserSession")
		if account == null or not account.nursery_potting_available(): return
	nursery = NURSERY.new()
	nursery.name = "NurseryPotting"
	add_child(nursery)
	nursery.setup(self)
	if $TownLayout.has_node("TownStream"):
		$TownLayout/TownStream.link_trim(nursery.get_node_or_null("LittleNurseryBlender"))
	for item in nursery.get_children():
		if item is Node3D and item.name != "LittleNurseryBlender":
			_detail_range(item, 27)

func _ensure_starlight() -> void:
	if is_instance_valid(starlight): return
	if OS.has_feature("web"):
		var account := get_node_or_null("/root/WillowbrookBrowserSession")
		if account == null or not account.starlight_available(): return
	starlight = STARLIGHT.new()
	starlight.name = "StarlightRhythm"
	add_child(starlight)
	starlight.setup(self)

func _tick_zone(delta: float) -> void:
	if indoor: return
	if _at_field(): return
	if _at_island_pier(): return
	if _in_forest():
		_forest().stream_tick(delta)
		return
	if not _flight_queued and OS.has_feature("web") and player.position.distance_squared_to($BalloonStop/Board.global_position)<196.0:
		_flight_queued = true
		var cover = JavaScriptBridge.get_interface("WillowbrookTakeoff")
		if cover!=null: cover.prepare()
	if is_instance_valid(mowing): mowing.tick(delta)
	_ensure_nursery()
	_ensure_starlight()
	if town_skating != null:
		town_skating.step(delta)
	if town_progress != null:
		town_progress.present_garden(delta)

func set_zone_modal(open: bool) -> void:
	super.set_zone_modal(open)
	# The walk-in home owns a separate canvas. Keep Town's sticks and
	# quest buttons off the aquarium and furniture controls.
	if room_id=="home" and interiors and interiors.inside and room:
		$WorldHUD.visible = not (open and room.is_modal_open())
		# Town progression stops ticking indoors. Refresh its browser buttons now.
		if town_progress: town_progress._sync_marker()


func _update_zone_controls(blocked: bool) -> void:
	if town_skating != null:
		town_skating.fit_controls(blocked or _at_field())

func _unhandled_key_input(event: InputEvent) -> void:
	if _at_field():
		super._unhandled_key_input(event)
		return
	if _in_forest():
		super._unhandled_key_input(event)
		return
	if skydive != null: return
	if flight_deck.notice.visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_E]:
		flight_deck.dismiss()
		get_viewport().set_input_as_handled()
		return
	if town_skating != null and not _world_input_blocked() and event is InputEventKey and event.pressed and not event.echo and town_skating.key(event):
		get_viewport().set_input_as_handled()
		return
	super._unhandled_key_input(event)

func _zone_owns_interaction() -> bool:
	if town_skating == null or not town_skating.riding:
		return false
	return true

func _shop_controls() -> bool:
	if not _at_island_pier(): return false
	var entrance = ferry_link.coast.dive_shop
	return not entrance.failed and (entrance.inside or entrance.near_door() or _near_at(DIVE_DOOR,2.25))


func _interact() -> void:
	if player.shore_step.is_valid():
		if island_link and island_link.shore: island_link.shore.interact()
		return
	if island_link and island_link.prompt()!="":
		island_link.open()
		return
	if interiors and interiors.inside:
		if interiors.near_exit() and _interaction_text()!="Tag":
			if not _world_input_blocked(): interiors.open(room_id)
		else:
			super._interact()
		return
	if _at_field():
		if not _world_input_blocked():
			if _near_dash(): _enter_dash()
			else: air_link.field._interact()
		return
	if _shop_controls():
		ferry_link.coast.dive_shop.interact()
		return
	if _at_island_pier():
		super._interact()
		return
	if _in_forest():
		if not _world_input_blocked(): _forest()._town_extra_interact()
		return
	if is_instance_valid(park_benches) and park_benches.seated:
		if not _world_input_blocked(): park_benches.stand()
		return
	if town_skating != null:
		if town_skating.wipeout.active():
			return
		if not _world_input_blocked() and town_skating.try_recover_board():
			return
		if town_skating.riding:
			town_skating.toggle()
			return
	if backpack != null and not _world_input_blocked() and super._normal_interaction_text().is_empty() and backpack.pickup():
		return
	super._interact()

func _zone_blocks_world() -> bool:
	if _at_field(): return air_link.field._zone_blocks_world()
	return town_skating != null and town_skating.wipeout.active()

func _request_world_jump() -> void:
	if player.shore_step.is_valid(): return
	if _at_field():
		air_link.field._request_world_jump()
		return
	if _in_forest():
		if not _world_input_blocked(): _forest()._request_world_jump()
		return
	if is_instance_valid(park_benches) and park_benches.seated: return
	if is_instance_valid(mowing) and mowing.pushing: return
	if town_skating != null and town_skating.riding:
		if not _world_input_blocked():
			town_skating.motion.ollie()
		return
	super._request_world_jump()

func _zone_jump_active() -> bool:
	if player.shore_step.is_valid(): return false
	if _in_forest(): return _forest()._zone_jump_active()
	if is_instance_valid(park_benches) and park_benches.seated: return false
	if is_instance_valid(mowing) and mowing.pushing: return false
	return (town_skating != null and town_skating.riding) or super._zone_jump_active()

func network_skate_pose() -> Dictionary:
	if town_skating == null:
		return {}
	return SKATE_PRESENCE.capture(player, town_skating.rider, town_skating.motion, town_skating.riding, town_skating.dropped_board, mainland != null and mainland.park != null)

func _setup_zone_player() -> void:
	if get_tree().has_meta("airfield_dash") and get_tree().has_meta("dash_return"): return
	if get_tree().has_meta("dash_return"):
		get_tree().remove_meta("dash_return")
		player.global_position = $DashDepot/Board.global_position+Vector3(0,.12,1)
		look_yaw = 0
		player.rotation.y = look_yaw
		return
	if get_tree().has_meta("balloon_return"):
		get_tree().remove_meta("balloon_return")
		player.global_position = $BalloonStop/Return.global_position
		look_yaw = PI
		player.rotation.y = look_yaw
		return
	if SKYHILL_LINK.take_return(get_tree()):
		var arrival: Marker3D = $TownLayout/SkyhillTrailhead/TownReturn
		player.global_position = arrival.global_position
		look_yaw = arrival.global_rotation.y
		player.rotation.y = look_yaw
		return
	if get_tree().has_meta("pond_start_here"):
		get_tree().remove_meta("pond_start_here")
		player.position = Vector3(-16.7,.04,44.65)
		look_yaw = PI
		player.rotation.y = PI
	if get_tree().has_meta("park_mowing_start_here"):
		get_tree().remove_meta("park_mowing_start_here")
		player.position=MOWING.START
		look_yaw=0.0
		player.rotation.y=0.0
	if get_tree().has_meta("garden_start_here"):
		get_tree().remove_meta("garden_start_here")
		player.position = Vector3(20,.04,43.0)
		look_yaw = PI
		player.rotation.y = look_yaw
	if get_tree().has_meta("starlight_start_here"):
		get_tree().remove_meta("starlight_start_here")
		player.position = Vector3(54,.04,-43.6)
		look_yaw = 0.0
		player.rotation.y = 0.0
	if get_tree().has_meta("nursery_start_here"):
		get_tree().remove_meta("nursery_start_here")
		player.position = NURSERY.AT+NURSERY.WORKER
		look_yaw = 0.0
		player.rotation.y = 0.0
	if get_tree().has_meta("airfield_town_return"):
		get_tree().remove_meta("airfield_town_return")
		player.position = $AirMail/Return.global_position
		look_yaw = PI
		player.rotation.y = look_yaw
	if get_tree().has_meta(SKATE_QUEST.RETURN):
		get_tree().remove_meta(SKATE_QUEST.RETURN)
		player.position = $TownLayout/TownScenery/Recreation/SkateEntrance/Return.global_position
		look_yaw = 0.0
		player.rotation.y = look_yaw
	if get_tree().has_meta("paintball_town_return"):
		get_tree().remove_meta("paintball_town_return")
		player.position = TOWN_ROUTES.ARENA_DOOR + Vector3(0,0.04,1.6)
		look_yaw = PI
		player.rotation.y = look_yaw

func sync_bank_elevator(snapshot: Array) -> void:
	flight_deck.sync(snapshot)

func bank_elevator_denied() -> void:
	flight_deck.denied()

func network_town_flight_pose() -> Dictionary:
	if skydive != null: return skydive.sample()
	var glide := town_flight.sample() if town_flight != null else {}
	if not glide.is_empty(): return glide
	return flight_gear.network_pose() if flight_gear != null else {}

func _update_zone_cutaway() -> bool:
	if indoor: return true
	if _in_forest():
		var woods = _forest()
		var village = woods.forest.get("village")
		return village!=null and village.near_cabin(woods.local_walker())
	return false


func _update_camera(delta := 0.0) -> void:
	if skydive != null: return
	if town_flight != null and town_flight.active() and camera != null:
		town_flight.camera_pose(camera, delta)
		return
	if flight_deck != null and flight_deck.riding and camera != null:
		flight_deck.update_ride_camera(camera)
		return
	super._update_camera(delta)
	if indoor and room_id=="museum": room.focus_gallery()

func restore_walking_camera(yaw: float) -> void:
	look_yaw = wrapf(yaw, -PI, PI)
	player.rotation.y = look_yaw
	camera_tight = false
	_update_walking_camera(0.0, true)
	camera.reset_physics_interpolation()

func _town_room_at() -> Dictionary:
	if player.global_position.y > 2.0 or flight_deck.on_roof(player.global_position):
		return {}
	var target := super._town_room_at()
	if cedar and cedar.inside(): target = cedar.target()
	if target.get("id")=="home":
		if not _linked_home(target): return target
		if target.plot!=interiors.home.plot: return {}
	if interiors and interiors.frames.has(target.get("id","")):
		target.prompt = interiors.prompt(target.id)
		if target.prompt.is_empty(): return {}
	if library_link and not library_link.failed and target.get("id") == "library":
		if not library_link.can_open(): return {}
		target.prompt = "Open Library"
	return target


func _linked_home(target: Dictionary) -> bool:
	if not interiors or not interiors.home or target.get("id")!="home": return false
	var plot := int(target.get("plot",-1))
	return plot>=0 and plot<interiors.home.doors.size() and _pets_account().home_visits_available()


func visit_ejected() -> void:
	if interiors and interiors.home and interiors.id=="home" and interiors.home.guest:
		interiors.home.cancel("This home is no longer open to visitors.")
		return
	super.visit_ejected()


func _enter_room(target: Dictionary) -> void:
	if _linked_home(target):
		interiors.home.begin(target.plot,target.get("guest",false))
		return
	if library_link and not library_link.failed and target.id == "library":
		library_link.open()
	else:
		super._enter_room(target)

func _enter_room_confirmed(target: Dictionary) -> void:
	if target.id!="home" and interiors and interiors.frames.has(target.id):
		interiors.open(target.id)
	else:
		super._enter_room_confirmed(target)


func _update_walking_camera(delta := 0.0, check_collision := false) -> void:
	if interiors and interiors.camera_across:
		if interiors.follow_through_door(): return
		# The lens has changed coordinate spaces. Never interpolate
		# between the Town and the distant room.
		super._update_walking_camera(delta,true)
		camera.reset_physics_interpolation()
		return
	super._update_walking_camera(delta,check_collision)


func _walking_arm(arm: Vector3) -> Vector3:
	if _at_island_pier() and ferry_link.coast.dive_shop.swing>.82:
		return ferry_link.coast.dive_shop.guide_camera(arm)
	if library_link and library_link.swing>.82:
		return library_link.guide_camera(arm)
	return arm


func _normal_interaction_text() -> String:
	if player.shore_step.is_valid(): return ""
	if island_link:
		var terminal: String = island_link.prompt()
		if terminal!="": return terminal
	if interiors and interiors.inside:
		if _world_input_blocked(): return ""
		if interiors.near_exit(): return interiors.prompt(room_id)
		return super._normal_interaction_text()
	if _at_field():
		if _world_input_blocked(): return ""
		return "Air Mail Dash" if _near_dash() else air_link.field._interaction_text()
	if _shop_controls(): return ferry_link.coast.dive_shop.prompt()
	if _at_island_pier(): return super._normal_interaction_text()
	if _in_forest(): return "" if _world_input_blocked() else _forest()._town_extra_prompt()
	var existing := super._normal_interaction_text()
	if not existing.is_empty() or backpack == null or _world_input_blocked():
		return existing
	return backpack.prompt()

func _zone_exit_prompt() -> String:
	if indoor: return ""
	if _at_island_pier(): return ""
	var elevator := flight_deck.prompt()
	if not elevator.is_empty():
		return elevator
	var launch := town_flight.prompt() if town_flight != null else ""
	if not launch.is_empty():
		return launch
	var point: Marker3D = $TownLayout/SkyhillTrailhead/InteractPoint
	var local := point.to_local(player.global_position)
	return "Visit Skyhill Park" if absf(local.y) <= 1.1 and Vector2(local.x, local.z).length() <= 2.4 else ""

func _try_zone_exit() -> bool:
	if indoor: return false
	if _at_island_pier(): return false
	if flight_deck.try_interact():
		return true
	if town_flight != null and town_flight.try_launch():
		return true
	if _zone_exit_prompt().is_empty():
		return false
	_visit_skyhill()
	return true


func _visit_skyhill() -> void:
	if skyhill_trail:
		skyhill_trail.shortcut()
		return
	var session := get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	var tree := get_tree()
	changing = true
	var result := await SKYHILL_LINK.enter(tree, arena_avatar.get_meta("avatar_id", ""), arena_avatar.get_meta("style", "-----"))
	if result != OK:
		changing = false
		push_error("Couldn't open Skyhill Park: %s" % error_string(result))
	elif session != null:
		session.suspend_zone_for(self)


func _try_door() -> void:
	if changing or not _near_door():
		return
	var account := get_node_or_null("/root/WillowbrookBrowserSession") if OS.has_feature("web") else null
	if account != null and account.has_method("can_show_paintball_lobby") and account.admitted and account.zone=="town":
		if paintball_lobby_view == null:
			var panel_script := load("res://game/network/paintball/online_paintball_view.gd") as Script
			paintball_lobby_view = panel_script.new()
			add_child(paintball_lobby_view)
			paintball_lobby_view.setup(self,get_node("WorldHUD"),account,false)
		paintball_lobby_view.open_lobby()
		return
	_enter_solo_paintball()

func _enter_solo_paintball() -> void:
	if changing or not _near_door(): return
	changing = true
	var tree := get_tree()
	var result := await TRAVEL.change(tree,ARENA)
	if result == OK and not tree.has_meta("paintball_practice_test"):
		tree.set_meta("paintball_single_player",true)
	if result != OK:
		changing = false
		push_error("Couldn't load the destination map: %s" % error_string(result))


func _world_primary_action() -> bool:
	if _at_field(): return air_link.field._world_primary_action()
	if _in_forest(): return _forest()._world_primary_action()
	return super._world_primary_action()


func _zone_local_actions_paused() -> bool:
	return _in_forest() and _forest()._riding


func _fit_zone_hud(width: float, scale_factor: float) -> void:
	if indoor and room_id=="museum": room._fit_zone_hud(width,scale_factor)
	if _at_field(): air_link.field._fit_zone_hud(width,scale_factor)
	if _full_trail and crossing.stage == CROSSING.Step.READY:
		_forest()._fit_zone_hud(width,scale_factor)


func sync_wheel(slots: Array, id: int, failed := false) -> void:
	if _in_forest(): _forest().sync_wheel(slots,id,failed)


func sync_bugs(data: Dictionary, id: int) -> void:
	if indoor and room_id=="museum": room.sync_bugs(data,id)
	if _in_forest(): _forest().sync_bugs(data,id)


func camp_notice(text: String) -> void:
	if _in_forest(): _forest().camp_notice(text)


func woods_yaw() -> float:
	if _in_forest(): return _forest().woods_yaw()
	return player.rotation.y-crossing.global_rotation.y if crossing else player.rotation.y


func draw_woods_peer(peer: Dictionary, carrying: bool) -> void:
	if _in_forest(): _forest().draw_woods_peer(peer,carrying)


func pose_camper(id: int, peer: Dictionary) -> bool:
	return _in_forest() and _forest().pose_camper(id,peer)

func _toggle_walking_view() -> bool:
	if _at_field():
		if air_link.field._tower: return false
		if air_link.field.airborne(): return air_link.field._toggle_walking_view()
	return super._toggle_walking_view()

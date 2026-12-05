extends "res://game/map.gd"
## Town owns its layout, home exteriors, progression and vehicle mounts.

const ARENA := "res://game/arena.tscn"
const TOWN_LAYOUT = preload("res://game/town_layout.gd")
const SKYHILL_LINK := preload("res://game/skyhill/town_link.gd")


const TOWN_FLIGHT := preload("res://game/skyhill/town_glider.gd")
var town_flight: TOWN_FLIGHT
const FLIGHT_DECK := preload("res://game/skyhill/town_flight_deck.gd")
@onready var flight_deck: FLIGHT_DECK = $TownLayout/TownScenery/ShopsAndLots/WillowBank/BankFlightDeck
var paintball_lobby_view: Node
const BACKPACK := preload("res://game/inventory/town_backpack.gd")
var backpack: BACKPACK


func _sync_town_home_exteriors() -> void:
	var town_layout := get_node_or_null("TownLayout")
	if town_layout == null:
		return
	var rows: Array = []
	var account := _pets_account()
	if OS.has_feature("web") and account != null and account.pets_available():
		rows = account.town_home_exteriors()
	else:
		var own: Variant = profile_snapshot().get("home")
		if own is Dictionary and own.get("variant") in ["cottage","family"]:
			rows.append({"plot": own.get("plot",-1),"variant":own.variant})
	if rows != _home_exterior_rows:
		_home_exterior_rows = rows.duplicate(true)
		town_layout.set_home_exteriors(rows)

func _build_town() -> void:
	door_position = TOWN_LAYOUT.ARENA_DOOR
	var town := $TownLayout
	playground.bind_layout(town)
	_sync_town_home_exteriors()


func _build_town_features(hud: CanvasLayer) -> void:
	# Roof jump guards affect the player but not the camera sweep.
	player.set_collision_mask_value(3, true)
	flight_deck.setup(self, player, hud)
	town_flight = TOWN_FLIGHT.new()
	town_flight.name = "TownGlider"
	add_child(town_flight)
	town_flight.setup(self, flight_deck, hud)
	backpack = BACKPACK.new()
	backpack.name = "TownBackpack"
	add_child(backpack)
	backpack.setup(self,player,hud)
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


func _setup_zone_player() -> void:
	if SKYHILL_LINK.take_return(get_tree()):
		var arrival: Marker3D = $TownLayout/SkyhillTrailhead/TownReturn
		player.global_position = arrival.global_position
		look_yaw = arrival.global_rotation.y
		player.rotation.y = look_yaw
		return
	if get_tree().has_meta("paintball_town_return"):
		get_tree().remove_meta("paintball_town_return")
		player.position = TOWN_ROUTES.ARENA_DOOR + Vector3(0,0.04,1.6)
		look_yaw = PI
		player.rotation.y = look_yaw

func sync_bank_elevator(snapshot: Array) -> void:
	flight_deck.sync(snapshot)

func bank_elevator_denied() -> void:
	flight_deck.denied()

func _physics_process(delta: float) -> void:
	if town_flight != null and town_flight.active():
		town_flight.advance(delta)
		if town_flight.active():
			_update_camera(delta)
		return
	super._physics_process(delta)

func _consume_zone_input(event: InputEvent) -> bool:
	return town_flight != null and town_flight.controls(event)

func network_town_flight_pose() -> Dictionary:
	return town_flight.sample() if town_flight != null else {}

func _update_camera(delta := 0.0) -> void:
	if town_flight != null and town_flight.active() and camera != null:
		town_flight.camera_pose(camera, delta)
		return
	if flight_deck != null and flight_deck.riding and camera != null:
		flight_deck.update_ride_camera(camera)
		return
	super._update_camera(delta)

func restore_walking_camera(yaw: float) -> void:
	look_yaw = wrapf(yaw, -PI, PI)
	player.rotation.y = look_yaw
	camera_tight = false
	_update_walking_camera(0.0, true)
	camera.reset_physics_interpolation()

func _town_room_at() -> Dictionary:
	if flight_deck.on_roof(player.global_position):
		return {}
	return super._town_room_at()

func _input(event: InputEvent) -> void:
	if backpack != null:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_I or (backpack.is_open() and event.physical_keycode == KEY_ESCAPE):
				backpack.toggle()
				get_viewport().set_input_as_handled()
				return
			if backpack.is_open():
				match event.physical_keycode:
					KEY_LEFT: backpack.navigate(Vector2i.LEFT)
					KEY_RIGHT: backpack.navigate(Vector2i.RIGHT)
					KEY_UP: backpack.navigate(Vector2i.UP)
					KEY_DOWN: backpack.navigate(Vector2i.DOWN)
					KEY_ENTER:
						if get_viewport().gui_get_focus_owner() not in backpack.slots:
							return
						backpack.choose_current()
					_: return
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventJoypadButton and (_gamepad.device < 0 or _gamepad.device == event.device) and not _gamepad_blurred:
			if event.button_index == JOY_BUTTON_Y:
				if event.pressed: backpack.toggle()
				get_viewport().set_input_as_handled()
				return
			if backpack.is_open() and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
				if event.button_index == JOY_BUTTON_A: _gamepad.update(event,true)
				if event.pressed:
					match event.button_index:
						JOY_BUTTON_A: backpack.choose_current()
						JOY_BUTTON_B: backpack.close()
						JOY_BUTTON_DPAD_UP: backpack.navigate(Vector2i.UP)
						JOY_BUTTON_DPAD_DOWN: backpack.navigate(Vector2i.DOWN)
						JOY_BUTTON_DPAD_LEFT: backpack.navigate(Vector2i.LEFT)
						JOY_BUTTON_DPAD_RIGHT: backpack.navigate(Vector2i.RIGHT)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B:
		if (town_flight != null and town_flight.active()) or (flight_deck != null and flight_deck.notice.visible):
			_route_gamepad(event)
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _route_gamepad(event: InputEvent) -> void:
	if town_flight != null and town_flight.active():
		var blocked := _gamepad_blurred or _zone_local_actions_paused()
		_gamepad.update(event, blocked)
		town_flight.set_pad(Vector2.ZERO if blocked else _gamepad.move())
		if not blocked and event is InputEventJoypadButton and event.device == _gamepad.device and event.pressed and event.button_index == JOY_BUTTON_B:
			town_flight.return_to_roof()
		return
	if flight_deck.notice.visible:
		_gamepad.update(event, true)
		if event is InputEventJoypadButton and event.pressed and event.device == _gamepad.device and not _gamepad_blurred:
			if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]:
				flight_deck.dismiss()
		return
	super._route_gamepad(event)

func _unhandled_key_input(event: InputEvent) -> void:
	if flight_deck.notice.visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_E]:
		flight_deck.dismiss()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_key_input(event)

func _normal_interaction_text() -> String:
	var existing := super._normal_interaction_text()
	if not existing.is_empty() or backpack == null or _world_input_blocked():
		return existing
	return backpack.prompt()

func _interact() -> void:
	if backpack != null and not _world_input_blocked() and super._normal_interaction_text().is_empty() and backpack.pickup():
		return
	super._interact()

func _zone_exit_prompt() -> String:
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
	if flight_deck.try_interact():
		return true
	if town_flight != null and town_flight.try_launch():
		return true
	if _zone_exit_prompt().is_empty():
		return false
	var session := get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	var tree := get_tree()
	changing = true
	var result := SKYHILL_LINK.enter(tree, arena_avatar.get_meta("avatar_id", ""))
	if result != OK:
		changing = false
		push_error("Couldn't open Skyhill Park: %s" % error_string(result))
	elif session != null:
		session.suspend_zone_for(self)
	return true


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
	var result := tree.change_scene_to_file(ARENA)
	if result == OK and not tree.has_meta("paintball_practice_test"):
		tree.set_meta("paintball_single_player",true)
	if result != OK:
		changing = false
		push_error("Couldn't load the destination map: %s" % error_string(result))

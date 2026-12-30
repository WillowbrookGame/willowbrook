extends Node3D

signal dialog_opened
signal dialog_closed

const FISHING = preload("res://game/fishing_game.gd")
const CAST_SOUND = preload("res://game/beach_audio/cast_whoosh.wav")
const LAND_SOUND = preload("res://game/beach_audio/splash_12.ogg")
const WAVE_PATH := "res://game/beach_audio/gentle_waves_stereo.wav"
const NIBBLE_SOUND = preload("res://game/beach_audio/fish_nibble.wav")
const BITE_SOUND = preload("res://game/beach_audio/bite_reel.wav")
const CATCH_SOUND = preload("res://game/beach_audio/catch_splash.wav")
const INTERACTION := 3.0
const WATER_Y := -0.17
const MAX_CAST := 17.0
const HELD_ROD_LENGTH := 1.65
const CORK_GRIP := .075 # Fraction along the normalized pier rod, measured from the butt.
const METER = preload("res://game/fishing_reel_meter.gd")
const LANDING = preload("res://game/fishing_landing.gd")
const GUIDE = preload("res://game/fishing_guide.gd")
var guide: GUIDE
var reel_hud: METER
var landed: LANDING
var _last_float := Vector3.ZERO
var _pull_kick := 0.0
var _note_position := Vector2.ZERO
var _next_finish_attempt := 0
var _mouse_hold := false
var _key_hold := false
var _touch_hold := -1
var _pad_hold := -1
var _announced_hold := false
var _heartbeat_due := 0
const HUD_FIT = preload("res://game/hud_fit.gd")
const PHOTO_BOOK = preload("res://game/photo_book_ui.gd")
const REEF_PHOTOS = preload("res://game/scuba/reef_photos.gd")
const THUMB_PATH := "res://game/fish_thumbs/"
var game: FISHING
const PROX = preload("res://game/npc_proximity.gd")
var _account: Node
var _fishing_pending: Dictionary = {}
var _sale_quote_id := ""
var _online_cast_id := ""
var _client_pop_at := -1.0
var _client_inventory_at := -1.0
var _remote_rods: Dictionary = {}
var _cast_cancelled := ""
var player: CharacterBody3D
var layout: Node3D
var avatar: Node3D
var _turning_actor: Node3D
var _resting_yaw := 0.0
var held_rod: Node3D
var skeleton: Skeleton3D
var arm_index := -1
var wrist_index := -1
var arm_pose: Quaternion
var player_animation: AnimationPlayer
# The online population intentionally omits species until a catch is confirmed.
# Use the same jointed silhouette for every target, offline and online.
const SHADOW_FISH := preload("res://game/fish_art/Clownfish.glb")
var shadow_nodes: Dictionary[int, Node3D] = {}
@onready var _shadow_ink := _paint(Color("#23616b"))
var bobber: MeshInstance3D
var aim_ring: MeshInstance3D
var actions_suspended := false
var session_only := false
var _aim_timer := 0.0
var fishing_line: MeshInstance3D
var cast_origin := Vector3.ZERO
var cast_tip := Vector3.ZERO
var ripples: Array[MeshInstance3D] = []
var droplets: Array[MeshInstance3D] = []
var water_time := 0.0
var cast_audio: AudioStreamPlayer
var plop_audio: AudioStreamPlayer
var wave_audio: AudioStreamPlayer
var nibble_audio: AudioStreamPlayer
var last_sounded_nibble := -1
var bite_audio: AudioStreamPlayer
var catch_audio: AudioStreamPlayer
var splash_pending := false
var overlay: CenterContainer
var dialog_panel: PanelContainer
var dialog_padding: MarginContainer
var dialog_column: VBoxContainer
var heading: Label
var sale_cards: VBoxContainer
var sale_total: Label
var secondary: Button
var dialog: Label
var primary: Button
var status: Label
var cast_button: Button
var put_away_button: Button
var book_button: Button
var photo_book: Control
var _zone_help: Label
var _zone_title: Label
var _compact_actions := false
var stats: Label
var sale_mode := false
var note_time := 0.0

func setup(body: CharacterBody3D, scenery: Node3D, canvas: CanvasLayer, character: Node3D, animation: AnimationPlayer, town_profile: RefCounted = null) -> void:
	session_only = OS.has_feature("web")
	var fishing_path := "" if get_tree().has_meta("willowbrook_separate_profile") else "user://fishing_profile.cfg"
	game = FISHING.new(String(get_tree().get_meta("fishing_save_override",fishing_path)))
	if not session_only and not get_tree().has_meta("fishing_save_override"):
		game.attach_town_profile(town_profile)
	player = body
	layout = scenery
	avatar = character
	player_animation = animation
	skeleton = character.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
	arm_index = skeleton.find_bone("arm-right")
	wrist_index = skeleton.find_bone("wrist-right")
	animation.play("holding-right")
	animation.advance(0)
	arm_pose = skeleton.get_bone_pose_rotation(arm_index)
	animation.play("idle")
	animation.advance(0)
	held_rod = layout.make_rod(HELD_ROD_LENGTH)
	add_child(held_rod)
	held_rod.hide()
	bobber = _shape(Color("#ff7245"),Vector3(.21,.27,.21))
	bobber.hide()
	add_child(bobber)
	aim_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .44
	ring.outer_radius = .52
	ring.rings = 16
	ring.ring_segments = 6
	aim_ring.mesh = ring
	var aim_mat := _paint(Color("#fff7c5cf"))
	aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aim_ring.material_override = aim_mat
	aim_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_ring.scale.y = .18
	add_child(aim_ring)
	aim_ring.hide()
	fishing_line = MeshInstance3D.new()
	fishing_line.mesh = ImmediateMesh.new()
	fishing_line.material_override = _paint(Color("#f6ead9"))
	add_child(fishing_line)
	if OS.has_feature("web"):
		var account := get_node_or_null("/root/WillowbrookBrowserSession")
		if account != null and account.has_method("send_fishing"):
			use_fishing_account(account)
	if _account == null:
		game.start_population([], layout.is_water)
	else:
		game.set_water_validator(layout.is_water)
	_build_water_effects()
	_build_beach_audio()
	_build_hud(canvas)
	get_window().focus_exited.connect(_release_reel_inputs)
	Input.joy_connection_changed.connect(_reel_controller_connection)
	_update_stats()

func use_fishing_account(account: Node) -> void:
	_account = account
	game.population.clear()
	_account.fishing_reply.connect(_on_fishing_reply)
	# Shared Reef rewards arrive even when swimming pauses the fishing tick.
	if _account.has_signal("star_balance_changed"):
		_account.star_balance_changed.connect(_on_star_balance_changed)

func _on_star_balance_changed(balance: int) -> void:
	game.stars = balance
	_update_stats()

func _ask_fishing(operation: String, fields: Dictionary = {}) -> bool:
	if not _fishing_pending.is_empty():
		return false
	if not _account.admitted:
		_note("Reconnect to fish and keep your catch saved.")
		return false
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	if not _account.send_fishing(operation,id,fields):
		_note("Connection lost. Reconnect to manage your saved fish.")
		return false
	_fishing_pending = {"id":id,"operation":operation,"at":Time.get_ticks_msec()}
	if book_button != null:
		book_button.disabled = true
	return true

func _on_fishing_reply(message: Dictionary) -> void:
	if _fishing_pending.get("id") != message.get("requestId"):
		return
	_fishing_pending.clear()
	if book_button != null:
		book_button.disabled = false
	var op: String = message.operation
	var success: bool = message.ok
	var info: String = String(message.get("error",message.get("text","")))
	_sync_online_fishing(0.0)
	if not info.is_empty():
		_note(info)
	match op:
		"equip":
			if success:
				_equip_hint()
		"cast":
			if success and not game.line.is_empty():
				cast_audio.play()
				splash_pending = true
				last_sounded_nibble = -1
		"reel":
			nibble_audio.stop()
			bite_audio.stop()
			if success and message.get("caught") is Dictionary:
				var caught := _species(String(message.caught.get("type","")))
				if not caught.is_empty():
					catch_audio.play()
					_show_catch(caught,bool(message.get("newDiscovery",false)))
			elif game.phase() != "reeling":
				plop_audio.stop()
				plop_audio.play()
		"quote":
			if success and message.get("quote") is Dictionary:
				var quote: Dictionary = message.quote
				var entries: Array[Dictionary] = []
				for item: Dictionary in quote.items:
					var fish := _species(String(item.get("type","")))
					if not fish.is_empty():
						entries.append(fish)
				_sale_quote_id = quote.quoteId
				_show_sale_quote({"items":entries,"total":int(quote.total)})
			else:
				_show_dialog("Marina",info,false)
		"sell":
			_sale_quote_id = ""
			_show_dialog("Sale Complete" if success else "Sale Not Completed",info,false)
			primary.text = "Back to the Beach" if success else "Close"

func _species(id: String) -> Dictionary:
	for fish: Dictionary in FISHING.CATALOG:
		if fish.id == id:
			return fish
	return {}

func _sync_online_fishing(delta: float) -> void:
	if not _account.admitted:
		_finish_landing()
		var had_synced := _client_inventory_at != -1.0
		game.equipped = false
		game.line.clear()
		game.population.clear()
		game.inventory.clear()
		game.discovered.clear()
		game.stars = 0
		_client_inventory_at = -1.0
		_client_pop_at = -1.0
		_sync_remote_casts({})
		var had_book := photo_book != null and photo_book.visible
		if photo_book != null and (had_book or had_synced):
			photo_book.configure_tabs(_fishing_book_tabs())
			photo_book.hide()
		if book_button != null:
			book_button.disabled = false
		if not _fishing_pending.is_empty() or sale_mode:
			_fishing_pending.clear()
			_sale_quote_id = ""
			_show_dialog("Fishing paused","Connection lost. Sign in again to check your saved fish and stars.",false)
		elif had_book:
			dialog_closed.emit()
		_update_stats()
		return
	var view: Dictionary = _account.fishing_snapshot()
	var world: Dictionary = _account.fishing_world()
	var live: Dictionary = world.get("fishingVisual",{}) if float(world.get("serverTime",-1)) > float(view.get("_received_at",-1)) else {}
	var cast: Variant = view.get("cast") if live.is_empty() else live.get("cast")
	game.equipped = bool(view.get("equipped",false) if live.is_empty() else live.get("equipped",false))
	game.stars = _account.saved_stars()
	var receipt := float(view.get("_received_at",-1))
	if _client_inventory_at != receipt:
		_client_inventory_at = receipt
		game.inventory.clear()
		for item: Dictionary in view.get("inventory",[]):
			game.inventory.append(String(item.get("type","")))
		game.discovered = game._dedupe_species(view.get("discovered",[]))
		if photo_book != null and photo_book.visible:
			photo_book.configure_tabs(_fishing_book_tabs())
	var now := float(_account.fishing_now())
	if cast is Dictionary and String(cast.id) != _cast_cancelled and not actions_suspended and now <= float(cast.expiresAt):
		_online_cast_id = String(cast.id)
		var start := float(cast.startedAt)
		var nibbles: Array[float] = []
		for n: float in cast.nibbles:
			nibbles.append((n-start)/1000.0)
		game.line = {"position":Vector3(float(cast.x),0,float(cast.z)),"age":maxf(0.,(now-start)/1000.),"empty":cast.get("biteAt")==null,"bite_at":(float(cast.get("biteAt",start))-start)/1000. if cast.get("biteAt")!=null else INF,"nibbles":nibbles,"expires_at":(float(cast.expiresAt)-start)/1000.}
		game.line["fish_id"] = String(cast.fishId).hash() if cast.get("fishId") != null else -1
		if cast.get("reel") is Dictionary:
			game.line["reel"] = {
				"start": (float(cast.reel.start)-start)/1000.0,
				"step": int(cast.reel.step),
				"tension": float(cast.reel.tension),
				"progress": float(cast.reel.progress),
				"heldUntil": int(cast.reel.heldUntil),
				"red": int(cast.reel.red),
			}
			FISHING.simulate_reel(game.line.reel,game.line.age)
	else:
		if not game.line.is_empty() and _fishing_pending.is_empty() and game.equipped:
			_note("No bite. Cast again!" if game.line.empty else "It got away. Cast again!")
		_online_cast_id = ""
		game.line.clear()
	var world_tick := float(world.get("serverTime",-1))
	if _client_pop_at != world_tick:
		_client_pop_at = world_tick
		var previous := {}
		for entry: Dictionary in game.population:
			previous[entry.id] = entry.position
		game.population.clear()
		for fish: Dictionary in world.get("fishPopulation",[]):
			var heading := Vector3(float(fish.get("headingX",0)),0,float(fish.get("headingZ",-1)))
			var id := String(fish.id).hash()
			var target := Vector3(float(fish.x),0,float(fish.z))
			game.population.append({"id":id,"position":previous.get(id,target),"target":target,"reserved":fish.get("reserved",false) == true,"heading":heading,"size":float(fish.size)})
	for entry: Dictionary in game.population:
		entry.position = (entry.position as Vector3).lerp(entry.target,1.0-exp(-14.0*maxf(0.0,delta)))
	if not _fishing_pending.is_empty() and Time.get_ticks_msec()-int(_fishing_pending.at) > 5500:
		var selling: bool = _fishing_pending.operation == "sell"
		_fishing_pending.clear()
		if selling:
			_show_dialog("Sale status unknown","Check your saved bag and stars before asking Marina for a new offer.",false)
		else:
			_note("The fishing server didn't answer. Please try again.")
	_sync_remote_casts(world)
	_update_stats()

func _sync_remote_casts(world: Dictionary) -> void:
	var seen := {}
	for row: Dictionary in world.get("players",[]):
		var id := int(row.id)
		if not bool(row.get("fishingEquipped",false)):
			continue
		var ghost: Node3D = _account.fishing_peer(id)
		if not is_instance_valid(ghost):
			continue
		seen[id] = true
		if not _remote_rods.has(id) or not is_instance_valid(_remote_rods[id].rod):
			if _remote_rods.has(id):
				_remote_rods[id].float.queue_free()
			var rod: Node3D = layout.make_rod(HELD_ROD_LENGTH)
			ghost.add_child(rod)
			rod.position = Vector3(-.31,1.1,.25)
			rod.rotation.x = -.89
			var remote_float := _shape(Color("#ef8153"),Vector3(.14,.14,.14))
			add_child(remote_float)
			_remote_rods[id] = {"rod":rod,"float":remote_float}
		var remote_cast: Variant = row.get("fishingCast")
		var other_float: Node3D = _remote_rods[id].float
		other_float.visible = remote_cast is Dictionary and _account.fishing_now() >= float(remote_cast.landAt) and _account.fishing_now() <= float(remote_cast.expiresAt)
		if other_float.visible:
			other_float.position = Vector3(float(remote_cast.x),WATER_Y+.11,float(remote_cast.z))
	for id: int in _remote_rods.keys():
		if seen.has(id):
			continue
		var nodes: Dictionary = _remote_rods[id]
		if is_instance_valid(nodes.rod):
			nodes.rod.queue_free()
		nodes.float.queue_free()
		_remote_rods.erase(id)

func _paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

func _shape(color: Color, size: Vector3) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	result.mesh = sphere
	result.scale = size
	result.material_override = _paint(color)
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result

func controller_panel() -> Control:
	return photo_book if is_instance_valid(photo_book) and photo_book.visible else overlay

func is_modal_open() -> bool:
	return overlay.visible or (photo_book != null and photo_book.visible)

func _near(at: Vector3) -> bool:
	var feet := to_local(player.global_position)
	return Vector2(feet.x-at.x,feet.z-at.z).length() < INTERACTION

func interaction_prompt() -> String:
	if session_only and (_account==null or not _account.admitted): return ""
	if actions_suspended or is_modal_open() or not game.line.is_empty():
		return ""
	if not game.equipped and _near(layout.POLE):
		return "Pick up fishing pole"
	var at := player.global_position
	var finn: Vector3 = layout.to_global(layout.FISHER_NPC)
	var marina: Vector3 = layout.to_global(layout.MARINA_POSITION)
	if PROX.visible_from(layout,at,finn,3.3,finn,[player.get_rid()]):
		return "Talk to Finn"
	# The kiosk has one coarse solid shell. Talk through the open serving frontage,
	# stopping the sight line at that frontage, never through the sides or rear.
	var front := layout.to_global(Vector3(layout.MARINA_POSITION.x,0,30.12))
	var local := layout.to_local(at)
	if local.z < 30.12 and absf(local.x-layout.MARINA_POSITION.x) <= 3.5 and PROX.visible_from(layout,at,marina,7.0,front,[player.get_rid()]):
		return "Talk to Marina"
	return ""

func _equip_hint() -> void:
	if _compact_actions:
		_note("Tap Cast" if HUD_FIT.touch_available() else "Click, F or RT")
		return
	_note("Turn with the right stick. Tap Cast." if HUD_FIT.touch_available() else "Click, F or RT to cast  |  R or B to put away")

func try_interact() -> bool:
	match interaction_prompt():
		"Pick up fishing pole":
			if _account != null:
				_ask_fishing("equip")
			else:
				game.equip_pole()
				_equip_hint()
		"Talk to Finn":
			_face_customer("Finn")
			_show_dialog("Finn", "Look at a fish until the ring turns gold. Cast and wait for Hook now! Hold to reel, then let go when the fish pulls. Use the button, left mouse, F or RT. Marina buys fish at the snack shop.",false)
		"Talk to Marina":
			_face_customer("Marina")
			_show_sale()
		_:
			return false
	return true

func _face_customer(actor_name: String) -> void:
	var actor := layout.find_child(actor_name,true,false) as Node3D
	if actor != null:
		var direction := player.global_position - actor.global_position
		if Vector2(direction.x,direction.z).length_squared() > 0.01:
			_turning_actor = actor
			_resting_yaw = actor.rotation.y
			actor.global_rotation.y = atan2(direction.x,direction.z)

func _release_reel_inputs() -> void:
	_mouse_hold = false
	_key_hold = false
	_touch_hold = -1
	_pad_hold = -1
	if game != null and _account == null:
		game.set_reeling_held(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release_reel_inputs()


func _reel_controller_connection(device: int, connected: bool) -> void:
	if not connected and _pad_hold == device:
		_pad_hold = -1


func _input(event: InputEvent) -> void:
	# Observe releases even if another HUD element or the touch router handles them.
	if game == null or not game.equipped or cast_button == null:
		return
	if event is InputEventKey and event.physical_keycode == KEY_F and not event.echo:
		_key_hold = event.pressed
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != -1:
		if not event.pressed:
			_mouse_hold = false
		else:
			var hover := get_viewport().gui_get_hovered_control()
			_mouse_hold = hover == null or hover == cast_button or hover.mouse_filter == Control.MOUSE_FILTER_IGNORE
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled and _touch_hold < 0 and cast_button.visible and cast_button.get_global_rect().has_point(event.position):
			_touch_hold = event.index
		elif (not event.pressed or event.canceled) and _touch_hold == event.index:
			_touch_hold = -1
	elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
		if _pad_hold == event.device and event.axis_value <= .33:
			_pad_hold = -1
		elif event.axis_value >= .58:
			var world := get_parent()
			var pad: Variant = world.get("_gamepad")
			if pad != null and pad.device in [-1,event.device] and not world._gamepad_input_blocked():
				_pad_hold = event.device


func _winding() -> bool:
	var world := get_parent()
	if actions_suspended or is_modal_open() or (world.has_method("_world_input_blocked") and (world._world_input_blocked() or bool(world.get("_gamepad_blurred")))):
		_release_reel_inputs()
		return false
	return _mouse_hold or _key_hold or _touch_hold >= 0 or _pad_hold >= 0


func _unhandled_input(event: InputEvent) -> void:
	var keyboard: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F
	var cancel: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
	if not keyboard and not cancel:
		return
	if game == null or not game.equipped or actions_suspended or is_modal_open():
		return
	var world := get_parent()
	if world.has_method("_world_input_blocked") and world._world_input_blocked():
		return
	if cancel:
		if world.has_method("_gamepad_input_blocked") and world._gamepad_input_blocked():
			return
		put_away()
	else:
		click(get_viewport().get_camera_3d())
	get_viewport().set_input_as_handled()


func click(camera: Camera3D) -> void:
	if actions_suspended or is_modal_open() or not game.equipped:
		return
	if not _fishing_pending.is_empty():
		return
	if is_instance_valid(landed):
		if landed.elapsed < LANDING.FLIGHT:
			return
		_finish_landing()
	if not game.line.is_empty():
		if game.phase() == "casting":
			return
		if game.phase() == "reeling":
			# Held state is sampled by tick(), not by button presses or key repeats.
			return
		_last_float = bobber.position
		_last_float.y = WATER_Y
		if _account != null:
			if not _online_cast_id.is_empty():
				var winding := _winding()
				if _ask_fishing("reel",{"castId":_online_cast_id,"held":winding}):
					_announced_hold = winding
					_heartbeat_due = Time.get_ticks_msec()+160
			return
		nibble_audio.stop()
		bite_audio.stop()
		var result: Dictionary = game.reel(_winding())
		if not game.line.has("reel"):
			plop_audio.stop()
			plop_audio.play()
		if not String(result.get("text","")).is_empty():
			_note(result.text)
		_update_stats()
		return
	var target := _aim_target(camera)
	if not target.is_finite():
		_note("Face open water with no buildings or boats in the way.")
		return
	cast_origin = player.global_position
	cast_tip = to_local(_rod_tip())
	if _account != null:
		_ask_fishing("cast",{"x":target.x,"z":target.z})
		return
	var cast_result: Dictionary = game.cast_at(target)
	if cast_result.get("ok",false):
		cast_audio.play()
		splash_pending = true
		last_sounded_nibble = -1
		aim_ring.hide()
	_note(cast_result.get("text","Line cast."))


func _rod_tip() -> Vector3:
	var feet := player.global_position
	# The held art is updated in physics; avoid the origin if the player
	# equips and casts before the first rod pose has been evaluated.
	var tip := held_rod.to_global(Vector3.UP*HELD_ROD_LENGTH)
	return tip if tip.distance_to(feet)<3.8 else feet+Vector3.UP*1.4


func _aim_target(camera: Camera3D) -> Vector3:
	if not is_instance_valid(camera):
		return Vector3.INF
	# Fishing state and server casts use beach coordinates. Camera and rays use world coordinates.
	var origin := to_local(camera.global_position)
	var direction := global_basis.inverse()*(-camera.global_basis.z)
	var feet := to_local(player.global_position)
	var horizontal := Vector3(direction.x,0,direction.z).normalized()
	var water_at_feet := Vector3(feet.x,WATER_Y,feet.z)
	var target := water_at_feet + horizontal*10.0
	if direction.y < -.045:
		var projected := origin + direction*((WATER_Y-origin.y)/direction.y)
		target = water_at_feet+(projected-water_at_feet).limit_length(MAX_CAST)
	if layout.is_boat_water(target):
		return Vector3.INF
	if not layout.is_water(target) or target.distance_to(water_at_feet)<1.25:
		# Lead an aim on pier planks to the nearest clear water, never through a hull.
		target = Vector3.INF
		for distance: float in [5.0,8.0,11.0,14.0,17.0]:
			var ahead := water_at_feet+horizontal*distance
			if layout.is_boat_water(ahead):
				return Vector3.INF
			if layout.is_water(ahead):
				target = ahead
				break
	if not target.is_finite() or not _cast_path_clear(to_local(_rod_tip()),target):
		return Vector3.INF
	return target


func _cast_path_clear(from: Vector3, target: Vector3) -> bool:
	if not layout.is_water(target):
		return false
	var end := Vector3(target.x,WATER_Y+.14,target.z)
	var h := _cast_arc_height(from,end)
	var last := from
	var space := get_world_3d().direct_space_state
	for i in range(1,13):
		var t := float(i)/12.0
		var point := from.lerp(end,t)+Vector3.UP*sin(t*PI)*h
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(to_global(last),to_global(point),1,[player.get_rid()])).is_empty():
			return false
		# A straight water-plane projection must not cross either moored hull.
		for fraction: float in [.33,.67,1.0]:
			if layout.is_boat_water(last.lerp(point,fraction)):
				return false
		last = point
	return true


func _cast_arc_height(from: Vector3, to: Vector3) -> float:
	return clampf(from.distance_to(to)*.24,1.15,3.0)


func set_actions_suspended(value: bool) -> void:
	actions_suspended = value
	if value:
		_cancel_active_cast()
		splash_pending = false
		cast_audio.stop()
		nibble_audio.stop()
		bite_audio.stop()
		held_rod.hide()
		cast_button.hide()
		put_away_button.hide()
		if book_button != null:
			book_button.hide()
		aim_ring.hide()
		guide.hide()
		_draw_line()


func try_touch_put_away(viewport_point: Vector2) -> bool:
	return put_away_button.visible and put_away_button.get_global_rect().has_point(viewport_point) and put_away()


func put_away() -> bool:
	if actions_suspended or not game.equipped or is_modal_open():
		return false
	if _account != null:
		if not _ask_fishing("putAway"):
			return false
	else:
		game.put_away()
	_release_reel_inputs()
	_finish_landing()
	reel_hud.hide()
	splash_pending = false
	cast_audio.stop()
	nibble_audio.stop()
	bite_audio.stop()
	held_rod.hide()
	cast_button.hide()
	put_away_button.hide()
	guide.hide()
	aim_ring.hide()
	_draw_line()
	_note("Fishing pole put away.")
	return true


func _cancel_active_cast() -> void:
	_release_reel_inputs()
	_finish_landing()
	reel_hud.hide()
	if _account != null and not _online_cast_id.is_empty():
		_cast_cancelled = _online_cast_id
		_ask_fishing("cancel",{"castId":_online_cast_id})
	game.cancel_cast()

func recover_from_water() -> void:
	_cancel_active_cast()
	splash_pending = false
	last_sounded_nibble = -1
	cast_audio.stop()
	plop_audio.stop()
	nibble_audio.stop()
	bite_audio.stop()
	_draw_line()
	_note("Back on solid ground.")


func tick(delta: float, show_avatar: bool) -> void:
	water_time += delta
	var was_biting: bool = game.phase() == "bite"
	var result: Dictionary = {}
	var winding := _winding()
	if _account == null:
		game.set_reeling_held(winding)
		result = game.advance(delta)
	else:
		_sync_online_fishing(delta)
		_sync_hold(winding)
	if result.get("caught") is Dictionary:
		_last_float = bobber.position
		_last_float.y = WATER_Y
		catch_audio.play()
		_show_catch(result.caught,bool(result.get("new_discovery",false)))
		_update_stats()
	elif result.has("text") and not String(result.text).is_empty():
		_note(result.text)
	if not game.line.is_empty() and player.global_position.distance_to(cast_origin) > 3.1:
		_cancel_active_cast()
		_note("You reeled in as you walked away.")
	if splash_pending:
		if game.line.is_empty():
			splash_pending = false
		elif game.phase() != "casting":
			plop_audio.play()
			splash_pending = false
	var phase: String = game.phase()
	if phase == "nibble":
		var age: float = game.line.age
		for i: int in game.line.nibbles.size():
			var nibble_at: float = game.line.nibbles[i]
			if i > last_sounded_nibble and age >= nibble_at and age < nibble_at + 0.22:
				last_sounded_nibble = i
				nibble_audio.play()
	elif phase == "idle" and nibble_audio.playing:
		nibble_audio.stop()
	var biting := phase == "bite"
	if biting and not was_biting:
		bite_audio.play()
	elif not biting and bite_audio.playing:
		bite_audio.stop()
	var wave_gain := _wave_volume(to_local(player.global_position).z)
	wave_audio.volume_db = lerpf(wave_audio.volume_db,wave_gain,1.0 - exp(-4.0 * delta))
	_note_timer(delta)
	_pull_kick = maxf(0.0,_pull_kick - delta*3.8)
	if is_instance_valid(landed) and not result.has("caught"):
		landed.advance(delta,player,get_viewport().get_camera_3d(),not show_avatar)
		if landed.elapsed >= LANDING.DISPLAY:
			_finish_landing()
	var reeling := phase == "reeling"
	reel_hud.sync(game,winding)
	if reeling:
		var fight := FISHING.fish_surges(int(game.line.reel.step))
		_pull_kick = float(game.line.reel.tension)*(.9 if fight else .45)
	stats.visible = not _compact_actions and not reeling and not is_instance_valid(landed)
	var exploring := not game.equipped or actions_suspended
	_zone_help.visible = exploring
	_zone_title.visible = exploring
	status.visible = game.line.is_empty() and not is_instance_valid(landed)
	status.position = _note_position
	held_rod.visible = game.equipped and show_avatar and not actions_suspended
	cast_button.visible = game.equipped and not is_modal_open() and not actions_suspended
	put_away_button.visible = cast_button.visible
	if book_button != null:
		book_button.visible = not is_modal_open() and not actions_suspended and not reeling and not is_instance_valid(landed)
		book_button.disabled = not _fishing_pending.is_empty() or reeling
	var action := "Cast"
	var tint := Color.WHITE
	match phase:
		"casting": action = "Casting..."
		"bite":
			action = "Hook now!"
			tint = GUIDE.GOLD
		"reeling":
			action = reel_hud.prompt
			tint = reel_hud.accent
		"waiting","nibble": action = "Reel in" if game.line.empty else "Cancel cast"
	if cast_button.text != action:
		cast_button.text = action
		cast_button.modulate = tint
	if game.equipped and not actions_suspended:
		skeleton.set_bone_pose_rotation(arm_index,arm_pose)
		var flex := -.89 + _pull_kick*.38
		if reeling:
			flex += (.035+_pull_kick*.10)*sin(water_time*13.0)
		elif is_instance_valid(landed):
			flex += .34
		held_rod.global_basis = player.global_basis * Basis(Vector3.RIGHT,flex)
		if wrist_index >= 0:
			# The walker's palm lies 19 mm along the wrist's local +Y axis.
			var wrist := skeleton.get_bone_global_pose(wrist_index)
			var palm := skeleton.to_global(wrist * (Vector3.UP * .019))
			held_rod.global_position = palm - held_rod.global_basis.y * (HELD_ROD_LENGTH * CORK_GRIP)
		else:
			var arm := skeleton.get_bone_global_pose(arm_index)
			held_rod.global_position = skeleton.to_global(arm*Vector3(-0.14,-0.005,0))
	_aim_timer -= delta
	var camera := get_viewport().get_camera_3d()
	var show_guide := cast_button.visible and not is_instance_valid(landed) and is_instance_valid(camera)
	if not show_guide or not game.line.is_empty():
		aim_ring.hide()
		_aim_timer = 0.0
	elif _aim_timer<=0.0:
		_aim_timer = .10
		var target := _aim_target(camera)
		guide.aim(game,target,to_local(player.global_position),camera,global_basis)
		aim_ring.visible = target.is_finite()
		if aim_ring.visible:
			aim_ring.position = Vector3(target.x,WATER_Y+.018,target.z)
	_sync_shadows()
	_draw_line()
	if show_guide:
		var pin := aim_ring.position if aim_ring.visible else Vector3.INF
		guide.sync(game,camera,bobber.global_position if bobber.visible else (to_global(pin) if pin.is_finite() else pin))
	elif is_instance_valid(landed):
		guide.visible = cast_button.visible
	else:
		guide.hide()

func _sync_hold(winding: bool) -> void:
	if game.phase()!="reeling" or not _fishing_pending.is_empty():
		return
	var now := Time.get_ticks_msec()
	var fight: Dictionary = game.line.reel
	var fields := {"castId":_online_cast_id}
	if int(fight.red)>=FISHING.SNAP_STEPS or float(fight.progress)>=1.0:
		if now<_next_finish_attempt:
			return
		_last_float = bobber.position
		_last_float.y = WATER_Y
		_next_finish_attempt = now+400
	elif winding != _announced_hold or (winding and now>=_heartbeat_due):
		fields["held"] = winding
	else:
		return
	if _ask_fishing("reel",fields):
		_announced_hold = winding
		_heartbeat_due = now+160


func _build_beach_audio() -> void:
	cast_audio = _audio_player("CastWhoosh",CAST_SOUND,-7.0)
	plop_audio = _audio_player("BobberPlop",LAND_SOUND,-9.0)
	nibble_audio = _audio_player("FishNibble",NIBBLE_SOUND,-8.0)
	bite_audio = _audio_player("FishBite",BITE_SOUND,-4.0)
	catch_audio = _audio_player("CatchSplash",CATCH_SOUND,-6.0)
	# Import owns the loop points. Load on the beach instead of preloading in every map.
	var waves := load(WAVE_PATH) as AudioStreamWAV
	wave_audio = _audio_player("BeachWaves",waves,_wave_volume(to_local(player.global_position).z))
	wave_audio.play()


func _audio_player(node_name: String, stream: AudioStream, volume: float) -> AudioStreamPlayer:
	# A stereo bed and close-up fishing sounds, all owned by this beach scene.
	var audio := AudioStreamPlayer.new()
	audio.name = node_name
	if OS.has_feature("web") and node_name=="BeachWaves" and not global_transform.is_equal_approx(Transform3D.IDENTITY):
		audio.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	audio.stream = stream
	audio.volume_db = volume
	add_child(audio)
	return audio


func _wave_volume(player_z: float) -> float:
	var inland_distance := maxf(0.0,player_z - 1.0)
	return lerpf(-20.0,-39.0,smoothstep(0.0,30.0,inland_distance))


func _sync_shadows() -> void:
	var visible_ids := {}
	for fish in game.population:
		var id: int = fish.id
		visible_ids[id] = true
		if not shadow_nodes.has(id):
			var shape := SHADOW_FISH.instantiate() as Node3D
			add_child(shape)
			for part: MeshInstance3D in shape.find_children("*","MeshInstance3D",true,false):
				part.material_override = _shadow_ink
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var swim := shape.get_node("AnimationPlayer") as AnimationPlayer
			swim.play(&"Swim")
			swim.seek(fposmod(float(id)*.37, swim.current_animation_length),true)
			shadow_nodes[id] = shape
		var pos: Vector3 = fish.position
		if game.phase() == "reeling" and game.line.fish_id == id:
			pos = _reel_target()
		var direction: Vector3 = fish.heading
		var body := shadow_nodes[id]
		body.position = Vector3(pos.x,WATER_Y+0.025,pos.z)
		body.rotation.y = atan2(direction.x,direction.z)
		body.scale = Vector3(1.2,.035,1.34) * float(fish.size)
	for id in shadow_nodes.keys():
		if not visible_ids.has(id):
			shadow_nodes[id].queue_free()
			shadow_nodes.erase(id)


func _build_water_effects() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.93
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 6
	for i in 3:
		var ripple := MeshInstance3D.new()
		ripple.mesh = ring
		ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := _paint(Color("#c9f8ff"))
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ripple.material_override = material
		add_child(ripple)
		ripple.hide()
		ripples.append(ripple)
	for i in 5:
		var drop := _shape(Color("#d7faff"),Vector3(0.085,0.085,0.085))
		add_child(drop)
		drop.hide()
		droplets.append(drop)


func _reel_target() -> Vector3:
	# The moving float and the hooked shadow stay together on open water.
	var source: Vector3 = game.line.position
	var feet := to_local(player.global_position)
	var shore := Vector3(feet.x,source.y,feet.z)
	var progress := .08 + clampf(float(game.line.reel.progress),0.0,1.0)*.51
	var side := (shore-source).normalized().cross(Vector3.UP)
	var pulled := source.lerp(shore,progress) + side*.36*sin(water_time*5.0)
	return pulled if layout.is_water(pulled) else source


func _draw_line() -> void:
	var mesh := fishing_line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	bobber.visible = not game.line.is_empty()
	for ripple: MeshInstance3D in ripples:
		ripple.hide()
	for drop: MeshInstance3D in droplets:
		drop.hide()
	if is_instance_valid(landed):
		_draw_water_effect(landed.origin,landed.elapsed,1.6)
		mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		mesh.surface_add_vertex(to_local(_rod_tip()))
		mesh.surface_add_vertex(to_local(landed.mouth()))
		mesh.surface_end()
		return
	if not bobber.visible:
		return
	var target: Vector3 = _reel_target() if game.phase() == "reeling" else game.line.position
	target.y = WATER_Y + 0.14
	var phase: String = game.phase()
	var age: float = game.line.age
	var float_age := age - FISHING.CAST_FLIGHT
	var sag := 0.12
	if phase == "casting":
		var t := clampf(age / FISHING.CAST_FLIGHT,0.0,1.0)
		bobber.position = cast_tip.lerp(target,t)
		bobber.position.y += sin(t * PI) * _cast_arc_height(cast_tip,target)
		sag = 0.30 * sin(t * PI)
	else:
		bobber.position = target + Vector3(0.028 * sin(float_age * 5.0), 0.025 * sin(float_age * 7.0), 0.025 * cos(float_age * 4.0))
		var splash_age := float_age
		if not game.line.empty:
			for nibble: float in game.line.nibbles:
				if age >= nibble:
					splash_age = age - nibble
			if phase == "bite":
				splash_age = age - float(game.line.bite_at)
		var power := 1.0
		if phase == "nibble":
			bobber.position.y -= 0.09
			power = 0.48
		elif phase == "bite":
			bobber.position.y = WATER_Y - 0.16
			power = 1.25
		elif phase == "reeling":
			sag = .025
			bobber.position.y -= .065 + .06*sin(water_time*13.0)
			splash_age = fmod(age-float(game.line.reel.start),.44 if _pull_kick>.45 else .96)
			power = .65 + _pull_kick*1.45
		_draw_water_effect(target,splash_age,power)
		if not ripples[0].visible and phase == "waiting":
			# A tiny persistent wake helps the player track the float on calm water.
			_draw_water_effect(target,fmod(float_age,1.7),0.30)

	var tip := to_local(held_rod.to_global(Vector3.UP*HELD_ROD_LENGTH))
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 13:
		var t := float(i) / 12.0
		var point := tip.lerp(bobber.position,t)
		point.y -= sin(PI * t) * sag
		mesh.surface_add_vertex(point)
	mesh.surface_end()


func _draw_water_effect(target: Vector3, since: float, power: float) -> void:
	for i in ripples.size():
		var life := (since - i * 0.12) / 0.72
		if life < 0.0 or life >= 1.0:
			continue
		var ripple := ripples[i]
		var width := (0.11 + life * 1.35) * power
		ripple.position = Vector3(target.x,WATER_Y+0.025+i*0.006,target.z)
		ripple.scale = Vector3(width,0.10,width)
		var fade := (1.0 - life) * minf(0.8,power * 0.8)
		var material := ripple.material_override as StandardMaterial3D
		material.albedo_color = Color(0.78,0.97,1.0,fade)
		ripple.show()
	if power < 0.4 or since < 0.0 or since > 0.29:
		return
	var progress := since / 0.29
	for i in droplets.size():
		var angle := TAU * float(i) / droplets.size() + 0.3
		var drop := droplets[i]
		drop.position = Vector3(target.x,WATER_Y+0.06,target.z) + Vector3(
			cos(angle) * progress * 0.55, sin(PI * progress) * 0.43, sin(angle) * progress * 0.55) * power
		drop.show()


func _label(value: String, font: int) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font)
	label.add_theme_constant_override("outline_size",4)
	return label

func _build_hud(canvas: CanvasLayer) -> void:
	_zone_help = canvas.get_node("ZoneHelp")
	_zone_title = canvas.get_node("ZoneTitle")
	stats = _label("",17)
	canvas.add_child(stats)
	stats.position = Vector2(18,93)
	status = _label("",18)
	canvas.add_child(status)
	status.position = Vector2(18,121)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cast_button = Button.new()
	cast_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	cast_button.text = "Cast"
	cast_button.focus_mode = Control.FOCUS_NONE
	cast_button.custom_minimum_size = Vector2(96,46)
	cast_button.pressed.connect(func(): click(get_viewport().get_camera_3d()))
	canvas.add_child(cast_button)
	cast_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_MINSIZE,16)
	cast_button.position.y -= 61
	put_away_button = Button.new()
	put_away_button.text = "Put Away"
	put_away_button.focus_mode = Control.FOCUS_NONE
	put_away_button.custom_minimum_size = Vector2(96,46)
	put_away_button.pressed.connect(put_away)
	canvas.add_child(put_away_button)
	put_away_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_MINSIZE,16)
	put_away_button.position.y -= 113
	put_away_button.hide()
	book_button = Button.new()
	book_button.name = "FishBookButton"
	book_button.text = "Fish Book"
	book_button.focus_mode = Control.FOCUS_NONE
	book_button.custom_minimum_size = Vector2(96,46)
	book_button.pressed.connect(open_photo_book)
	canvas.add_child(book_button)
	guide = GUIDE.new()
	canvas.add_child(guide)
	reel_hud = METER.new()
	canvas.add_child(reel_hud)
	overlay = CenterContainer.new()
	canvas.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	dialog_panel = PanelContainer.new()
	dialog_panel.theme = preload("res://game/network/paintball/dialog_theme.gd").create()
	overlay.add_child(dialog_panel)

	dialog_padding = MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		dialog_padding.add_theme_constant_override("margin_"+edge,20)
	dialog_panel.add_child(dialog_padding)
	dialog_column = VBoxContainer.new()
	dialog_column.add_theme_constant_override("separation",10)
	dialog_padding.add_child(dialog_column)
	heading = _label("",25)
	heading.add_theme_color_override("font_color",Color("ffdd87"))
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_column.add_child(heading)
	dialog = _label("",17)
	dialog.custom_minimum_size.x = 0
	dialog.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_column.add_child(dialog)
	sale_cards = VBoxContainer.new()
	dialog_column.add_child(sale_cards)
	sale_total = _label("",21)
	dialog_column.add_child(sale_total)
	primary = Button.new()
	primary.custom_minimum_size.y = 46
	primary.pressed.connect(_confirm_or_close)
	dialog_column.add_child(primary)
	secondary = Button.new()
	secondary.text = "Not now"
	secondary.custom_minimum_size.y = 44
	secondary.pressed.connect(close_modal)
	dialog_column.add_child(secondary)
	photo_book = PHOTO_BOOK.new()
	canvas.add_child(photo_book)
	photo_book.closed.connect(close_modal)
	get_viewport().size_changed.connect(_resize_fishing_hud)
	_resize_fishing_hud()
	overlay.hide()

func _resize_fishing_hud() -> void:
	var view_size := get_viewport().get_visible_rect().size
	var camera := cast_button.get_parent().get_node_or_null("CameraThumbstick") as Control
	var s := HUD_FIT.touch_scale(get_viewport()) if camera != null and camera.visible else HUD_FIT.physical_scale(get_viewport())
	var narrow := view_size.x/s < 460.0
	var short := view_size.y/s < 455.0
	_compact_actions = view_size.x/s < 500 and view_size.y/s < 400
	stats.position = Vector2(12,94)*s
	stats.add_theme_font_size_override("font_size",roundi(17.0*s))
	status.add_theme_font_size_override("font_size",roundi((14.0 if _compact_actions else 17.0)*s))
	var stats_min := stats.get_combined_minimum_size()
	var stats_h := maxf(26.0*s, stats_min.y)
	stats.size = Vector2(maxf(stats_min.x, 120.0*s), stats_h)
	for cue: Button in [cast_button,put_away_button,primary,secondary]:
		cue.add_theme_font_size_override("font_size",roundi((14.0 if cue == cast_button else 16.0)*s))
	book_button.add_theme_font_size_override("font_size",roundi((14.0 if narrow or short else 15.0)*s))
	var book_size := Vector2(96.0 if narrow else 108.0, 32.0 if short else 36.0)*s
	var book_pos := stats.position + Vector2(0, stats_h + 4.0*s)
	# Keep Fish Book accessible when the Jump button uses a second column.
	if _compact_actions:
		book_size.x = 86*s
		book_pos = Vector2(12,88)*s
	book_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	book_button.custom_minimum_size = book_size
	book_button.offset_left = book_pos.x
	book_button.offset_top = book_pos.y
	book_button.offset_right = book_pos.x + book_size.x
	book_button.offset_bottom = book_pos.y + book_size.y
	_note_position = Vector2(book_pos.x, book_pos.y + book_size.y + 6.0*s)
	if _compact_actions:
		_note_position.y = maxf(136*s,view_size.y-180*s)
	status.position = _note_position
	status.size.x = view_size.x-24.0*s
	HUD_FIT.right_button(cast_button,HUD_FIT.BEACH_CAST_SIZE,58,s,true)
	HUD_FIT.right_button(put_away_button,Vector2(96,46),112,s,true)
	guide.fit(view_size,s)
	reel_hud.fit(view_size,s)
	if photo_book != null:
		photo_book.resize_book()
	dialog_panel.custom_minimum_size.x = clampf(view_size.x-20.0*s,180.0*s,(440.0 if short else 355.0)*s)
	for edge in ["left","right","top","bottom"]:
		dialog_padding.add_theme_constant_override("margin_"+edge,roundi((8.0 if short else (12.0 if narrow else 20.0))*s))
	dialog_column.add_theme_constant_override("separation",roundi((6.0 if short else 10.0)*s))
	heading.add_theme_font_size_override("font_size",roundi((22.0 if narrow else 25.0)*s))
	dialog.add_theme_font_size_override("font_size",roundi((16.0 if narrow or short else 17.0)*s))
	sale_total.add_theme_font_size_override("font_size",roundi(20.0*s))
	primary.custom_minimum_size.y = 46*s
	secondary.custom_minimum_size.y = 44*s
	var list := sale_cards.get_node_or_null("FishList") as ScrollContainer
	if list != null:
		list.custom_minimum_size.y = _sale_list_height()


func _sale_list_height() -> float:
	var s := HUD_FIT.physical_scale(get_viewport())
	var height := get_viewport().get_visible_rect().size.y/s
	return clampf(minf(height*.30,height-260.0),60.0,232.0)*s


func _show_dialog(title: String, body: String, sale: bool) -> void:
	_finish_landing()
	for child in sale_cards.get_children():
		sale_cards.remove_child(child)
		child.queue_free()
	sale_mode = sale
	heading.text = title
	dialog.text = body
	primary.text = "Confirm Sale" if sale else "Done"
	primary.disabled = false
	secondary.disabled = false
	secondary.visible = sale
	sale_total.hide()
	overlay.show()
	primary.grab_focus()
	dialog_opened.emit()

func _fishing_book_tabs() -> Array[Dictionary]:
	var reef_found: Array[String] = REEF_PHOTOS.load_collection_reef(REEF_PHOTOS.resolve_profile(get_tree()), _account)
	return [
		FISHING.book_tab(game.discovered, THUMB_PATH),
		REEF_PHOTOS.book_tab(reef_found),
	]


func open_photo_book() -> void:
	if actions_suspended or is_modal_open() or game.phase() == "reeling" or photo_book == null or not _fishing_pending.is_empty():
		return
	if _account != null and not _account.admitted:
		_note("Sign in to view your saved Fish Book.")
		return
	photo_book.configure_tabs(_fishing_book_tabs())
	_finish_landing()
	photo_book.open("fishing")
	dialog_opened.emit()


func close_modal() -> void:
	if is_instance_valid(_turning_actor):
		_turning_actor.rotation.y = _resting_yaw
	_turning_actor = null
	game.cancel_sale()
	overlay.hide()
	if photo_book != null:
		photo_book.hide()
	dialog_closed.emit()
	sale_mode = false

func _asset_preview(item: Dictionary, parent: Control) -> void:
	var s := HUD_FIT.physical_scale(get_viewport())
	var card := HBoxContainer.new()
	card.name = "FishCard"
	card.add_theme_constant_override("separation",10)
	parent.add_child(card)
	var thumbnail := TextureRect.new()
	thumbnail.name = "SpeciesThumbnail"
	thumbnail.custom_minimum_size = Vector2(82,55)*s
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thumb_path := THUMB_PATH + String(item.id) + ".png"
	if ResourceLoader.exists(thumb_path):
		thumbnail.texture = load(thumb_path) as Texture2D
	card.add_child(thumbnail)
	var details := VBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(details)
	var count: int = item.get("count",1)
	var caption: String = item.name if count == 1 else "%s Ã— %d" % [item.name,count]
	var names := _label(caption,roundi(17.0*s))
	names.name = "FishName"
	names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(names)
	var value_text := _stars_text(item.value)
	if count > 1:
		value_text += " each"
	var value := _label(value_text,roundi(16.0*s))
	value.name = "FishValue"
	value.modulate = Color("#fff1aa")
	details.add_child(value)


func _stars_text(value: int) -> String:
	return "%d %s" % [value,"star" if value == 1 else "stars"]


func _show_catch(item: Dictionary, new_discovery: bool = false) -> void:
	_finish_landing()
	landed = LANDING.new()
	add_child(landed)
	if not landed.setup(item,_last_float):
		_finish_landing()
	_pull_kick = 1.0
	reel_hud.hide()
	_draw_line()
	var prefix := "New!  " if new_discovery else ""
	_note("%s%s   |   Worth %s" % [prefix,item.name,_stars_text(item.value)])
	note_time = LANDING.DISPLAY
	if is_instance_valid(landed):
		var path := THUMB_PATH + String(item.id) + ".png"
		var thumb := load(path) as Texture2D if ResourceLoader.exists(path) else null
		var caption := "New in Fish Book" if new_discovery else "In your bag"
		guide.show_catch(item.name,caption + "  •  " + _stars_text(item.value),thumb)


func _finish_landing() -> void:
	if is_instance_valid(landed):
		landed.hide()
		landed.queue_free()
		guide.clear_catch()
		status.text = ""
		note_time = 0
	landed = null
	_pull_kick = 0.0


func _show_sale() -> void:
	if _account != null:
		_ask_fishing("quote")
		return
	var quote: Dictionary = game.sale_preview()
	if not quote.get("ok",false):
		_show_dialog("Marina",quote.get("text","Come back when you have fish to sell."),false)
		return
	_show_sale_quote(quote)

func _show_sale_quote(quote: Dictionary) -> void:
	_show_dialog("Marina's Snack Shop","Review your catch. You keep your fish until you confirm the sale." if not session_only or _account != null else "Fishing rewards last for this session only. You keep your fish until you confirm.",true)
	var scroll := ScrollContainer.new()
	scroll.name = "FishList"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.custom_minimum_size.y = _sale_list_height()
	sale_cards.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "Items"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",9)
	scroll.add_child(list)
	var grouped: Dictionary = {}
	# Show duplicates as a quantity so the 500-fish bag needs at most 35 previews.
	for item: Dictionary in quote.items:
		var id: String = item.id
		if grouped.has(id):
			grouped[id].count += 1
		else:
			grouped[id] = item.duplicate()
			grouped[id].count = 1
	for item: Dictionary in grouped.values():
		_asset_preview(item,list)
	sale_total.text = "Total: %s" % _stars_text(quote.total)
	sale_total.show()
	# Start on the list, not the sale button, so an incidental Enter doesn't sell.
	scroll.grab_focus()


func _confirm_or_close() -> void:
	if sale_mode:
		if _account != null:
			if not _sale_quote_id.is_empty() and _ask_fishing("sell",{"quoteId":_sale_quote_id}):
				primary.disabled = true
				secondary.disabled = true
				dialog.text = "Saving your sale..."
			return
		var result: Dictionary = game.confirm_sale()
		var sold: bool = result.get("ok",false)
		_update_stats()
		_show_dialog("Sale Complete" if sold else "Sale Not Completed",
			result.get("text","Please ask Marina for a fresh offer."),false)
		primary.text = "Back to the Beach" if sold else "Close"
		return
	close_modal()

func _update_stats() -> void:
	var template := "Fish: %d    Saved Stars: %d" if _account != null else ("Fish: %d    Temporary Stars: %d" if session_only else "Fish: %d    Stars: %d")
	stats.text = template % [game.inventory.size(),game.stars]

func _note(text: String) -> void:
	status.text = text
	note_time = 4.5

func _note_timer(delta: float) -> void:
	if note_time <= 0.0:
		return
	note_time -= delta
	if note_time <= 0.0:
		status.text = ""

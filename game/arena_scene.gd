extends "res://game/map.gd"
## Warehouse Yard owns marker controls, local rounds, and the online match view.
## The map shell still owns player/avatar creation, camera, and common HUD.
const WAREHOUSE_YARD = preload("res://game/warehouse_yard.gd")

const SIGHT := preload("res://game/paintball_sight.gd")
var sight_anchor := Vector3.ZERO
var _camera_at := Vector3.ZERO
var _paint_finger := -1
var _paint_position := Vector2.ZERO
var _drag_paint := false
var _tips_left := 0.0
var _score: Label
var _prior_3d_scale := 0.0


# Keep the touch HUD at display resolution. The 3D pass targets about 2 MP.
static func _touch_render_scale(pixels: Vector2i, prior: float) -> float:
	var limit := sqrt(2_000_000.0 / maxf(1.0, pixels.x * pixels.y))
	return minf(prior, maxf(0.5, limit))


func _enable_touch_rendering() -> void:
	_prior_3d_scale = get_viewport().scaling_3d_scale
	visor_splat.prepare_touch_drops()


func _exit_tree() -> void:
	if _prior_3d_scale > 0.0:
		get_viewport().scaling_3d_scale = _prior_3d_scale
	super()


class PaintCursor extends Control:
	var state := "ready"
	func display(next: String) -> void:
		if next == state: return
		state = next
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var u := clampf(size.y / 680.0, 0.85, 1.8)
		var r := (9.0 if state == "target" else 12.0) * u
		var edge := Color("#102039")
		var ink := Color.WHITE
		if state == "target": ink = Color("#79ffa2")
		if state == "blocked": ink = Color("#ffcc53")
		draw_arc(c, r, 0, TAU, 40, edge, 4.6*u, true)
		draw_arc(c, r, 0, TAU, 40, ink, 2.25*u, true)
		if state == "blocked":
			var bar := Vector2(0.68, -0.68) * r
			draw_line(c-bar,c+bar,edge,5*u,true)
			draw_line(c-bar,c+bar,ink,2.5*u,true)
		else:
			draw_circle(c, 3.3*u, edge)
			draw_circle(c, 2.0*u, ink)
			if state == "target":
				for dir: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
					draw_line(c+dir*12*u,c+dir*17*u,edge,5*u,true)
					draw_line(c+dir*12*u,c+dir*17*u,ink,2.5*u,true)

class VisorSplatOverlay extends Control:
	var tint := Color("#ff7886")
	var duration := 2.2
	var remaining := 0.0
	var blobs: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()
	var _drop: GradientTexture2D

	func prepare_touch_drops() -> void:
		# Reuse one soft-edged disc for all moving drops instead of rebuilding
		# circle geometry on every frame of the tag animation.
		_drop = GradientTexture2D.new()
		_drop.width = 256
		_drop.height = 256
		_drop.gradient = Gradient.new()
		_drop.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_drop.gradient.offsets = PackedFloat32Array([0.985, 1.0])
		_drop.fill = GradientTexture2D.FILL_RADIAL
		_drop.fill_from = Vector2(0.5, 0.5)
		_drop.fill_to = Vector2(1.0, 0.5)

	func _draw_drop(pos: Vector2, radius: float, color: Color) -> void:
		if _drop == null:
			draw_circle(pos, radius, color)
			return
		var extent := Vector2.ONE * radius
		draw_texture_rect(_drop, Rect2(pos - extent, extent * 2.0), false, color)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rng.randomize()
		hide()

	func splat(color: Color, seconds: float) -> void:
		tint = color
		duration = maxf(0.1, seconds)
		remaining = duration
		blobs.clear()
		# Place 6 main splatters + 10 smaller droplets, keeping dead-center clear enough to see.
		for i in 6:
			var angle := (TAU / 6.0) * i + _rng.randf_range(-0.35, 0.35)
			var dist := _rng.randf_range(0.18, 0.42)
			blobs.append({
				"uv": Vector2(0.5 + cos(angle) * dist, 0.5 + sin(angle) * dist * 0.85),
				"radius": _rng.randf_range(0.065, 0.125),
				"drip": _rng.randf_range(0.025, 0.065),
				"alpha": 0.30,
			})
		for i in 10:
			var angle := _rng.randf_range(0.0, TAU)
			var dist := _rng.randf_range(0.12, 0.46)
			blobs.append({
				"uv": Vector2(0.5 + cos(angle) * dist, 0.5 + sin(angle) * dist * 0.88),
				"radius": _rng.randf_range(0.016, 0.042),
				"drip": _rng.randf_range(0.0, 0.03),
				"alpha": 0.36,
			})
		show()
		queue_redraw()

	func clear() -> void:
		remaining = 0.0
		blobs.clear()
		hide()

	func tick(delta: float) -> void:
		if remaining <= 0.0:
			return
		remaining = maxf(0.0, remaining - delta)
		if remaining <= 0.0:
			hide()
		else:
			queue_redraw()

	func _draw() -> void:
		if remaining <= 0.0:
			return
		var progress := 1.0 - (remaining / duration)
		var fade := clampf(remaining / minf(0.55, duration), 0.0, 1.0)
		var sz := size
		var min_dim := minf(sz.x, sz.y)
		# Soft full-viewport glaze so the immunity state reads immediately.
		draw_rect(Rect2(Vector2.ZERO, sz), Color(tint.r, tint.g, tint.b, 0.08 * fade), true)
		for b: Dictionary in blobs:
			var uv: Vector2 = b.uv
			var r: float = float(b.radius) * min_dim
			var drip_len: float = float(b.drip) * min_dim * progress
			var pos := Vector2(uv.x * sz.x, uv.y * sz.y + drip_len * 0.35)
			var col := Color(tint.r, tint.g, tint.b, float(b.alpha) * fade)
			_draw_drop(pos, r, col)
			if drip_len > 2.0:
				var drip_w := maxf(3.0, r * 0.24)
				draw_line(pos, pos + Vector2(0.0, r * 0.65 + drip_len), col, drip_w, true)
				_draw_drop(pos + Vector2(0.0, r * 0.65 + drip_len), drip_w * 0.55, col)

var marker_preview: Node3D
var arena_match: Node3D
var arena_online: Node
var touch_fire_button: Button
var solo_exit: Button
var _leave_until := 0
var reticle: PaintCursor
var hitmarker: Label
var visor_splat: VisorSplatOverlay
var _hitmarker_time := 0.0
var _tagged_flash_time := 0.0
var _tagged_flash_color := Color("#ff7886")
var _flash_edges: Array[ColorRect] = []
var _mouse_holding_fire := false
@onready var yard := $WarehouseYard as WAREHOUSE_YARD


func _build_zone_geometry() -> void:
	preload("res://game/yard_markings.gd").new().paint(self)
	door_position = yard.town_exit
	ZONE_GEOMETRY.build_arena_exit(self, door_position)


func _setup_zone_player() -> void:
	player.position = yard.south_lobby
	player.world_bounds = WAREHOUSE_YARD.WORLD_BOUNDS
	player.arena_movement = true
	player.collision_mask = 3
	player.process_physics_priority = -10
	player.floor_snap_length = 0.47


func _setup_zone_avatar() -> void:
	var marker_script := load("res://game/arena_marker.gd") as Script
	marker_preview = marker_script.new()
	marker_preview.name = "ArenaMarker"
	add_child(marker_preview)
	marker_preview.setup(arena_avatar, arena_animation, player)


func _build_zone_overlay(hud: CanvasLayer) -> void:
	visor_splat = VisorSplatOverlay.new()
	if OS.has_feature("web") and camera_thumbstick.visible:
		_enable_touch_rendering()
	visor_splat.name = "VisorPaintSplat"
	visor_splat.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(visor_splat)
	reticle = PaintCursor.new()
	reticle.name = "PaintCursor"
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(reticle)
	reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hitmarker = Label.new()
	hitmarker.text = "×"
	hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitmarker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hitmarker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hitmarker.add_theme_font_size_override("font_size", 32)
	hitmarker.add_theme_constant_override("outline_size", 6)
	hitmarker.add_theme_color_override("font_color", Color("#4ce9fc"))
	hitmarker.hide()
	hud.add_child(hitmarker)
	hitmarker.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	for preset in [Control.PRESET_TOP_WIDE, Control.PRESET_BOTTOM_WIDE, Control.PRESET_LEFT_WIDE, Control.PRESET_RIGHT_WIDE]:
		var edge := ColorRect.new()
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.color = Color(1, 1, 1, 0)
		edge.set_anchors_preset(preset)
		match preset:
			Control.PRESET_TOP_WIDE: edge.offset_bottom = 18.0
			Control.PRESET_BOTTOM_WIDE: edge.offset_top = -18.0
			Control.PRESET_LEFT_WIDE: edge.offset_right = 18.0
			Control.PRESET_RIGHT_WIDE: edge.offset_left = -18.0
		edge.hide()
		hud.add_child(edge)
		_flash_edges.append(edge)


func flash_hitmarker() -> void:
	_hitmarker_time = 0.22
	if hitmarker != null:
		hitmarker.show()


func flash_tagged(tint: Color, duration := 2.2) -> void:
	_tagged_flash_color = tint
	_tagged_flash_time = 0.65
	if visor_splat != null:
		visor_splat.splat(tint, duration)


func _build_zone_buttons(hud: CanvasLayer) -> void:
	touch_fire_button = Button.new()
	touch_fire_button.name = "TouchFire"
	touch_fire_button.text = "Paint"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#08767c")
	style.border_color = Color("#72ffec")
	style.set_border_width_all(2)
	style.set_corner_radius_all(21)
	touch_fire_button.add_theme_stylebox_override("normal", style)
	touch_fire_button.add_theme_stylebox_override("hover", style)
	var held_style := style.duplicate() as StyleBoxFlat
	held_style.bg_color = Color("#09435a")
	touch_fire_button.add_theme_stylebox_override("pressed", held_style)
	touch_fire_button.add_theme_stylebox_override("hover_pressed", held_style)
	touch_fire_button.focus_mode = Control.FOCUS_NONE
	touch_fire_button.hide()
	touch_fire_button.pressed.connect(_fire_marker)
	hud.add_child(touch_fire_button)
	solo_exit = Button.new()
	solo_exit.text = "Leave solo"
	solo_exit.hide()
	solo_exit.focus_mode = Control.FOCUS_NONE
	solo_exit.pressed.connect(_confirm_solo_exit)
	hud.add_child(solo_exit)


func _confirm_solo_exit() -> void:
	if arena_match == null or changing:
		return
	if Time.get_ticks_msec() < _leave_until:
		_return_to_town_after_match.call_deferred()
		return
	_leave_until = Time.get_ticks_msec() + 3500
	solo_exit.text = "Leave now?"


func _fit_zone_hud(physical_width: float, s: float) -> void:
	if _prior_3d_scale > 0.0:
		get_viewport().scaling_3d_scale = _touch_render_scale(get_window().size, _prior_3d_scale)
	var help := $WorldHUD/ZoneHelp as Label
	help.text = "Hold Paint and drag to aim" if camera_thumbstick.visible else "Click to paint   •   C locks the camera   •   Esc releases it"
	help.position.y = 82.0*s
	$WorldHUD/ZoneTitle.hide()
	if is_instance_valid(_score):
		_fit_score(s)
	# Place Fire on the right side so tablet players can move with their left
	# thumb and aim/fire with their right thumb. On compact viewports (<500 CSS px),
	# sit Fire beside Jump instead of stacking vertically above the camera stick.
	var view := get_viewport().get_visible_rect().size
	solo_exit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	solo_exit.offset_right = -14.0 * s
	solo_exit.offset_left = -139.0 * s
	solo_exit.offset_top = 66.0 * s
	solo_exit.offset_bottom = 110.0 * s
	solo_exit.add_theme_font_size_override("font_size", roundi(16.0 * s))
	if physical_width >= 500.0:
		HUD_FIT.right_button(touch_fire_button, Vector2(88, 52), 116.0, s, true)
	else:
		HUD_FIT.right_button(touch_fire_button, Vector2(82, 46), 58.0, s, true)
		var beside_shift := (82.0 + 10.0) * s
		touch_fire_button.offset_left -= beside_shift
		touch_fire_button.offset_right -= beside_shift
	var top_y := view.y + touch_fire_button.offset_top
	var min_top := 8.0 * s
	if top_y < min_top:
		var push_down := min_top - top_y
		touch_fire_button.offset_top += push_down
		touch_fire_button.offset_bottom += push_down
	touch_fire_button.add_theme_font_size_override("font_size", roundi(18.0 * s))


func _fit_score(s: float) -> void:
	_score.position = Vector2(12,10)*s
	var width := get_viewport().get_visible_rect().size.x
	_score.size = Vector2(maxf(160.0*s,minf(382.0*s,width-164.0*s)), 66*s)
	_score.add_theme_font_size_override("font_size",roundi(16*s))
	_score.add_theme_constant_override("outline_size",0)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_score.clip_text = true
	_score.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var card := StyleBoxFlat.new()
	card.bg_color = Color("#102e3df0")
	card.set_corner_radius_all(roundi(13*s))
	card.border_width_left = roundi(5*s)
	card.border_color = Color("#56dfd8")
	_score.add_theme_stylebox_override("normal",card)


func _setup_zone(hud: CanvasLayer) -> void:
	if get_tree().has_meta("paintball_online"):
		get_tree().remove_meta("paintball_online")
		var account := get_node_or_null("/root/WillowbrookBrowserSession")
		if account != null and account.has_method("paintball_epoch") and not account.paintball_epoch().is_empty():
			var online_script := load("res://game/network/paintball/online_paintball_view.gd") as Script
			arena_online = online_script.new()
			arena_online.name = "OnlinePaintball"
			add_child(arena_online)
			player.set_physics_process(false)
			arena_online.setup(self,hud,account,true)
			_score = arena_online.status
	if get_tree().has_meta("paintball_single_player"):
		get_tree().remove_meta("paintball_single_player")
		var local_script := load("res://game/match_local.gd") as Script
		arena_match = local_script.new()
		arena_match.name = "SinglePlayerMatch"
		add_child(arena_match)
		arena_match.finished.connect(_return_to_town_after_match, CONNECT_DEFERRED)
		arena_match.round_started.connect(_reset_arena_round_view)
		arena_match.player_scored_tag.connect(flash_hitmarker)
		arena_match.player_was_tagged.connect(flash_tagged)
		arena_match.setup(player, marker_preview, hud, yard, profile)
		_score = arena_match.hud
		player.position = yard.match_spawns[0]
		_reset_arena_round_view()
	if is_instance_valid(_score):
		_fit_score(_touch_layout_scale)
		var notice: Label = arena_match.popup if arena_match != null else arena_online.popup
		notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		notice.offset_top = 88 * _touch_layout_scale
		notice.offset_bottom = 128 * _touch_layout_scale
		notice.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _reset_arena_round_view(spawn: Vector3 = player.position) -> void:
	_reset_input_context()
	if visor_splat != null:
		visor_splat.clear()
	look_yaw = yard.spawn_yaw(spawn)
	_tips_left = 7.0
	look_shoulder = 1.0
	_leave_until = 0
	solo_exit.text = "Leave solo"
	look_pitch = -0.043
	player.rotation.y = look_yaw
	_update_camera()


func _bind_world_session(session: Node) -> void:
	if session.has_method("suspend_zone"):
		session.suspend_zone()
		if session.has_method("bind_arena_chat"):
			session.bind_arena_chat(self)


func _update_zone_controls(blocked: bool) -> void:
	if touch_fire_button != null:
		touch_fire_button.visible = camera_thumbstick.visible and not blocked


func _tick_zone(delta: float) -> void:
	var clip := "walk" if player.active and player.get_real_velocity().length_squared() > 0.15 else "idle"
	if arena_online != null:
		var previous := player.global_position
		arena_online.tick(delta)
		var pose: Dictionary = arena_online.owner_pose
		clip = "idle" if pose.is_empty() else ("fall" if not pose.grounded else ("walk" if pose.moving else "idle"))
		clip = AVATAR_CATALOG.GROUND_MOTION.from_snapshot(arena_avatar, arena_animation, clip,
			player.global_position - previous, delta)
	else:
		if not player.is_on_floor():
			clip = "jump" if player.velocity.y > 0.0 else "fall"
		clip = AVATAR_CATALOG.GROUND_MOTION.prepare(arena_avatar, arena_animation, clip, player.get_real_velocity(), delta)
	_update_camera(delta)
	if arena_animation.current_animation != clip:
		arena_animation.play(clip, 0.12)
	arena_animation.advance(delta)
	marker_preview.update_hand(look_pitch, arena_avatar.visible)
	if arena_match != null:
		arena_match.tick(delta)
		solo_exit.visible = arena_match.is_playing()
		if _leave_until > 0 and Time.get_ticks_msec() >= _leave_until:
			_leave_until = 0
			solo_exit.text = "Leave solo"
	var local_active: bool = arena_online == null and (arena_match == null or bool(arena_match.is_playing()))
	var online_active: bool = arena_online != null and bool(arena_online.is_playing())
	if _mouse_holding_fire and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_mouse_holding_fire = false
	var active := (local_active or online_active) and not _world_input_blocked()
	var held := active and (_mouse_holding_fire or _paint_finger >= 0 or _gamepad.primary_held)
	if active:
		marker_preview.read_sight(camera, sight_anchor)
	marker_preview.set_holding_fire(local_active and held)
	if active and local_active:
		marker_preview.tick(delta, camera)
	elif online_active:
		marker_preview.recoil = maxf(0.0, marker_preview.recoil - delta * 7.5)
		if held: arena_online.paint()
	_update_reticle_and_flash(delta, local_active, local_active or online_active)


func _update_reticle_and_flash(delta: float, local_active: bool, match_active: bool) -> void:
	if is_instance_valid(_score):
		_score.visible = match_active or (arena_match != null and arena_match.is_counting_down())
	if match_active: _tips_left = maxf(0.0, _tips_left - delta)
	var notice: Label = arena_match.popup if arena_match != null else (arena_online.popup if arena_online != null else null)
	$WorldHUD/ZoneHelp.visible = match_active and _tips_left > 0.0 and (notice == null or not notice.visible)
	reticle.visible = match_active and not _world_input_blocked()
	if reticle.visible and not marker_preview.aim.is_empty():
		var target := SIGHT.actor(marker_preview.aim.hit)
		var state := "ready"
		if target != null:
			var immune := bool(target.get_meta("tagged", false))
			if local_active and arena_match != null:
				immune = arena_match.is_tagged(target)
			state = "blocked" if immune else "target"
		elif marker_preview.aim.blocked:
			state = "blocked"
		reticle.display(state)
	if _hitmarker_time > 0.0:
		_hitmarker_time = maxf(0.0, _hitmarker_time - delta)
		if hitmarker != null:
			hitmarker.visible = _hitmarker_time > 0.0
	if visor_splat != null:
		if not match_active:
			visor_splat.clear()
		else:
			visor_splat.tick(delta)
	if _tagged_flash_time > 0.0:
		_tagged_flash_time = maxf(0.0, _tagged_flash_time - delta)
		var alpha := (_tagged_flash_time / 0.65) * 0.55
		for edge in _flash_edges:
			edge.color = Color(_tagged_flash_color.r, _tagged_flash_color.g, _tagged_flash_color.b, alpha)
			edge.visible = alpha > 0.01


func _update_camera(delta := 0.0) -> void:
	if player.global_position.distance_squared_to(_camera_at) > 6.25: delta = 0.0
	_camera_at = player.global_position
	var view := Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, look_pitch)
	sight_anchor = SIGHT.anchor(player, view.x)
	var rear := view.z * (2.85 if _update_zone_cutaway() else 3.65)
	var allowed := _camera_clear_distance(sight_anchor, rear)
	var offset := (sight_anchor - player.global_position).dot(view.x)
	if camera_tight:
		camera_tight = allowed < 2.08 or offset < 0.58
	else:
		camera_tight = allowed < 1.54 or offset < 0.48
	if camera_tight:
		camera_distance = 0.0
	elif delta <= 0.0 or allowed < camera_distance:
		camera_distance = allowed
	else:
		camera_distance = lerpf(camera_distance, allowed, 1.0 - exp(-13.0 * delta))
	camera.global_transform = Transform3D(view, sight_anchor + view.z * camera_distance)
	arena_avatar.visible = camera_distance >= 1.5

func _update_zone_cutaway() -> bool:
	return yard.update_cutaway(player.position)


func _zone_jump_active() -> bool:
	return super._zone_jump_active() or (arena_online != null and arena_online.is_playing())


func _zone_local_actions_paused() -> bool:
	return arena_match != null and not arena_match.is_playing()


func _zone_owns_interaction() -> bool:
	return arena_online != null


func _zone_blocks_world() -> bool:
	return arena_online != null and arena_online.blocks_world()


func _reset_zone_inputs() -> void:
	_paint_finger = -1
	_paint_position = Vector2.ZERO
	_drag_paint = false
	_mouse_holding_fire = false
	if is_instance_valid(touch_fire_button): touch_fire_button.set_pressed_no_signal(false)
	if marker_preview != null:
		marker_preview.set_holding_fire(false)
		marker_preview.pending_shot = false
	if arena_online != null:
		arena_online.reset_inputs()


func _request_world_jump() -> void:
	if arena_online != null:
		arena_online.jump()
		return
	super._request_world_jump()


func _consume_zone_input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.index == _paint_finger and (event.canceled or not event.pressed):
			_paint_finger = -1
			_paint_position = Vector2.ZERO
			touch_fire_button.set_pressed_no_signal(false)
			return true
		if event.pressed and not event.canceled and _paint_finger < 0 and not _world_input_blocked() and touch_fire_button.visible and touch_fire_button.get_global_rect().has_point(event.position):
			_paint_finger = event.index
			_paint_position = event.position
			touch_fire_button.set_pressed_no_signal(true)
			_fire_marker()
			return true
	if event is InputEventScreenDrag and event.index == _paint_finger:
		# On Web, event.relative can use the other thumb's last position.
		var drag: Vector2 = event.position - _paint_position
		_paint_position = event.position
		if not _world_input_blocked():
			_turn_arena_view(drag, 3.4 / maxf(1.0, get_viewport().get_visible_rect().size.x))
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drag_paint = false
	if event is InputEventMouseMotion and event.device != -1 and _drag_paint and not _world_input_blocked() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_turn_arena_view(event.screen_relative, 0.003)
		return true
	# Space is always jump, never a scoreboard confirmation. Filter before GUI
	# input, including releases and repeats across the round boundary.
	var not_playing: bool = _zone_local_actions_paused() or (arena_online != null and not arena_online.is_playing())
	return not_playing and event is InputEventKey and (event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _world_input_blocked():
		# Free cursor clicks choose a world point. Recenter accounting for
		# shoulder parallax, then let a drag keep tracking.
		var origin := camera.global_position
		var far := origin + camera.project_ray_normal(event.position) * SIGHT.REACH
		var point: Vector3 = SIGHT.ray(player, origin, far).get("position", far)
		if (point - sight_anchor).dot(-camera.global_basis.z) > 0.1:
			for i in 3:
				var v := point - sight_anchor
				look_yaw = atan2(-v.x, -v.z)
				look_pitch = clampf(atan2(v.y, Vector2(v.x, v.z).length()), -1.05, 0.65)
				player.rotation.y = look_yaw
				sight_anchor = SIGHT.anchor(player, Basis(Vector3.UP, look_yaw).x)
		_drag_paint = true
	super._unhandled_input(event)

func _world_primary_action() -> bool:
	if not _world_input_blocked() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_mouse_holding_fire = true
	_fire_marker()
	return true


func _fire_marker() -> void:
	if _world_input_blocked():
		return
	if arena_online != null:
		arena_online.paint()
	elif marker_preview != null:
		marker_preview.trigger()


func _try_door() -> void:
	if changing or not _near_door():
		return
	if arena_online != null:
		arena_online.leave()
	else:
		_return_to_town_after_match()


func _return_to_town_after_match() -> void:
	if changing:
		return
	var tree := get_tree()
	changing = true
	var result := tree.change_scene_to_file(TOWN)
	if result == OK:
		tree.set_meta("paintball_town_return",true)
	else:
		changing = false
		push_error("Could not return to town: %s" % error_string(result))

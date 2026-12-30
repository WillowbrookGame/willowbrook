extends CanvasLayer
## Only the local diver boards. The launch and ladder stay in the shared reef.
const UI := preload("res://game/scuba/dive_style.gd")
const CROSSING := preload("res://game/scuba/departure.gd")
const REACH := 2.65
var reef: Node3D
var ladder: Marker3D
var board := Button.new()
var shade := ColorRect.new()
var card := Panel.new()
var heading := Label.new()
var message := Label.new()
var stay := Button.new()
var embark := Button.new()
var trip: CROSSING
var _touch := false
var _charter := false
var _help_since := 0

func setup(scene: Node3D, target: Marker3D) -> void:
	reef = scene
	ladder = target
	name = "ReturnBoat"
	layer = 2
	hide()
	reef.add_child(self)
	board.name = "BoardBoat"
	board.focus_mode = Control.FOCUS_NONE
	board.hide()
	reef.hud.add_child(board)
	board.pressed.connect(offer)
	shade.color = Color("#031c38aa")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_theme_stylebox_override("panel",UI.box(UI.INK,20,UI.FOAM,2))
	shade.add_child(card)
	for label in [heading,message]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(label)
	heading.text = "Return to the Dive Shop?"
	heading.add_theme_color_override("font_color",UI.GOLD)
	message.add_theme_color_override("font_color",UI.FOAM)
	for button in [stay,embark]:
		button.focus_mode = Control.FOCUS_NONE
		card.add_child(button)
	stay.pressed.connect(cancel)
	embark.pressed.connect(confirm)

func layout(s: float, area: Vector2, touch: bool) -> void:
	_touch = touch
	board.size = Vector2(172,48)*s
	var anchor := Vector2(area.x*.5-86,area.y*.70)
	if area.x >= 700:
		anchor = Vector2(area.x*.5+90,area.y*.63)
	board.position = anchor*s
	UI.button(board,s,true)
	var width := minf(392,area.x-20)
	card.size = Vector2(width,236)*s
	card.position = (area*s-card.size)*.5
	heading.add_theme_font_size_override("font_size",roundi(s*(21 if width<350 else 24)))
	message.add_theme_font_size_override("font_size",roundi(s*16))
	heading.position = Vector2(0,21)*s
	message.position = Vector2(0,61)*s
	for label in [heading,message]: label.size = Vector2(width*s,36*s)
	for button in [embark,stay]:
		UI.button(button,s,button==embark)
		button.size = Vector2(width-40,48)*s
		button.position = Vector2(20,101 if button==embark else 161)*s
	_labels()

func _labels() -> void:
	var pad: bool = reef._pad_hint and not _touch
	if reef.get("platform"):
		board.text = ("X   " if pad else ("" if _touch else "E   "))+("Board charter" if _charter else "Climb ladder")
		embark.text = ("A   " if pad else "")+("I'm stuck" if _help_since else ("Board charter" if _charter else "Climb up"))
		stay.text = ("B   " if pad else "")+"Keep swimming"
		return
	board.text = ("X   " if pad else ("" if _touch else "E   "))+"Board boat"
	embark.text = ("A   " if pad else ("" if _touch else "Enter   "))+"Ride back"
	stay.text = ("B   " if pad else ("" if _touch else "Esc   "))+"Keep swimming"

func _at_charter() -> bool:
	return reef.get("platform") and reef.platform.has_method("near_charter") and reef.platform.near_charter()

func in_reach() -> bool:
	if _at_charter(): return true
	var offset := ladder.to_local(reef.diver.global_position)
	if reef.get("platform"): return offset.z>-.4 and offset.y>=-1.5 and Vector2(offset.x,offset.z).length()<=REACH
	# Stay on the water side of the steps. Swimming below the hull is safe.
	return offset.z <= .38 and offset.y >= -1.5 and Vector2(offset.x,offset.z).length() <= REACH

func update_prompt() -> void:
	if reef.swim_controls_active() and _charter!=_at_charter():
		_charter=not _charter
		_labels()
	if _last_help and reef.diver.position.distance_to(_help_origin)>=1.4: _last_help=0
	board.visible = reef.swim_controls_active() and not reef.nursery.riding and not reef.valley.riding and in_reach()

# Guidance is the first answer. A second request after trying to swim
# exposes a separate confirmed stuck-player fallback, never a shop teleport.
var _help_origin := Vector3.ZERO
var _last_help := 0
func guide() -> void:
	var now := Time.get_ticks_msec()
	if not _last_help or now-_last_help>30000 or now-_last_help<3200:
		if not _last_help or now-_last_help>30000:
			_last_help=now
			_help_origin=reef.diver.position
			reef.platform._send({"op":"guide"})
		reef.treasure_banner.text="Follow Ladder on sonar. Stuck? Stay still for 3s, then ask again."
		reef.treasure_banner.show()
		reef._banner_time=3.
		return
	_help_since=now
	reef._reset_input()
	reef.diver.velocity=Vector3.ZERO
	heading.text="Stuck underwater?"
	message.text="Return to the platform for help?"
	_labels()
	reef.hud.hide()
	show()

func offer() -> void:
	if not reef.swim_controls_active() or not in_reach(): return
	reef._reset_input()
	reef.diver.velocity = Vector3.ZERO
	if reef.get("platform"):
		_help_since=0
		heading.text="Board your charter?" if _charter else "Climb onto the platform?"
		_labels()
	message.text = reef.dive_status()
	reef.hud.hide()
	board.hide()
	show()

func cancel() -> void:
	if not visible or reef._changing: return
	hide()
	_help_since=0
	reef.hud.show()
	reef._reset_input()
	update_prompt()

func confirm() -> void:
	if not visible or reef._changing: return
	if not _help_since and (not in_reach() or _charter!=_at_charter()):
		cancel()
		return
	reef._changing = true
	reef._reset_input()
	if reef.cargo.towing and reef.cargo._online:
		reef._presence.cargo_action("release",int(reef.cargo.state.round))
	if reef.get("platform"):
		hide()
		if _charter and not _help_since: reef.platform.climb(false,true)
		else: reef.platform.climb(_help_since!=0)
		return
	shade.hide()
	reef._bubbles.stop()
	reef._waves.stop()
	trip = CROSSING.new()
	trip.homeward = true
	trip.night=reef.night_dive()
	trip.set_passenger(reef.avatar)
	add_child(trip)
	await trip.arrived
	await reef.finish_return()
	# A failed room transition leaves the same diver in the water.
	if is_inside_tree() and not reef._changing:
		trip.queue_free()
		shade.show()
		reef._bubbles.play()
		cancel()

func handle_input(event: InputEvent) -> void:
	# The opening key never doubles as acceptance, even if it repeats.
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		reef._pad.update(event,true)
		if reef._pad_blurred or event.device != reef._pad.device: return
		if event is InputEventJoypadButton and event.pressed:
			if event.button_index==JOY_BUTTON_B and not reef._changing: cancel()
			if event.button_index==JOY_BUTTON_A: _accept()
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode==KEY_ESCAPE: cancel()
			if event.keycode in [KEY_ENTER,KEY_KP_ENTER]: _accept()
	else:
		return # Native mouse and touch controls handle the two choices.
	get_viewport().set_input_as_handled()

func _accept() -> void:
	if not reef._changing: confirm()
	elif is_instance_valid(trip): trip.request_skip()

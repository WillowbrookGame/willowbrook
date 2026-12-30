extends Node
## The locker is a menu on the existing deck. Only its turntable preview
## has a separate viewport. Keep the Town player in the outdoor scene.
const Swim = preload("res://game/scuba/animation/swim_animation.gd")
var shore
var locker
var change: Button
var ready_to_open := false
var opening := false
var storing := false
var until := 0
var message := ""
var pose
var frames := 0

func setup(host) -> void:
	shore=host
	change=shore._button("Change clothes",-78.)
	change.offset_left=-259.
	change.hide()
	change.pressed.connect(store_gear)
	shore.net.dive_style_result.connect(_result)

func near() -> bool:
	if shore.phase!="deck" or not shore.platform or shore.platform.looking: return false
	var deck=shore.platform
	return deck.foot.distance_to(deck.at(deck.port.deck.locker))<2.4

func confirmed() -> bool:
	var deck=shore.platform
	return near() and shore.helm.in_reach("reef",deck.at(deck.port.deck.locker),2.6)

func modal() -> bool:
	return opening or (locker and locker.visible)

func open() -> void:
	if not near() or modal() or storing: return
	if not shore.helm.state.get("deck",{}).get("introduced",false):
		_note("Talk to the Dive Master in the Dive Shop first.")
		return
	shore._send_foot()
	shore.town.set_zone_modal(true)
	shore.link.controller.reset()
	shore.fingers.clear()
	message=""
	until=Time.get_ticks_msec()+5000
	opening=true

func close_modal() -> void:
	if not modal() or (locker and not locker._pending.is_empty()): return
	if locker and locker.visible: locker.dismiss()
	opening=false
	shore.town.set_zone_modal(false)
	shore.status.text=""

func _note(text: String) -> void:
	message=text
	until=Time.get_ticks_msec()+3500

func store_gear() -> void:
	if not confirmed() or not shore.equipped or modal() or pose or storing: return
	shore._send_foot()
	storing=shore._send("change")
	if storing: _note("Storing gear…")
	else: _note("Reconnect to store gear.")

func _result(op: String, ok: bool, text: String) -> void:
	if op=="return" and shore.phase=="climbing":
		_note(text)
		return
	if op!="equip": return
	if ok and shore.phase=="deck":
		var town=shore.town
		var account=shore.net
		town._apply_player_avatar(account.player_avatar_id())
		shore.equipped=account.wearing_dive_gear
		if not town.arena_animation.has_animation(Swim.STROKE):
			Swim.bind(town.arena_avatar)
			town.arena_animation.play("idle")
	if not storing: return
	storing=false
	_note(text if text else ("Gear stored." if ok else "Could not store gear. Try again."))

# Called by the existing menu after the server has accepted the outfit.
func prepare_dive() -> void:
	if not near() or not shore.net.wearing_dive_gear: return
	shore.point=shore.platform.launch()
	pose=load("res://game/scuba/gear_up.gd").new()

func finish() -> void:
	if pose:
		pose.finish()
		pose=null

func tick() -> void:
	change.visible=shore.equipped and confirmed() and not (modal() or storing or pose)
	if shore.phase!="deck": return
	if storing and Time.get_ticks_msec()>until:
		storing=false
		_note("Check your connection and try again.")
	if opening and not confirmed():
		if not near() or Time.get_ticks_msec()>=until:
			close_modal()
			_note("Walk to the locker and try again.")
		else:
			shore.status.text="Waiting for your position…"
			return
	if opening: shore.status.text="Getting your gear ready…"
	elif message and Time.get_ticks_msec()<until: shore.status.text=message
	if ready_to_open:
		if opening:
			locker.open_deck()
			opening=false
			shore.status.text=""
		return
	if not shore.helm.state.get("deck",{}).get("introduced",false): return
	# Spread preview setup over the walk from the berth. Canceling and
	# reopening reuses the same prepared view for this visit.
	frames+=1
	if not opening and frames%4!=0: return
	if not locker:
		locker=load("res://game/scuba/dive_locker.gd").new()
		shore.panel.add_child(locker)
		locker.display(self,null,shore.net,shore.net.player_avatar_id(),0,true)
	else:
		ready_to_open=locker.prepare_next()

func animate() -> void:
	if not pose: return
	var town=shore.town
	var model: Node3D=town.arena_avatar
	if pose.advance_model(model,town.arena_animation,model.global_rotation.y,town.look_yaw-PI,shore.reef!=null):
		finish()
		return
	model.global_rotation.y=pose.heading
	model.show()
	var target: Vector3=shore.body.global_position+Vector3.UP*1.03
	var eye := target+Vector3(0,.46,3.35).rotated(Vector3.UP,town.look_yaw)
	var shot := Transform3D(Basis.IDENTITY,eye).looking_at(target)
	town.camera.global_transform=town.camera.global_transform.interpolate_with(shot,pose.framing)

func handle(event: InputEvent) -> bool:
	if modal():
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			var pad=shore.town._gamepad
			if pad.device<0: pad.attach(event.device)
			if event.device!=pad.device: return true
			pad.update(event,true,true)
			var down: bool= event is InputEventJoypadButton and event.pressed
			if opening:
				if down and event.button_index==JOY_BUTTON_B: close_modal()
			else:
				shore.link.controller.menu.handle(locker,event,down and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_X],close_modal)
			return true
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE:
			close_modal()
			return true
		return false
	if not change.visible: return false
	if (event is InputEventKey and event.physical_keycode==KEY_R and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y and event.pressed):
		store_gear()
		return true
	if event is InputEventScreenTouch and event.pressed and change.get_global_rect().has_point(event.position):
		shore.fingers[event.index]=0
		store_gear()
		return true
	return false

func release() -> void:
	finish()
	if modal(): shore.town.set_zone_modal(false)
	shore.net.dive_style_result.disconnect(_result)
	if locker: locker.queue_free()
	change.queue_free()
	queue_free()

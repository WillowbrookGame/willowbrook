extends SceneTree
## Regression for the short Beach touch HUD; dimensions are CSS-equivalent.
const FIT := preload("res://game/hud_fit.gd")
const STICK := preload("res://game/movement_thumbstick.gd")
const GUIDE := preload("res://game/fishing_guide.gd")
const METER := preload("res://game/fishing_reel_meter.gd")

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var viewport := SubViewport.new()
	root.add_child(viewport)
	var hud := CanvasLayer.new()
	viewport.add_child(hud)
	var camera := STICK.new()
	camera.name = "CameraThumbstick"
	camera.camera_control = true
	hud.add_child(camera)
	camera.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	var jump := _button(hud, "Jump")
	var put_away := _button(hud, "Put away")
	var cast := _button(hud, "Cast")
	var interact := _button(hud, "Interact")
	var guide := GUIDE.new()
	var meter := METER.new()
	hud.add_child(guide)
	hud.add_child(meter)

	const S := 2.0
	var sizes: Array[Vector2i] = [Vector2i(360,640),Vector2i(320,320),Vector2i(390,320),Vector2i(430,340),Vector2i(440,360),Vector2i(640,360),Vector2i(360,640)]
	var expected_beside := [false,true,true,true,true,true,false]
	for i in sizes.size():
		var css := sizes[i]
		viewport.size = css * int(S)
		await process_frame
		var lift := clampf((css.y-250.0)*0.2,0.0,24.0)
		camera.fit_hud(css.x*S,S,lift)
		FIT.right_button(interact,Vector2(185,48),0,S,true)
		FIT.right_button(cast,FIT.BEACH_CAST_SIZE,58,S,true)
		FIT.right_button(put_away,Vector2(96,46),112,S,true)
		FIT.right_button(jump,Vector2(82,46),174,S,true,true)
		var frame := Rect2(Vector2.ZERO,Vector2(css)*S).grow(-12*S)
		guide.fit(Vector2(css)*S,S)
		meter.fit(Vector2(css)*S,S)
		for cue: Rect2 in [guide.get_global_rect(),guide._catch_rect,meter.get_global_rect()]:
			_check(frame.grow(1).encloses(cue),"Fishing cue outside viewport at %s" % css)
			for control: Control in [camera,jump,cast,put_away,interact]:
				_check(not cue.intersects(control.get_global_rect()),"Fishing cue overlaps %s at %s" % [control.name,css])
		var rect := jump.get_global_rect()
		_check(frame.encloses(rect),"Jump fully within screen and margin at %s: %s" % [css,rect])
		for control in [camera,cast,put_away,interact]:
			_check(not rect.intersects(control.get_global_rect()),"Jump overlaps %s at %s" % [control.name,css])
		var beside := rect.end.x < camera.get_global_rect().position.x
		_check(beside == expected_beside[i],"Wrong Jump column after resize to %s" % css)

	camera.hide()
	var original := _button(hud, "Desktop comparison")
	FIT.right_button(original,Vector2(82,46),174,S,true)
	FIT.right_button(jump,Vector2(82,46),174,S,true,true)
	_check(jump.get_global_rect()==original.get_global_rect(),"Desktop positioning changed")
	if not _failed:
		print("PASS Beach fishing cues and Jump visible through compact and tablet viewport changes, without overlaps or desktop changes")
	quit(1 if _failed else 0)


func _button(hud: CanvasLayer, title: String) -> Button:
	var button := Button.new()
	button.name = title
	button.text = title
	hud.add_child(button)
	return button


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)

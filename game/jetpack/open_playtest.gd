extends SceneTree
const LINK := preload("res://game/skyhill/town_link.gd")
const SAVE := preload("res://game/skyhill/license_progress.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Jetpack-Playtests"):
		push_error("The Academy preview uses an isolated playtest profile.")
		quit(1)
		return
	if "--glider-preview" in OS.get_cmdline_user_args():
		var progress := SAVE.new("local")
		for i in range(progress.passed,SAVE.COMPLETE):
			if not progress.record_pass(i):
				push_error("Couldn't seed the preview glider license.")
				quit(1)
				return
		if not progress.licensed and not progress.award_license():
			push_error("Couldn't save the preview glider license.")
			quit(1)
			return
	# Use the normal Town entry contract so the preview can return there too.
	var result := await LINK.enter(self,"")
	if result != OK:
		quit(result)
		return
	await scene_changed
	var park := current_scene
	park.walker.global_position = park.walker.get_parent().to_global(park.ACADEMY_STOP + Vector3(1.2,.04,-.54))
	park._camera_pose(1.0)
	park._refresh_deck_hud()

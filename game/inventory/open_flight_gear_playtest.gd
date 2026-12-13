extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const LICENSE := preload("res://game/skyhill/license_progress.gd")
const TOWN := preload("res://game/town_layout.gd")

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	# Never seed the normal save. Gear is acquired at the actual shop.
	if not OS.get_user_data_dir().contains("Willowbrook-Flight-Gear-Playtest"):
		push_error("Use the isolated Flight Gear playtest launcher.")
		quit(1)
		return
	var mode := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "pilot"
	if mode != "unlicensed":
		var glider := LICENSE.new("local")
		for i in 3:
			if not glider.record_pass(i): break
		if not glider.licensed: glider.award_license()
	if mode == "pilot":
		var pack := LICENSE.new("local","","jetpack",6)
		for i in 6:
			if not pack.record_pass(i): break
		if not pack.licensed: pack.award_license()
	var profile := PROFILE.new()
	var state := profile.snapshot()
	if not state.has("flight_preview_seeded"):
		state.flight_preview_seeded = true
		state.stars = 300
		profile.commit(state)
	set_meta("town_room_return",{"at":TOWN.BUSINESS_DOORS.store+Vector3(0,.04,-2.0),"yaw":PI})
	change_scene_to_file("res://game/town.tscn")

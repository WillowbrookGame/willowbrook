extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")

func _initialize() -> void:
	_run.call_deferred()


func _require(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok


func _run() -> void:
	var save := "user://native-recovery-qa-%d.cfg" % OS.get_process_id()
	var backup := save + ".bak"
	var temp := ProjectSettings.globalize_path(save + ".tmp")
	var profile := PROFILE.new(save)
	if not _require(profile.change_stars(10) and profile.change_stars(10), "Could not start save fixture"): return
	var good_backup := FileAccess.get_file_as_bytes(backup)
	var broken := ConfigFile.new()
	var bad := profile.snapshot()
	bad.stars = -1
	broken.set_value("profile","version",PROFILE.PROFILE_VERSION)
	broken.set_value("profile","data",bad)
	if not _require(broken.save(save) == OK,"Could not create invalid primary fixture"): return
	profile = PROFILE.new(save)
	if not _require(profile.get_stars() == 10,"Detailed validation must recover the good backup"): return

	# A failed write must not publish the candidate or consume the valid backup.
	if not _require(DirAccess.make_dir_absolute(temp) == OK,"Could not create write failsafe fixture"): return
	if not _require(not profile.change_stars(3) and profile.get_stars() == 10,"Failed write changed native progress"): return
	if not _require(FileAccess.get_file_as_bytes(backup) == good_backup,"Failed write clobbered the last good backup"): return
	DirAccess.remove_absolute(temp)

	if not _require(profile.change_stars(1) and PROFILE.new(save).get_stars() == 11,"Recovered profile could not save and reload"): return
	if not _require(FileAccess.get_file_as_bytes(backup) == good_backup,"Recovery rotated invalid primary over the last good backup"): return
	if not _require(profile.change_stars(1),"Normal save after recovery failed"): return
	# A valid live file may rotate again, so the next fallback should have 11.
	if not _require(broken.save(save) == OK and PROFILE.new(save).get_stars() == 11,"Next recovery did not use the newest valid backup"): return
	for file in [save,backup]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS native save recovery: invalid primary never rotates, failed writes preserve backup, normal rotation resumes.")
	quit()

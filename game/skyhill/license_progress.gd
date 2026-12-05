extends RefCounted
## Local, per-profile license training. No currency, multiplayer reward, or Town unlock logic.
const LESSONS := ["Bullseye Landing", "Meadow Rings", "Ridge Rings"]
const COMPLETE := 3
var passed := 0
var licensed := false
var _path: String

static func player_scope(tree: SceneTree, use_browser_profile: bool) -> String:
	var scope := "local"
	if use_browser_profile:
		var account := tree.root.get_node_or_null("WillowbrookBrowserSession")
		if account != null:
			var profile: Variant = account.get("skyhill_progress_scope")
			if profile is String and not profile.is_empty():
				scope = "account:" + profile
	return scope

func _init(scope: String, save_path := "") -> void:
	_path = save_path if not save_path.is_empty() else "user://skyhill-%s.cfg" % scope.sha256_text()
	for path in [_path, _path + ".bak"]:
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		var count: Variant = cfg.get_value("skyhill", "passed", -1)
		var award: Variant = cfg.get_value("skyhill", "licensed", false)
		if count is int and count >= 0 and count <= COMPLETE and award is bool and (not award or count == COMPLETE):
			passed = count
			licensed = award
			break

func can_try(lesson: int) -> bool:
	return lesson >= 0 and lesson < COMPLETE and lesson <= passed

func record_pass(lesson: int) -> bool:
	if not can_try(lesson):
		return false
	return lesson < passed or _commit(lesson + 1, licensed)

func award_license() -> bool:
	return not licensed and passed == COMPLETE and _commit(passed, true)

func _commit(count: int, award: bool) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("skyhill", "passed", count)
	cfg.set_value("skyhill", "licensed", award)
	var path := ProjectSettings.globalize_path(_path)
	var temp := path + ".tmp"
	var backup := path + ".bak"
	if cfg.save(temp) != OK:
		return false
	var previous := ConfigFile.new()
	var has_good: bool = previous.load(path) == OK and previous.get_value("skyhill", "passed", -1) == passed and previous.get_value("skyhill", "licensed", null) == licensed
	if has_good and DirAccess.copy_absolute(path, backup) != OK:
		return false
	if DirAccess.rename_absolute(temp, path) != OK:
		return false
	passed = count
	licensed = award
	return true

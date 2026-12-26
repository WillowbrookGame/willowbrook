extends RefCounted
## Signed-in browser courses use the account session. Native play uses local files.
const LESSONS := ["Bullseye Landing", "Meadow Rings", "Ridge Rings"]
const COMPLETE := 3
var passed := 0
var licensed := false
var _path: String
var _complete: int
var _section: String
var _account: Node
var _scope: String
var _account_only: bool

static func player_scope(tree: SceneTree, use_browser_profile: bool) -> String:
	var scope := "local"
	if use_browser_profile:
		var account := tree.root.get_node_or_null("WillowbrookBrowserSession")
		if account != null:
			var profile: Variant = account.get("skyhill_progress_scope")
			if profile is String and not profile.is_empty():
				scope = "account:" + profile
	return scope

static func for_player(tree: SceneTree, browser_profile: bool, course := "skyhill", count := COMPLETE) -> RefCounted:
	var online := browser_profile or OS.has_feature("web")
	var scope := player_scope(tree, online)
	var record := new(scope, "", course, count, online)
	if scope != "local":
		var account := tree.root.get_node_or_null("WillowbrookBrowserSession")
		if account != null and account.has_method("account_flight_license"):
			record._account = account
			var saved: Dictionary = account.account_flight_license(course)
			record._merge_account(saved)
	return record

func _merge_account(saved: Dictionary) -> void:
	var count := int(saved.get("passed", 0))
	var award: bool = saved.get("licensed", false) == true
	if count < 0 or count > _complete or (award and count != _complete):
		return
	passed = maxi(passed, count)
	licensed = licensed or award

func _init(scope: String, save_path := "", course := "skyhill", count := COMPLETE, account_only := false) -> void:
	_scope = scope
	_complete = count
	_section = course
	_account_only = account_only
	if _account_only:
		return
	_path = save_path if not save_path.is_empty() else "user://%s-%s.cfg" % [course, scope.sha256_text()]
	for path in [_path, _path + ".bak"]:
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		var saved: Variant = cfg.get_value(_section, "passed", -1)
		var award: Variant = cfg.get_value(_section, "licensed", false)
		if saved is int and saved >= 0 and saved <= _complete and award is bool and (not award or saved == _complete):
			passed = saved
			licensed = award
			break

func can_try(lesson: int) -> bool:
	return lesson >= 0 and lesson < _complete and lesson <= passed

func record_pass(lesson: int) -> bool:
	if not can_try(lesson):
		return false
	return lesson < passed or _commit(lesson + 1, licensed)

func award_license() -> bool:
	return not licensed and passed == _complete and _commit(passed, true)

func _commit(count: int, award: bool) -> bool:
	if _account_only or OS.has_feature("web"):
		if not is_instance_valid(_account) or not _account.queue_flight_license(_scope, _section, count, award):
			return false
		passed = count
		licensed = award
		return true
	var cfg := ConfigFile.new()
	cfg.set_value(_section, "passed", count)
	cfg.set_value(_section, "licensed", award)
	var path := ProjectSettings.globalize_path(_path)
	var temp := path + ".tmp"
	var backup := path + ".bak"
	if cfg.save(temp) != OK:
		return false
	var previous := ConfigFile.new()
	var has_good := false
	if previous.load(path) == OK:
		var old: Variant = previous.get_value(_section, "passed", -1)
		var old_award: Variant = previous.get_value(_section, "licensed", null)
		has_good = old is int and old >= 0 and old <= _complete and old_award is bool and (not old_award or old == _complete)
	if has_good and DirAccess.copy_absolute(path, backup) != OK:
		return false
	if DirAccess.rename_absolute(temp, path) != OK:
		return false
	passed = count
	licensed = award
	return true

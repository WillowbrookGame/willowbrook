extends RefCounted
## Signed-in browser courses use the account session. Native play uses local files.
const LESSONS := ["Bullseye Landing", "Meadow Rings", "Ridge Rings"]
const COMPLETE := 3
const PRACTICE_KEY := &"skyhill_practice"
enum Storage { NATIVE, ACCOUNT, PRACTICE }
var passed := 0
var licensed := false
var _path: String
var _complete: int
var _section: String
var _account: Node
var _scope: String
var _storage: Storage
var _practice: Dictionary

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
	# Only the standalone web playtest requests a non-account course on web.
	# A failed login in Town must never switch an account course to practice.
	if not browser_profile:
		if OS.has_feature("web"): return for_practice(tree, course, count)
		return new("local", "", course, count)
	var scope := player_scope(tree, true)
	var record := new(scope, "", course, count, Storage.ACCOUNT)
	if scope != "local":
		var account := tree.root.get_node_or_null("WillowbrookBrowserSession")
		if account != null and account.has_method("account_flight_license"):
			record._account = account
			var saved: Dictionary = account.account_flight_license(course)
			record._load_record(saved)
	return record

static func for_practice(tree: SceneTree, course: String, count: int) -> RefCounted:
	# This dictionary lasts only for the current run, including cable car trips.
	# Preview shortcuts modify the scene's copy and never grant a real license.
	if not tree.has_meta(PRACTICE_KEY): tree.set_meta(PRACTICE_KEY, {})
	var record := new("practice", "", course, count, Storage.PRACTICE)
	record._practice = tree.get_meta(PRACTICE_KEY)
	record._load_record(record._practice.get(course, {}))
	return record

func _load_record(saved: Dictionary) -> void:
	var count := int(saved.get("passed", 0))
	var award: bool = saved.get("licensed", false) == true
	if count < 0 or count > _complete or (award and count != _complete):
		return
	passed = count
	licensed = award

func _init(scope: String, save_path := "", course := "skyhill", count := COMPLETE, storage := Storage.NATIVE) -> void:
	_scope = scope
	_complete = count
	_section = course
	_storage = storage
	if _storage != Storage.NATIVE:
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
	match _storage:
		Storage.PRACTICE:
			_practice[_section] = {"passed":count, "licensed":award}
		Storage.ACCOUNT:
			if not is_instance_valid(_account) or not _account.queue_flight_license(_scope, _section, count, award):
				return false
		Storage.NATIVE:
			if OS.has_feature("web") or not _save_file(count, award): return false
	passed = count
	licensed = award
	return true

func _save_file(count: int, award: bool) -> bool:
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
	return DirAccess.rename_absolute(temp, path) == OK

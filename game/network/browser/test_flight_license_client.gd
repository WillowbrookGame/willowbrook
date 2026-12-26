extends SceneTree
## Headless regression for the browser progression adapter with an isolated user directory.
const LICENSE := preload("res://game/skyhill/license_progress.gd")

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error(label)
		quit(1)
	return ok

func _run() -> void:
	var account: Node = root.get_node("WillowbrookBrowserSession")
	# Use the same scope conversion and lookup as a real JSON welcome packet.
	var profile_id: Variant = JSON.parse_string('{"id":487}').id
	account.skyhill_progress_scope = account.flight_profile_scope(profile_id)
	if not check(account.skyhill_progress_scope == "487", "numeric profile ID becomes a scope"): return
	account.admitted = true
	account._flight_licenses = {"skyhill":{"passed":0,"licensed":false},"jetpack":{"passed":0,"licensed":false}}
	var scope := LICENSE.player_scope(self, true)
	var legacy := LICENSE.new(scope)
	for n in range(3):
		if not check(legacy.record_pass(n), "award local fixture pass"): return
	if not check(legacy.award_license(), "award local fixture license"): return
	account._queue_saved_flight_licenses()
	if not check(account._flight_sync.skyhill == {"passed":3,"licensed":true}, "legacy credential queued from the signed-in browser"): return
	account._flight_licenses.skyhill = {"passed":3,"licensed":true}
	account._sync_flight_licenses(0)
	if not check(account._flight_sync.is_empty(), "server acknowledgement stops retries"): return

	account.skyhill_progress_scope = "fresh-fixture"
	if not check(not LICENSE.new("account:fresh-fixture").licensed, "no local credential"): return
	var browser_pilot := LICENSE.for_player(self, true)
	if not check(browser_pilot.licensed, "account license hydrates a new browser"): return
	account._flight_licenses.jetpack = {"passed":2,"licensed":false}
	var academy := LICENSE.for_player(self, true, "jetpack", 6)
	if not check(academy.passed == 2 and academy.record_pass(2), "resume remote academy lessons"): return
	if not check(account._flight_sync.jetpack == {"passed":3,"licensed":false}, "new lesson queued"): return
	if not check(not LICENSE.for_player(self, false).licensed, "standalone local-only progress stays separate"): return

	account.skyhill_progress_scope = "different-fixture"
	account._flight_sync.clear()
	browser_pilot._account.queue_flight_license("account:fresh-fixture", "jetpack", 6, true)
	if not check(account._flight_sync.is_empty(), "a stale scene cannot update another account"): return
	print("PASS browser flight license legacy import, fresh browser, lesson resume and account isolation")
	quit()

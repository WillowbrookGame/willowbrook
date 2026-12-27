extends SceneTree
## Headless regression for the browser progression adapter with an isolated user directory.
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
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
	var fixture := "fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	account.skyhill_progress_scope = fixture
	account.admitted = true
	account._flight_licenses = {"skyhill":{"passed":0,"licensed":false},"jetpack":{"passed":0,"licensed":false}}
	var scope := LICENSE.player_scope(self, true)
	var legacy := LICENSE.new(scope)
	for n in range(3):
		if not check(legacy.record_pass(n), "award local fixture pass"): return
	if not check(legacy.award_license(), "award local fixture license"): return
	if not check(not LICENSE.for_player(self, true).licensed, "browser cannot use a file directly"): return
	account._queue_saved_flight_licenses()
	if not check(account._flight_sync.skyhill == {"passed":3,"licensed":true}, "legacy credential queued from the signed-in browser"): return
	if not check(LICENSE.for_player(self, true).licensed, "queued import survives a scene change"): return
	var receipt := {
		"type":"progress","action":"flightLicense","ok":true,"text":"",
		"flightLicenses":{"skyhill":{"passed":3,"licensed":true},"jetpack":{"passed":0,"licensed":false}},
		"stars":0,"serverTime":100,"gardenLastTendedAt":null,
		"jobs":{"status":"","eligible":false,"starterWaitMs":{"cafe":0,"store":0,"park":0,"garden":0},"memberships":[],"completed":[],"available":[],"employers":[]},
		"scavenger":{"trophyAwarded":false,"rewardClaimed":false,"rewardKind":"","collected":[],"placements":[]},"scavengerLeaderboard":[]}
	var parsed := SCHEMA.parse(JSON.stringify(receipt).to_utf8_buffer())
	if not check(not parsed.is_empty(), "JSON flight license receipt reaches the account session"): return
	account._on_web_message(parsed)
	if not check(account._flight_sync.is_empty(), "server acknowledgement stops retries"): return

	for invalid in [{"passed":3,"licensed":1},{"passed":2,"licensed":true},{"passed":4,"licensed":false},{"passed":1.5,"licensed":false}]:
		var bad := receipt.duplicate(true)
		bad.flightLicenses.skyhill = invalid
		if not check(not SCHEMA.valid(bad), "reject invalid course record"): return
	account.skyhill_progress_scope = "fresh-fixture"
	if not check(not LICENSE.new("account:fresh-fixture").licensed, "no local credential"): return
	var browser_pilot := LICENSE.for_player(self, true)
	if not check(browser_pilot.licensed, "account license hydrates a new browser"): return
	account._flight_licenses.jetpack = {"passed":2,"licensed":false}
	var academy := LICENSE.for_player(self, true, "jetpack", 6)
	if not check(academy.passed == 2 and academy.record_pass(2), "resume remote academy lessons"): return
	if not check(account._flight_sync.jetpack == {"passed":3,"licensed":false}, "new lesson queued"): return
	if not check(LICENSE.for_player(self, true, "jetpack", 6).passed == 3, "resume an unconfirmed lesson"): return
	account.admitted = false
	account._reconnect_attempt = 0
	for n in range(3,6):
		if not check(academy.record_pass(n), "save remaining Jetpack lessons"): return
	if not check(academy.award_license(), "graduate during a reconnect"): return
	if not check(account._flight_sync.jetpack.licensed, "retain pending graduation until reauthenticated"): return
	account._reconnect_attempt = -1
	account.admitted = true
	var path := "user://jetpack-%s.cfg" % "account:fresh-fixture".sha256_text()
	if not check(not FileAccess.file_exists(path), "no browser course file written"): return
	receipt.flightLicenses.jetpack = {"passed":6,"licensed":false}
	account._on_web_message(receipt)
	if not check(account._flight_sync.jetpack.licensed, "last pass cannot acknowledge graduation"): return
	receipt.ok = false
	receipt.text = "Flight progress could not be saved. Try again."
	account._on_web_message(SCHEMA.parse(JSON.stringify(receipt).to_utf8_buffer()))
	if not check(account._flight_sync.jetpack.licensed, "disk failure preserves pending award"): return
	receipt.flightLicenses.jetpack.licensed = true
	receipt.ok = true
	receipt.text = ""
	account._on_web_message(receipt)
	if not check(account._flight_sync.is_empty() and LICENSE.for_player(self, true, "jetpack", 6).licensed, "graduation confirmed"): return
	if not check(not LICENSE.for_player(self, false).licensed, "standalone local-only progress stays separate"): return

	var training := LICENSE.for_practice(self, "skyhill", 3)
	if not check(training.passed == 0, "offline practice does not inherit the signed-in license"): return
	for n in 3:
		if not check(training.record_pass(n), "practice lesson"): return
	if not check(training.award_license() and LICENSE.for_practice(self, "skyhill", 3).licensed, "cable car keeps practice progress"): return
	var demo := LICENSE.for_practice(self, "jetpack", 6)
	demo.passed = 6
	demo.licensed = true
	if not check(LICENSE.for_practice(self, "jetpack", 6).passed == 0, "deep-link replay does not change practice lessons"): return
	remove_meta(LICENSE.PRACTICE_KEY)
	if not check(LICENSE.for_practice(self, "skyhill", 3).passed == 0 and account._flight_sync.is_empty(), "practice cannot persist or sync"): return
	account.skyhill_progress_scope = "different-fixture"
	account._flight_licenses.jetpack = {"passed":0,"licensed":false}
	var accepted: bool = browser_pilot._account.queue_flight_license("account:fresh-fixture", "jetpack", 6, true)
	if not check(not accepted and account._flight_sync.is_empty(), "a stale scene cannot update another account"): return
	account.admitted = false
	if not check(not LICENSE.for_player(self, true).record_pass(0), "signed-out course cannot save locally"): return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy._path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy._path + ".bak"))
	print("PASS browser flight credentials, legacy import, receipts, failed save retry, graduation and account isolation")
	quit()

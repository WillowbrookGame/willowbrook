extends SceneTree
## Run with --headless --script res://game/network/browser/test_town_entry.gd
var failures := 0

func _initialize() -> void:
	_check_entry.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _check_entry() -> void:
	var session := root.get_node("WillowbrookBrowserSession")
	session.zone = "town"
	session.admitted = true
	session._town_entry_deadline = 1500
	var packet := {"type":"world","zone":"private","presence":[],"players":[]}
	session._on_web_message(packet)
	_check(not session._town_entry_ready(100, 1000), "A private snapshot cannot open Town")
	_check(session._town_entry_ready(1500, 0), "A missing snapshot must time out")
	packet.zone = "town"
	session._on_web_message(packet)
	var first: int = session._town_snapshot_draw
	_check(first >= 0 and not session._town_entry_ready(200, first+1), "Wait for the live scene to render")
	session._town_snapshot_draw = first + 5
	session._on_web_message(packet)
	_check(session._town_snapshot_draw == first + 5, "Later snapshots must not restart the wait")
	_check(session._town_entry_ready(300, first+5+session.TOWN_ENTRY_DRAWS), "A rendered scene can open before the deadline")
	session.admitted = false
	session._sync_gate()
	_check(session._town_entry_deadline == 0, "A disconnect cancels pending entry")
	session.admitted = true
	session._town_entry_deadline = 1500
	session.zone = "reef"
	session._sync_gate()
	_check(session._town_entry_deadline == 0, "Other scenes must not inherit Town's wait")
	if failures == 0:
		print("PASS Town entry waits for rendered snapshots and recovers from timeout, disconnect and zone change")
	quit(1 if failures else 0)

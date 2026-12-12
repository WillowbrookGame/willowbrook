extends SceneTree
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const SESSION := preload("res://game/network/browser/account_session.gd")
var replies := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1:
		quit(1)
		return
	var message := SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	if message.get("action")!="parkMowing" or message.get("earned")!=13:
		push_error("Godot rejected the real Park payout reply")
		quit(1)
		return
	var session := SESSION.new()
	var badge := Label.new()
	session._star_badge=badge
	session.admitted=true
	session.park_mowing_reply.connect(func(_data): replies+=1)
	session._on_web_message(message)
	session._on_web_message(message)
	var ok := replies==2 and session.park_mowing_available() and badge.text=="Stars: 43"
	badge.free()
	session.free()
	if ok: print("PASS Godot Park: real account reply updates the Stars badge once to the authoritative total.")
	quit(0 if ok else 1)

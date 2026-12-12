extends SceneTree
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const SESSION := preload("res://game/network/browser/account_session.gd")
var replies := 0
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(1)
		return
	var start := SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	var paid := SCHEMA.parse(FileAccess.get_file_as_bytes(args[1]))
	if start.get("operation") != "start" or paid.get("operation") != "finish" or paid.get("earned") != 2:
		push_error("Godot rejected captured Starlight packets")
		quit(1)
		return
	var account := SESSION.new()
	var badge := Label.new()
	account._star_badge = badge
	account.admitted = true
	account.starlight_reply.connect(func(_value): replies+=1)
	account._on_web_message(start)
	account._on_web_message(paid)
	account._on_web_message(paid)
	var ok := account.starlight_available() and replies==3 and badge.text=="Stars: 21"
	badge.free()
	account.free()
	if ok: print("PASS Godot accepts signed-in Starlight scheduling and wallet replies.")
	quit(0 if ok else 1)

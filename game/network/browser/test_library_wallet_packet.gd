extends SceneTree
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const SESSION := preload("res://game/network/browser/account_session.gd")
var replies := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(1)
		return
	var picked := SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	var paid := SCHEMA.parse(FileAccess.get_file_as_bytes(args[1]))
	if picked.get("operation")!="pick" or paid.get("operation")!="shelve" or paid.get("earned")!=3:
		push_error("Godot rejected real Library replies")
		quit(1)
		return
	var session := SESSION.new()
	var badge := Label.new()
	session._star_badge = badge
	session.admitted = true
	session.library_reply.connect(func(_data): replies+=1)
	session._on_web_message(picked)
	session._on_web_message(paid)
	session._on_web_message(paid)
	var ok := replies==3 and session.library_shelving_available() and badge.text=="Stars: 22"
	badge.free()
	session.free()
	if ok: print("PASS Godot Library: captured real account replies and saved Stars display.")
	quit(0 if ok else 1)

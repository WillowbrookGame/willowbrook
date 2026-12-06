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
	var paid := SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	if paid.get("action")!="bankCoins" or paid.get("earned")!=3:
		push_error("Godot rejected the real Bank payout reply")
		quit(1)
		return
	var session := SESSION.new()
	var badge := Label.new()
	session._star_badge = badge
	session.admitted = true
	session.bank_coins_reply.connect(func(_data): replies+=1)
	session._on_web_message(paid)
	session._on_web_message(paid)
	var ok := replies==2 and session.bank_coin_work_available() and badge.text=="Stars: 22"
	badge.free()
	session.free()
	if ok: print("PASS Godot Bank: authenticated account packet and saved Stars display.")
	quit(0 if ok else 1)

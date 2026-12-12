extends SceneTree
## Read the real purchase packet saved by test_flight_gear_preview.mjs.
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const SESSION := preload("res://game/network/browser/account_session.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var receipt := SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	if receipt.get("action") != "flightGear":
		push_error("Flight gear receipt rejected")
		quit(1)
		return
	var account := SESSION.new()
	account.admitted = true
	account._on_web_message(receipt)
	var ok: bool = account.saved_flight_gear() == ["hang_glider"] and account.saved_stars() == 240 \
		and account.player_avatar_id() == "female-aria" and account.wardrobe.get("style") == "---3-"
	receipt.flightGear = ["unknown"]
	ok = ok and not SCHEMA.valid(receipt)
	account.free()
	if ok: print("PASS flight gear receipt keeps the pilot and outfit and updates gear and Stars")
	quit(0 if ok else 1)

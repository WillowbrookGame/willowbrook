extends SceneTree
## Feed captured signed-in server packets through the browser wallet client.
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const SESSION := preload("res://game/network/browser/account_session.gd")
var seen: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		push_error("Pass captured Cafe order and reward JSON files.")
		quit(1)
		return
	var order:=SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	var reward:=SCHEMA.parse(FileAccess.get_file_as_bytes(args[1]))
	if order.get("action")!="cafe" or order.get("operation")!="order" or reward.get("operation")!="serve":
		push_error("The browser schema dropped the Cafe order or reward.")
		quit(1)
		return
	var bad:=reward.merged({"earned":15},true)
	if SCHEMA.valid(bad):
		push_error("Out-of-range Cafe rewards must be rejected.")
		quit(1)
		return
	var session:=SESSION.new()
	var badge:=Label.new()
	session._star_badge=badge
	session.admitted=true
	session.cafe_reply.connect(func(message): seen.append(message))
	session._on_web_message(order)
	session._on_web_message(reward)
	session._on_web_message(reward)
	var ok:=seen.size()==3 and badge.text=="Stars: %d" % int(reward.stars) and int(reward.stars)-int(order.stars)==int(reward.earned)
	session.free()
	badge.free()
	if not ok: push_error("Browser Cafe payout did not update the account wallet exactly once.")
	else: print("PASS Cafe wallet packet: real server order and reward accepted, account Stars updated without double credit.")
	quit(0 if ok else 1)

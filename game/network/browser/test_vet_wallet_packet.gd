extends SceneTree
const SCHEMA:=preload("res://game/network/browser/message_schema.gd")
const SESSION:=preload("res://game/network/browser/account_session.gd")
var notices:=0
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		push_error("Pass the two captured vet packets.")
		quit(1)
		return
	var start:=SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	var paid:=SCHEMA.parse(FileAccess.get_file_as_bytes(args[1]))
	if start.get("action")!="vetCare" or paid.get("operation")!="finish":
		push_error("The browser client rejected real clinic packets.")
		quit(1)
		return
	var session:=SESSION.new()
	var badge:=Label.new()
	session._star_badge=badge
	session.admitted=true
	session.vet_care_reply.connect(func(_data): notices+=1)
	session._on_web_message(start)
	session._on_web_message(paid)
	session._on_web_message(paid)
	var ok:=notices==3 and badge.text=="Stars: 2"
	badge.free()
	session.free()
	if ok: print("PASS vet wallet packet: real browser schema, account Stars badge and replay.")
	else: push_error("Clinic wallet did not show exactly two Stars.")
	quit(0 if ok else 1)

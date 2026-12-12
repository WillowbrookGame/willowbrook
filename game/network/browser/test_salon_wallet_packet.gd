extends SceneTree
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const SESSION := preload("res://game/network/browser/account_session.gd")
const FLOW := preload("res://game/salon/styling_account.gd")
var replies := 0
var payouts: Array[int] = []

class FixtureAccount extends Node:
	signal salon_reply(message: Dictionary)
	var sent := {}
	func salon_command(op: String, fields: Dictionary) -> bool:
		sent = fields.duplicate()
		sent["operation"] = op
		return true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(1)
		return
	var start := SCHEMA.parse(FileAccess.get_file_as_bytes(args[0]))
	var paid := SCHEMA.parse(FileAccess.get_file_as_bytes(args[1]))
	if start.get("operation")!="start" or paid.get("operation")!="finish" or paid.get("earned")!=1:
		push_error("Godot rejected real Salon packets")
		quit(1)
		return
	var session := SESSION.new()
	var badge := Label.new()
	session._star_badge = badge
	session.admitted = true
	session.salon_reply.connect(func(_data): replies+=1)
	session._on_web_message(start)
	session._on_web_message(paid)
	session._on_web_message(paid)
	var ok := replies==3 and session.salon_styling_available() and badge.text=="Stars: 20"
	badge.free()
	session.free()

	var stub := FixtureAccount.new()
	var flow := FLOW.new()
	flow.attach(stub)
	flow.paid.connect(func(earned: int): payouts.append(earned))
	flow.reset(false,1)
	flow.active = true
	flow.record("brush",0)
	flow.record("brush",2)
	flow.record("brush",1)
	flow.record("ribbon",1)
	flow.finish()
	flow._process(0)
	ok = ok and stub.sent.operation=="start" and stub.sent.color==1
	stub.salon_reply.emit({"operation":"start","request":flow.request,"step":0,"ok":true})
	for i in 4:
		flow.deadline = 0
		flow._process(0)
		ok = ok and stub.sent.operation=="step" and stub.sent.step==i+1
		stub.salon_reply.emit({"operation":"step","request":flow.request,"step":i+1,"ok":true})
	flow.deadline = 0
	flow._process(0)
	ok = ok and stub.sent.operation=="finish" and payouts.is_empty()
	var result := {"operation":"finish","request":flow.request,"step":4,"ok":true,"complete":true,"earned":1}
	stub.salon_reply.emit(result)
	stub.salon_reply.emit(result)
	ok = ok and payouts==[1]
	flow.free()
	stub.free()
	if ok: print("PASS Godot Salon: real account packets, Stars badge, queued tools, confirmed payment once.")
	quit(0 if ok else 1)


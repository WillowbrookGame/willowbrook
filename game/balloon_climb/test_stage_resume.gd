extends SceneTree
## Exercise the actual course and account queue with no browser or live server.
const Course := preload("res://game/balloon_climb/course.gd")
const Zone := preload("res://game/balloon_climb/climb.tscn")
const STARTS := [0,1,2,3,7,11,15,19,23,27,31,35,39,43,47]
var failures := 0

class Account:
	extends "res://game/network/browser/account_session.gd"
	var sent: Array[Dictionary] = []
	func _send_packet(packet: Dictionary) -> bool:
		sent.append(packet.duplicate(true))
		return true

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, why: String) -> void:
	if ok: return
	failures += 1
	push_error(why)

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_packed(Zone)
	await scene_changed
	var zone := current_scene
	var native: Node = zone.session
	var account := Account.new()
	account.admitted = true
	account._skate_account_id = 8
	zone.session = account
	var saves := account.activities
	saves.begin(8,{})
	zone._load_flag()
	check(zone.surface==0 and not zone.resumed,"First visit starts at the launch basket")
	for n in range(51):
		var first: int = STARTS[Course.stage(Course.FLAGS[n])]
		check(Course.stage_start(n)==first and Course.safe_leg(first)==first,"Stage entrance for leg %d"%n)
	for i in range(1,STARTS.size()):
		var n: int = STARTS[i]
		zone._land(Course.FLAGS[n])
		check(account.sent.size()==i,"One immediate write on stage %d"%i)
		var packet: Dictionary = account.sent.back()
		check(packet.value==n and packet.climbStart==n,"Stage and unlock travel together")
		saves.receive({"action":"activitySave","requestId":packet.requestId,"ok":true,"activitySaves":{"climb":n}})
		check(saves.climb_start()==n,"Confirmed entrance stays available")
		zone._reset_at(0)
		zone._load_flag()
		for frame in 20: await physics_frame
		check(zone.resumed and zone.surface==Course.FLAGS[n] and zone.anchor==zone.surface and
			zone.player.is_on_floor() and zone.course.active.has(zone.surface),"Playable stage %d"%i)
		check(not zone.finished and not zone.started and zone.elapsed==0,"No automatic timer or summit")
	check(account.sent.size()==14,"Loading a stage does not write or award progress")
	zone._restart()
	check(zone.surface==0 and saves.climb_start()==0 and zone.highest==47,"Restart keeps the flag selector")
	zone.selected = 9
	zone._continue()
	check(zone.anchor==Course.FLAGS[9] and saves.climb_start()==7,"Choose a gold flag inside The Rigging")
	var last: Dictionary = account.sent.back()
	check(last.value==47 and last.climbStart==7,"Earlier replay retains highest unlock")
	saves.begin(8,{"climb":47},0)
	saves.flush(account,Time.get_ticks_msec())
	check(account.sent.back()==last and saves.climb_start()==7,"Reconnect keeps the pending replay position")
	zone._load_flag()
	check(zone.anchor==Course.FLAGS[7] and zone.highest==47,"Return to the stage entrance, not the exact flag")
	saves.receive({"action":"activitySave","requestId":last.requestId,"ok":true,"activitySaves":{"climb":47}})
	zone._land(Course.FLAGS[11])
	check(saves.climb_start()==11 and account.sent.back().value==47,"Advance a replay below the high score")
	saves.begin(9,{"climb":17})
	zone._load_flag()
	check(zone.anchor==Course.FLAGS[15] and zone.highest==17,"Legacy save falls back to the start of Honeycomb")
	saves.begin(9,{"climb":17},47)
	zone._load_flag()
	check(zone.anchor==Course.FLAGS[15],"Ignore a stage above the last unlock")
	saves.begin(10,{})
	check(saves.climb_start()==-1 and saves.pending.is_empty(),"New account has no inherited progress")
	zone.session = native
	account.free()
	if not failures: print("PASS all 15 Balloon Climb stages, safe landings, replay, reconnect and old saves")
	quit(failures)

extends SceneTree
## Use the production account adapter, with the WebSocket replaced by a recorder.
const SAVE := preload("res://game/network/browser/activity_saves.gd")
const BAG := preload("res://game/inventory/backpack.gd")
const CLUB := preload("res://game/snowbell/club.gd")
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
var failures := 0

class Account:
	extends "res://game/network/browser/account_session.gd"
	var sent: Array[Dictionary] = []
	func _send_packet(m: Dictionary) -> bool:
		sent.append(m.duplicate(true))
		return true

func check(ok: bool, description: String) -> void:
	if ok: return
	failures += 1
	push_error(description)

func _initialize() -> void:
	_run.call_deferred()

func _legacy() -> Dictionary:
	var folder := "user://activity-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var cfg := ConfigFile.new()
	var file := folder.path_join("snowbell_8.cfg")
	cfg.set_value("garage","kit",2)
	cfg.set_value("garage","badges",1)
	cfg.set_value("garage","cups",3)
	cfg.set_value("audio","fx_off",true)
	cfg.set_value("laps","1",30.6)
	cfg.set_value("medals","0",2)
	check(cfg.save(file)==OK,"Create separate old garage")
	var garage: Dictionary = SAVE.legacy("snowbell",8,[],folder)
	check(SAVE.valid_section("snowbell",garage) and garage.fx_off and garage.records[1]==30.6,"Keep times and settings")
	check(SAVE.legacy("snowbell",9,[],folder)==null,"Legacy garage is scoped by account")
	DirAccess.remove_absolute(file)
	cfg.clear()
	file = folder.path_join("backpack-%s.cfg.bak" % "8".sha256_text())
	cfg.set_value("profile","data",{"stars":700,"backpack":{"collected":["garden_seeds"],"selected":"jetpack"}})
	check(cfg.save(file)==OK,"Create old backpack backup")
	var bag: Dictionary = SAVE.legacy("backpack",8,[],folder)
	check(bag=={"collected":["garden_seeds"],"selected":""},"Import pickups, ignore the wallet and unowned gear")
	DirAccess.remove_absolute(file)
	cfg.clear()
	file = folder.path_join("river_web_8.cfg")
	cfg.set_value("outfit","kit",5)
	check(cfg.save(file)==OK and SAVE.legacy("raft",8,[],folder)==5,"Raft outfit import")
	DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(folder)
	return garage

func _run() -> void:
	var garage := _legacy()
	var session := Account.new()
	session.admitted = true
	session._skate_account_id = 8
	var saves := session.activities
	saves.begin(8,{})
	check(saves.submit(session,"climb",9,true),"Queue imported checkpoint")
	var first := session.sent.back() as Dictionary
	check(saves.submit(session,"climb",17),"Send a newer checkpoint immediately")
	var second := session.sent.back() as Dictionary
	saves.receive({"action":"activitySave","requestId":first.requestId,"ok":true,"activitySaves":{"climb":9}})
	check(saves.value("climb",0)==17 and saves.pending.size()==1,"An earlier reply cannot cancel a newer write")
	saves.receive({"action":"activitySave","requestId":second.requestId,"ok":false,"retry":true,"activitySaves":{"climb":9}})
	session.admitted = false
	saves.flush(session,Time.get_ticks_msec()+2000)
	check(session.sent.size()==2,"Hold pending writes during reconnect")
	session.admitted = true
	saves.begin(8,{"climb":9})
	saves.flush(session,Time.get_ticks_msec())
	check(session.sent.size()==3 and session.sent.back()==second,"Reconnect retries the same request")
	var reply := {"type":"progress","action":"activitySave","requestId":second.requestId,"ok":true,"retry":false,
		"activitySaves":{"climb":17,"snowbell":garage},"stars":0,"serverTime":100,"gardenLastTendedAt":null,
		"jobs":{"status":"","eligible":false,"starterWaitMs":{"cafe":0,"store":0,"park":0,"garden":0},"memberships":[],"completed":[],"available":[],"employers":[]},
		"scavenger":{"trophyAwarded":false,"rewardClaimed":false,"rewardKind":"","collected":[],"placements":[]},"scavengerLeaderboard":[]}
	var parsed := SCHEMA.parse(JSON.stringify(reply).to_utf8_buffer())
	check(not parsed.is_empty(),"Accept a real JSON acknowledgement")
	if not parsed.is_empty(): session._on_web_message(parsed)
	check(saves.pending.is_empty() and saves.value("climb",0)==17,"Only a confirmed write completes the save")
	reply.activitySaves.snowbell.medals = [4,0,0]
	check(not SCHEMA.valid(reply),"Reject malformed garage totals")
	var club := CLUB.new()
	club.bind_account(session)
	check(club.fx_off and club.kit==2 and club.cups==3,"Garage restores from account")
	club.cycle(1)
	check(saves.value("snowbell",{}).kit==5,"Garage submits the new kit")
	var bag := BAG.new(BAG.AccountBag.new(session))
	check(bag.collect_sample("garden_seeds") and bag.choose("garden_seeds"),"Send backpack changes")
	check(bag.snapshot().items.garden_seeds==3,"Derive quantity from catalog")
	session._accept_skate({"epoch":0,"progress":{}})
	check(session.queue_skate_progress({"started":true,"parts":1}),"Queue new skate quest")
	session._accept_skate({"epoch":1,"progress":{}})
	check(session._pending_skate.is_empty(),"Reset invalidates queued skate writes")
	session._skate_account_id = 9
	saves.begin(9,{})
	check(saves.pending.is_empty() and not bag.choose("field_notebook"),"A different player never inherits a pending save")
	saves.begin(9,null)
	check(not saves.submit(session,"climb",12),"No local fallback on an unsupported server")
	session.free()
	if not failures: print("PASS browser migrations, save acknowledgements, retry, reconnect, account changes and reset")
	quit(failures)

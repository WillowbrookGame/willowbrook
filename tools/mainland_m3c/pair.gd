extends "res://tools/mainland_m3a/check.gd"
# Only the browser's transport setup and tab session storage need a desktop substitute.
class Client extends "res://game/network/browser/account_session.gd":
	func _web_leave(message: String) -> void:
		print("Session ended ",message)
		super._web_leave(message)
	func _transport_lost(code: int) -> void:
		print("Transport ",code," ",_web.get_close_reason() if _web and _web.get_ready_state()==WebSocketPeer.STATE_CLOSED else "")
		super._transport_lost(code)

	var token := ""
	var port: String
	func _read_token() -> String: return token
	func _store_token(value: String) -> void: token=value
	func _begin_login(packet: Dictionary) -> void:
		var addr := "127.0.0.1:"+port
		var socket := WebSocketPeer.new()
		socket.handshake_headers=PackedStringArray(["Origin: http://"+addr])
		socket.inbound_buffer_size=1048576
		socket.outbound_buffer_size=32768
		assert(socket.connect_to_url("ws://"+addr+"/play")==OK)
		_auth=packet.duplicate()
		_auth.housePaint=true
		_join_sent=false
		_web=socket
		_hello_deadline=Time.get_ticks_msec()+8000

var actor := 0
var sync: String
var only := ""
var lens: Camera3D
var last_zone: String
var samples := 0
var missed := 0
var phase: String
var limited := false
var log_file: FileAccess
var checks := 0

func barrier(tag: String):
	var prefix:=sync+"/"+tag
	var file:=FileAccess.open(prefix+str(actor),FileAccess.WRITE)
	file.store_string(JSON.stringify([body.position.x,body.position.y,body.position.z]))
	file.close()
	var other:=prefix+str(1-actor)
	var deadline:=Time.get_ticks_msec()+15000
	while not FileAccess.file_exists(other) or FileAccess.get_file_as_string(other).length()<3:
		if Time.get_ticks_msec()>deadline:
			push_error("Barrier "+tag)
			quit(1)
			return Vector3.INF
		await process_frame
	var p=JSON.parse_string(FileAccess.get_file_as_string(other))
	return Vector3(p[0],p[1],p[2])

func visible_peer() -> bool:
	if not session.admitted or session.rows.size()!=1 or session._ghosts.size()!=1: return false
	var peer=session._ghosts.values()[0]
	return peer.node.is_visible_in_tree() and peer.node.global_position.distance_to(body.position)<58.

func see(goal: Vector3):
	var until:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<until:
		if visible_peer():
			var estimate: Vector3=session._ghosts.values()[0].node.global_position
			if estimate.distance_to(goal)<.35: return true
		await process_frame
	print("FAIL peer ",phase," expected ",goal," zone ",session.zone," rows ",session.rows.size()," local ",body.position," peer ",session._ghosts.values()[0].node.position if session._ghosts.size() else null)
	failed+=1
	return false

func _physics_process(_delta: float) -> bool:
	if not limited: return false
	samples+=1
	var seen:=visible_peer()
	if not seen or town.camera!=lens or not lens.current:
		if missed==0: print("FAIL disappeared ",phase," ",body.position," ",session.zone)
		missed+=1
	var other: Vector3=session._ghosts.values()[0].node.global_position if seen else Vector3.INF
	log_file.store_line("%s,%d,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f"%[phase,Time.get_ticks_msec(),session.zone,body.position.x,body.position.y,body.position.z,other.x,other.y,other.z])
	if last_zone!=session.zone:
		print("Zone ",phase," ",session.zone," at ",body.position)
		last_zone=session.zone
	return false

func shot(tag: String):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sync.get_base_dir()+"/"+tag+"-"+str(actor)+".png")==OK,"Save frame")

func go(goal: Vector2):
	var start:=body.position
	var previous:=start
	for i in 380:
		var diff := goal-Vector2(body.position.x,body.position.z)
		if diff.length()<.2:break
		body.touch_motion=diff.normalized().rotated(body.rotation.y)
		await physics_frame
		if not body.is_on_floor() and not town.mainland.coast.active and not phase=="shore":
			print("FAIL footing ",phase," ",body.position," direction ",diff.normalized())
			failed+=1
			break
		if previous.distance_to(body.position)>.4:
			print("FAIL jump ",phase," ",previous," ",body.position)
			failed+=1
			break
		previous=body.position
	body.touch_motion=Vector2.ZERO
	await frames(5)
	if Vector2(body.position.x,body.position.z).distance_to(goal)>.32:
		print("FAIL stopped ",phase," ",body.position," toward ",goal)
		for i in body.get_slide_collision_count(): print(body.get_slide_collision(i).get_collider().get_path())
		failed+=1

func leg(tag: String,a: Vector2,b: Vector2,watch: Vector2,expected: String,y:=.15):
	if only!="" and not tag in only.split(","):return
	phase=tag
	checks+=1
	last_zone=""
	var at:=watch if actor else a
	body.position=Vector3(at.x,y,at.y)
	body.velocity=Vector3.ZERO
	body.touch_motion=Vector2.ZERO
	town.restore_walking_camera(atan2(at.x-b.x,at.y-b.y))
	await frames(87)
	var goal=await barrier(tag+"-start")
	var ready=await see(goal)
	await barrier(tag+"-near")
	print("Start ",phase," ",body.position," ",session.zone)
	var first: String=session.zone
	limited=ready
	if actor==0: await go(b)
	goal=await barrier(tag+"-finish")
	await see(goal)
	if actor==0:check(session.zone==expected,"Expected "+tag+" "+expected+" got "+session.zone)
	if actor: town.restore_walking_camera(atan2(body.position.x-goal.x,body.position.z-goal.z))
	await frames(5)
	await shot(tag)
	print("Across ",phase," ",body.position," ",session.zone," peer ",goal)
	await barrier(tag+"-photo")
	if tag=="shore":
		limited=false
		if actor==0:
			check(town.mainland.coast.active,"Expected swimming")
			session._web.close(1012,"Local trial")
			var deadline:=Time.get_ticks_msec()+8000
			while session.admitted and Time.get_ticks_msec()<deadline:await process_frame
			check(not session.admitted,"Disconnect")
			while not session.admitted and Time.get_ticks_msec()<deadline:await process_frame
			check(session.admitted,"Session recovery")
		goal=await barrier(tag+"-online")
		ready=await see(goal)
		print("Reconnected ",session.admitted," peer ",ready)
		await barrier(tag+"-again")
		limited=ready
	if actor==0: await go(a)
	goal=await barrier(tag+"-back")
	await see(goal)
	check(session.zone==first and body.is_on_floor(),"Return "+tag)
	limited=false
	print("Back ",phase," ",body.position," ",session.zone," missed ",missed)
	await barrier(tag+"-done")

func run():
	await run_pair()

func run_pair():
	var port: String
	for arg in flags:
		if arg.begins_with("--sync="):sync=arg.trim_prefix("--sync=")
		if arg.begins_with("--actor="):actor=int(arg.trim_prefix("--actor="))
		if arg.begins_with("--port="):port=arg.trim_prefix("--port=")
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
	log_file=FileAccess.open(sync.get_base_dir()+("/fallback-" if only=="fallback" else "/positions-")+str(actor)+".csv",FileAccess.WRITE)
	root.get_node("WillowbrookSession").name="OfflineSession"
	session=Client.new()
	session.port=port
	session.name="WillowbrookSession"
	root.add_child(session)
	town=load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene=town
	body=town.player
	lens=town.camera
	if only=="ride" and actor:await barrier("mounted")
	session._begin_login({"type":"login","username":"field_qa_"+str(actor),"password":"temporary field pair "+str(actor)})
	await frames(15)
	for i in 500:
		if session.admitted: break
		await physics_frame
	if not session.admitted:
		push_error("Local login failed")
		quit(1)
		return
	print("Online ",actor," ",session.zone)
	var homes=Streets.new()
	town.add_child(homes)
	homes.account=session
	town.cedar=load("res://game/home/neighborhood/cedar_grove.gd").new()
	town.add_child(town.cedar)
	town.cedar.setup(town,homes)
	await route()
	if only in ["lesson","surface","fallback"]:
		print("Done ",failed," ",only)
	else:
		check(checks>0 and samples>0 and missed==0,"Peer checks")
		print("Done ",failed," checks ",checks," samples ",samples," missed ",missed)
	limited=false
	log_file.close()
	session.leave_session()
	if is_instance_valid(town):town.queue_free()
	await frames(3)
	quit(int(failed>0))

func route():
	await leg("arch",Vector2(72,-13),Vector2(84,-10),Vector2(74,-10),"woods")
	await leg("lane",Vector2(-38.5,-40),Vector2(-37,-53),Vector2(-36,-42),"airfield")
	await leg("foot",Vector2(76,49),Vector2(88,54),Vector2(77,51),"town",2.)
	await leg("west",Vector2(-72,-10),Vector2(-93,-14),Vector2(-76,-13),"neighborhood")
	await leg("cedar",Vector2(-153,-113),Vector2(-151,-96),Vector2(-155,-111),"neighborhood")
	await leg("maple",Vector2(-288,99),Vector2(-285,80),Vector2(-289,95),"neighborhood")
	await leg("fern",Vector2(-421,-113),Vector2(-419,-96),Vector2(-423,-111),"neighborhood")
	await leg("birch",Vector2(-556,99),Vector2(-553,80),Vector2(-557,95),"neighborhood")
	await leg("air",Vector2(-27.7,-182),Vector2(-25.9,-168),Vector2(-29,-181),"airfield")
	await leg("forest",Vector2(238,-14),Vector2(224,-10),Vector2(236,-10),"woods")
	await leg("ridge",Vector2(193,71),Vector2(208,70),Vector2(195,72),"skyhill",14.)
	await leg("shore",Vector2(-599,146),Vector2(-601,160),Vector2(-602,148),"town")

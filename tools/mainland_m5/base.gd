extends "res://tools/mainland_m3c/pair.gd"
const Quest := preload("res://game/skatepark/skate_quest.gd")
const Motion := preload("res://game/skatepark/skate_motion.gd")

# Use the real browser account queue from native tests. The caller installs
# this after Town setup, so no character data or private files enter the test.
class AccountQuest extends RefCounted:
	var client
	func snapshot() -> Dictionary:
		return {Quest.KEY:client.skate_account_progress().get("progress",{})}
	func commit(data: Dictionary) -> bool:
		return client.queue_skate_progress(data[Quest.KEY])

var skate
var park
func setup_skater():
	var profile:=AccountQuest.new()
	profile.client=session
	set_meta("willowbrook_profile",profile)
	skate=town.town_skating
	park=town.mainland.park
	check(park!=null and skate.park==park and not park.trails.is_empty(),"M5 terrain loaded")
	await frames(20)

func saved():
	var deadline:=Time.get_ticks_msec()+6000
	while not session._pending_skate.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(session._pending_skate.is_empty(),"Account save acknowledged")
	print("Saved ",Quest.state(town))

func permit_fixture():
	check(session.queue_skate_progress({"started":true,"parts":7,"board":"maple_starter","claimed":true,"lesson":true,"tricks":511,"certificate":true,"permit":true}),"Fixture queue")
	await saved()

func reconnect():
	var until:=Time.get_ticks_msec()+10000
	session._web.close(1012,"Local resume test")
	while session.admitted and Time.get_ticks_msec()<until:await process_frame
	check(not session.admitted,"Disconnect")
	while not session.admitted and Time.get_ticks_msec()<until:await process_frame
	check(session.admitted,"Recovered")
	await frames(8)

func pad(button: int):
	var e:=InputEventJoypadButton.new()
	e.device=3
	e.button_index=button
	e.pressed=true
	town._route_gamepad(e)
	e.pressed=false
	town._route_gamepad(e)

func key(code: Key):
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func start_at(at: Vector3, yaw:=0., speed:=-1.):
	if skate.riding:skate.dismount()
	body.position=at
	body.held.clear()
	body.touch_motion=Vector2.ZERO
	body.velocity=Vector3.ZERO
	town.restore_walking_camera(yaw)
	await frames(30)
	if speed>=0.:
		key(KEY_T)
		check(skate.riding,"Mount at "+str(body.position))
		skate.motion.speed=speed

func grind(edge: Node3D, local: bool):
	var a: Vector3=edge.get_node("GrindStart").global_position
	var b: Vector3=edge.get_node("GrindEnd").global_position
	var direction: Vector3=(b-a).slide(Vector3.UP).normalized()
	var at:=a-direction*(2.85 if local else 2.1)+direction.cross(Vector3.UP)*(0. if local else .2)
	await start_at(Vector3(at.x,.18,at.z),atan2(-direction.x,-direction.z),8. if local else 5.8)
	key(KEY_G)
	key(KEY_SPACE)
	var caught:=false
	for i in 144:
		await physics_frame
		if skate.motion.grind.rail==edge:
			if not caught:await shot("grind-"+str(edge.name))
			caught=true
		if caught and skate._notice.text.contains("Grind LANDED"):break
	print("Grind ",edge.name," caught ",caught," ",skate._notice.text," at ",body.position)
	check(caught and skate.riding and skate._notice.text.contains("Grind LANDED"),"Grind "+edge.name)
	skate.dismount()

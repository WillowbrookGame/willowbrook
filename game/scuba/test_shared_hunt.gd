extends SceneTree
## Shared Reef regression. Replay the public slot in a rotated Town frame.
## Never create a profile or award a local prize.
const Hunt := preload("res://game/scuba/shared_hunt.gd")

class Beach extends Node:
	signal gear_reward(stars: int,prize: int)
	var panel := CanvasLayer.new()
	var net = self
	var town = self
	var body := Node3D.new()
	var camera := Camera3D.new()
	var look_yaw := 0.
	var _gamepad := {"device":-1}
	var admitted := true
	var gear_log := 0
	var phase := "swim"
	var equipped := true
	var sent := []
	func _world_input_blocked() -> bool: return false
	func _pose() -> void: sent.append("pose")
	func _send_packet(packet: Dictionary) -> void: sent.append(packet)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var shore := Beach.new()
	root.add_child(shore)
	shore.add_child(shore.body)
	shore.add_child(shore.camera)
	shore.add_child(shore.panel)
	var region := Node3D.new()
	shore.add_child(region)
	region.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(140.)),Vector3(-48.5,-.16,287.23))
	var slot := {"id":"gear","start":20,"cycle":2,
		"gear":{"seed":100,"items":[11,12,10],"turn":-1,"found":0,"step":0,"drop":0}}
	for lap in 2:
		var hunt := Hunt.new()
		region.add_child(hunt)
		hunt.attach(shore)
		var here := Hunt.GAME.position_at(100,3.)+Vector3.BACK*3.
		shore.body.position=region.to_global(here)
		hunt.follow(.016,here,slot,23.)
		assert(hunt.active and hunt.meter.visible and hunt.found==lap)
		var gear := hunt.pieces[lap]
		assert(gear.global_position.distance_to(hunt.pockets.global_position)<1.)
		if lap==0:
			var key := InputEventKey.new()
			key.physical_keycode=KEY_Q if hunt.state.pattern[0]=="0" else KEY_E
			key.pressed=true
			assert(hunt.command(key))
			assert(shore.sent.size()==2 and shore.sent[0]=="pose")
			assert(shore.sent[1].type=="gearPlay" and shore.sent[1].cycle==2 and shore.gear_log==0)
			slot.gear.merge({"turn":0,"step":2,"drop":3100},true)
			hunt.follow(.016,here,slot,25.)
			assert(hunt.bubble.visible and gear.global_position.is_equal_approx(region.to_global(hunt.state.point)))
			assert(hunt.bubble.global_basis.z.dot(hunt.bubble.global_position.direction_to(shore.camera.position))<-.99)
			slot.gear.merge({"found":1,"step":0,"drop":0,"turn":-1},true)
			shore.gear_log=1<<11
		hunt.free()
		await process_frame
		assert(shore.panel.get_child_count()==0)
	shore.free()
	print("PASS Pockets in Town, timed paws, server-only submission, bubble orientation and restored item")
	quit()

extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const FILE := "user://park-mowing-test.cfg"
var errors := 0

class TestAccount extends Node:
	var finishes:=0
	func park_mowing_action(operation: String,request: String,_points: Array=[]) -> bool:
		if operation=="finish" and request=="test-shift": finishes+=1
		return true
	func park_mowing_available() -> bool:
		return true

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, note: String) -> void:
	if ok: return
	errors+=1
	push_error(note)

func frames(n := 8) -> void:
	for i in n: await physics_frame

func snap(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var file := "user://"+name+".png"
	ck(root.get_texture().get_image().save_png(file)==OK,"Could not capture Park screenshot")
	print("PARK_CAPTURE ",ProjectSettings.globalize_path(file))

func photo(world: Node3D,eye: Vector3,target: Vector3,filename: String,angle := 62.0) -> void:
	if DisplayServer.get_name()=="headless": return
	var camera := Camera3D.new()
	camera.fov=angle
	world.add_child(camera)
	camera.global_position=eye
	camera.look_at(target)
	camera.make_current()
	await snap(filename)
	world.camera.make_current()
	camera.queue_free()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Park-Mowing-test-"):
		quit(2)
		return
	for tier in 4:
		var rate:=PROFILE.new("")
		var rate_state:=rate.snapshot()
		rate_state.classes.park={"tier":tier,"paid":0}
		ck(rate.commit(rate_state),"Load Park tier fixture")
		ck(rate.work_reward("park")==[8,10,13,15][tier] and rate.job_guide("park").reward==[8,10,13,15][tier],"Preview mowing and guide preserve class bonuses")
		ck(rate.work_reward("bank")==3,"Park payout does not affect other jobs")
	var fixture:=PROFILE.new(FILE)
	var state:=fixture.snapshot()
	state.memberships=["park"]
	state.stars=8
	state.classes.park={"tier":1,"paid":0}
	state.work={"name":"park","step":0}
	state.work_completed={"park":44.0}
	if not fixture.commit(state):
		quit(2)
		return
	set_meta("willowbrook_save_override",FILE)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	ck(is_instance_valid(current_scene.mowing),"Normal Town includes the Park shift")
	set_meta("park_mowing_start_here",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	await frames(22)
	var world:=current_scene
	var job: Node3D=world.get("mowing")
	if not is_instance_valid(job):
		push_error("Could not start mowing preview")
		quit(1)
		return
	var turf := job._floor.material_override as ShaderMaterial
	var grass := job.get_node("ParkGrassTufts").material_override as ShaderMaterial
	ck(job.get_node("ParkGrassTufts").visibility_range_end == 30.0,"Grass retains its 30 m draw distance after startup")
	ck(turf.shader == grass.shader and turf != grass,"Turf and grass use separate settings on one shader")
	ck(grass.get_shader_parameter("tufts") == true and turf.get_shader_parameter("tufts") != true,"Only the grass blades shrink")
	ck(grass.get_shader_parameter("cut_mask") == job.terrain.mask and turf.get_shader_parameter("cut_mask") == job.terrain.mask,"Both surfaces follow the live mowing mask")
	ck(world.profile.snapshot().work.is_empty() and world.profile.snapshot().work_completed.park==44.0,"Legacy paid shift retired without resetting completion history")
	var starter: Dictionary=world.profile._offer("town",Vector3(11,.09,-24),true)
	ck(starter.get("kind")=="starter" and starter.get("name")=="park","Original Getting Started litter pickup intact")
	ck(world.profile._data.starterQuests.park.reward==1,"Getting Started cleanup still pays 1 Star")
	var green := world.get_node("TownLayout/TownScenery/VillageGreen") as Node3D
	ck(green.has_node("VillageGreenPavers") and not (green.get_node("MeshInstance3D2") as Node3D).visible,"Blender pavers replace the original visual only")
	ck(green.has_node("VillageGreenFountain/Art/CarvedWillowFountain") and green.has_node("VillageGreenFountain/SolidBody"),"Fountain keeps the original collision")
	for name in ["Bench_10_28","Bench_22_28","Bench_10_20","Bench_22_20"]:
		ck(green.has_node(name+"/Art/OakAndIronBench") and green.has_node(name+"/SolidBody"),"Four bench replacements retain collision")
		var bed := green.get_node(name+"/Art/BenchFlowerBed") as Node3D
		ck(job.terrain.quadrant(Vector2(bed.global_position.x,bed.global_position.z))<0,"Flowers stay inside the existing bench buffer")
	for spec in [["Tree_38",Vector3(13,0,-29.2)],["Tree_40",Vector3(25,0,-27)],["ParkBenchTree",Vector3(27.4,0,-20.4)]]:
		var tree := green.get_parent().get_node("Trees/"+spec[0]) as Node3D
		ck(tree.position.is_equal_approx(spec[1]) and tree.has_node("VillageGreenTree") and tree.has_node("SolidBody"),"New canopy uses the original trunk location and collision")
	var legacy := preload("res://game/town_assets/kenney-nature/flower_redA.glb")
	var old_flower := legacy.instantiate() as Node3D
	var nearby_flower := legacy.instantiate() as Node3D
	var scenery := green.get_parent() as Node3D
	scenery.add_child(old_flower)
	scenery.add_child(nearby_flower)
	old_flower.global_position = Vector3(8,.1,-28)
	nearby_flower.global_position = Vector3(-23,.1,48)
	preload("res://game/park/green_art/green_art.gd")._remove_legacy_flowers(green)
	ck(old_flower.is_queued_for_deletion() and not nearby_flower.is_queued_for_deletion(),"Remove legacy flowers only inside the park")
	nearby_flower.queue_free()
	await photo(world,Vector3(21.9,7.8,-13.4),Vector3(16.7,1.9,-24.4),"park-green-overhaul",59.0)
	await photo(world,Vector3(24.2,1.85,-17.8),Vector3(21.5,.45,-19.8),"park-bench-flowers",48.0)
	ck(job.terrain.lawn==Rect2(6,-30,20,12) and job.terrain.paths.size()==2,"Actual Village Green mesh bounds and cross paths")
	for amount: int in job.terrain.denominators: ck(amount>350,"Four substantial lawns")
	ck(job.prompt()=="Take the mower","Bay reachable")
	world._interact()
	ck(job.pushing and is_equal_approx(world.player.world_walk_scale,.54) and job.wheels.size()==4,"Mower engaged, slower walk, four wheels")
	var controls := world.player as CharacterBody3D
	controls.touch_motion=Vector2(-.95,-.31)
	await frames(63)
	controls.touch_motion=Vector2.ZERO
	await frames()
	print("PARK_REAL_MOTION ",controls.position," cells=",job.terrain.cut," floor=",controls.is_on_floor())
	ck(job.pushing and job.terrain.cut[2]>4,"Live avatar movement cuts the southwest lawn")
	ck(job.terrain.cut[0]+job.terrain.cut[1]+job.terrain.cut[3]==0,"Motion does not cut lawns far away")
	controls.touch_motion=Vector2(0,-.75)
	await frames(38)
	controls.touch_motion=Vector2.ZERO
	await frames(6)
	var subject:=controls.position
	ck(subject.z < -19 and absf(subject.y-job.mower_base)<.025,"Walk from the curb onto the lawn at grass height")
	var handle: Vector3=job.mower.to_global(Vector3(0,.58,.8))-subject
	ck(handle.y<.70 and handle.z<-.30,"Grip stays in front of the walker below shoulder height")
	job._paid_return()
	ck(world.profile.get_stars()==8 and job.pushing,"Partial coverage pays nothing")
	await photo(world,subject+Vector3(2.65,2.23,2.40),subject+Vector3(0,.60,-.62),"park-mowing-hands-on",58.0)
	job._put_away.pressed.emit()
	ck(not job.pushing and job.mower.global_position.is_equal_approx(job.BAY) and job.terrain.cut==[0,0,0,0],"Abandon safely parks mower with no pay")
	ck(job._receipt.visible and job._earned.text=="You earned 0 Stars!" and job.grip==null,"Early return explains the unpaid shift and releases the handles")
	controls.position=Vector3(16,.4,-20)
	await frames(24)
	ck(controls.is_on_floor() and absf(controls.position.y-.125)<.025,"Shoes meet the pavers without the mower")
	controls.position=job.START
	await frames(24)
	world._interact()
	ck(job.pushing and not job._receipt.visible,"Restart clears the last receipt")
	controls.gamepad_motion=Vector2(-.95,-.31)
	await frames(63)
	controls.gamepad_motion=Vector2.ZERO
	ck(job.terrain.cut[2]>4,"Normal controller movement drives the mower")
	controls.position=Vector3(1,.05,-16)
	await frames()
	ck(not job.pushing and job.terrain.cut==[0,0,0,0],"Leaving the park returns mower at no charge")
	ck(job._receipt.visible and job._earned.text=="You earned 0 Stars!","Walking away early explains the unpaid shift")
	controls.position=job.START
	await frames(24)
	world._interact()
	ck(job.pushing,"Can restart after walking away")
	# Feed small continuous cutter sweeps over each lawn, never writing coverage directly.
	var g=job.terrain
	var rules = preload("res://game/park/mow_rules.json").data
	ck(rules.cell==g.UNIT and rules.edge==g.EDGE and rules.target==g.TARGET and rules.deck==job.DECK_RADIUS and rules.bay==[job.BAY.x, snappedf(job.BAY.z,.01)] and rules.bayRadius==job.BAY_RADIUS,"Client and account server use the same mowing rules")
	ck(g.denominators==rules.denominators.map(func(n): return int(n)),"Server coverage grid matches the authored Town geometry")
	for entry in [["paths",g.paths],["obstructions",g.obstructions]]:
		ck(entry[1].size()==rules[entry[0]].size(),"Server layout includes every path and obstacle")
		for i in mini(entry[1].size(),rules[entry[0]].size()):
			var r: Rect2=entry[1][i]
			var a: Array=rules[entry[0]][i]
			ck(r.is_equal_approx(Rect2(a[0],a[1],a[2],a[3])),"Server layout matches the Town bounds")
	sweep_lawns(job)
	await frames(2)
	ck(job.terrain.ready() and job._completed,"All four checked after reaching individual coverage targets")
	ck(job.terrain.cut[0]>0 and job.terrain.cut[1]>0 and job.terrain.cut[2]>0 and job.terrain.cut[3]>0,"Four independent counters")
	ck(world.profile.get_stars()==8,"No reward before mower return")
	for pos in [Vector2(16,-27),Vector2(10,-24),Vector2(16,-24),Vector2(23,-24)]:
		var uv: Vector2=(pos-g.lawn.position)/g.lawn.size
		ck(g.map.get_pixel(int(uv.x*g.sized.x),int(uv.y*g.sized.y)).r==0,"Existing park paths not cut")
	await photo(world,Vector3(16,17.5,-13),Vector3(16,0,-24),"park-mowing-four-lawns",68.0)
	job._put_away.pressed.emit()
	job._paid_return()
	ck(not job.pushing and is_equal_approx(controls.world_walk_scale,1.0),"Return restores normal walking")
	ck(world.profile.get_stars()==18 and PROFILE.new(FILE).get_stars()==18,"One durable class-rate payout")
	ck(job._receipt.visible and job._earned.text=="You earned 10 Stars!" and not job._panel.visible,"Show the saved class payout instead of the checklist")
	await snap("park-mowing-receipt")
	job.tick(5.1)
	ck(not job._receipt.visible,"Payout popup dismisses automatically")
	world._interact()
	sweep_lawns(job)
	await frames(2)
	controls.position=Vector3(1,.05,-16)
	await frames()
	ck(not job.pushing and job._receipt.visible and job._earned.text=="You earned 10 Stars!","Completed walk-away shows the class payout")
	ck(PROFILE.new(FILE).get_stars()==28 and controls.world_walk_scale==1.0,"Walk-away saves exactly once and restores walking")
	controls.position=job.START
	await frames(24)
	job._take()
	sweep_lawns(job)
	await frames(2)
	var account:=TestAccount.new()
	job._account=account
	job._request="test-shift"
	controls.position=Vector3(1,.05,-16)
	await frames()
	ck(account.finishes==1 and not job.pushing and not job._receipt.visible,"Auto-return parks immediately and waits for the server")
	job._reply({"operation":"finish","request":"test-shift","ok":false,"retry":true})
	job._pending_until=1
	job.tick(.1)
	ck(account.finishes==2 and not job._receipt.visible,"Retry the same shift without claiming an award")
	var reply:={"operation":"finish","request":"test-shift","ok":true,"earned":13}
	job._reply(reply)
	ck(job._receipt.visible and job._earned.text=="You earned 13 Stars!","Online receipt uses the server award")
	job.tick(5.1)
	job._reply(reply)
	ck(not job._receipt.visible,"Repeated server reply cannot replay the popup")
	job._account=null
	account.free()
	if errors==0: print("PASS Park: native Town, existing four lawns, moving mower, untouched starter/path, abandon, four-zone completion, and durable class payout.")
	quit(1 if errors else 0)

# Reuse the real mower, coverage thresholds and return action in progression tests.
static func complete_shift(town: Node3D) -> bool:
	var job: Node3D = town.mowing
	town.player.position = job.START
	for i in 16: await town.get_tree().physics_frame
	if town._interaction_text() != "Take the mower": return false
	town._interact()
	if not job.pushing: return false
	sweep_lawns(job)
	for i in 2: await town.get_tree().physics_frame
	if not job.terrain.ready() or town._interaction_text() != "Return mower": return false
	town._interact()
	return not job.pushing


static func sweep_lawns(job: Node3D) -> void:
	for z: float in [-29.25,-28.75,-28.25,-27.75,-27.25,-26.75,-26.25,-25.83,-22.13,-21.65,-21.15,-20.65,-20.15,-19.65,-19.15,-18.65]:
		for side in [0,1]:
			var start:=6.25 if side==0 else 17.68
			for i in 32:
				var point:=Vector2(start+float(i)*.25,z)
				job._sweep(point-Vector2(.20,0),point)

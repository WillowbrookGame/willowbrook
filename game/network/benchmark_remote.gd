extends SceneTree
## Run with Godot --headless --path . --script res://game/network/benchmark_remote.gd
## Simulate eleven moving remote companions. Keep every position update.
## Only the manual animation and companion steps change in the trial.
const DT := 1.0/60.0
const PETS := preload("res://game/pets/actors.gd")
var rays := 0
class CountingPet extends PETS:
	var calls := 0
	func _floor(at: Vector3) -> Variant:
		calls+=1
		return super._floor(at)

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	await physics_frame
	var session:=root.get_node("WillowbrookSession")
	session.set_process(false)
	var camera:=Camera3D.new()
	current_scene.add_child(camera)
	camera.position=Vector3(0,3,0)
	var ends: Dictionary={}
	for trial in [false,true]:
		session.rows.clear()
		session._draw_ghosts(DT)
		await physics_frame
		for id in range(1,12):
			session.rows[id]={"position":Vector3((id%4)-1.5,0,-2 if id<4 else (-13 if id<8 else 13)),
				"yaw":0.0,"moving":true,"grounded":true,"alias":"QA"+str(id),"companionSpecies":"dog"}
		session._draw_ghosts(DT)
		for view: Dictionary in session._ghosts.values():
			view.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			view.companion.free()
			var pet:=CountingPet.new()
			view.node.add_child(pet)
			pet.configure(view.node,0)
			pet.synchronize({"owned":[{"id":"other","species":"dog"}],"activeId":"other"})
			pet.set_physics_process(false)
			view.companion=pet
		var draw:=0
		var anim:=0
		var follow:=0
		var skipped:=0
		var returns:=0
		var visible:=0
		var peak:=0
		for frame in 240:
			camera.rotation.y=PI if frame>=120 else 0.
			for id: int in session.rows: session.rows[id].position.x=(id%4)-1.5+1.5*sin(frame*.04)
			var start:=Time.get_ticks_usec()
			session._draw_ghosts(DT)
			draw+=Time.get_ticks_usec()-start
			for id: int in session._ghosts:
				var view: Dictionary=session._ghosts[id]
				var pet: CountingPet=view.companion
				var point: Vector3=view.node.global_position
				var key:=frame*12+id
				if trial: assert(ends[key].is_equal_approx(point))
				else: ends[key]=point
				if trial and camera.position.distance_to(point)>10.0 and camera.is_position_behind(point):
					pet._outside.hide()
					skipped+=1
					continue
				var t:=Time.get_ticks_usec()
				view.animation.advance(DT)
				anim+=Time.get_ticks_usec()-t
				t=Time.get_ticks_usec()
				pet._physics_process(DT)
				follow+=Time.get_ticks_usec()-t
				if frame==120 and id>=8:
					returns+=1
					if pet._outside.visible:visible+=1
			peak=maxi(peak,Time.get_ticks_usec()-start)
		rays=0
		for view: Dictionary in session._ghosts.values(): rays+=view.companion.calls
		print("trial=",trial," ghost/anim/pet us per step=",Vector3(draw,anim,follow)/240.0,
			" floor rays=",rays," skipped=",skipped," visible at turn=",visible,"/",returns," peak us=",peak)
	quit()

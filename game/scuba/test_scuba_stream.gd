extends SceneTree
## Real reef plus a synthetic faraway sector. No profile other than the test
## diver's can be written. Run with --fixed-fps 60.
const PROFILE:=preload("res://game/progression/profile.gd")
const STREAM:=preload("res://game/scuba/reef_stream.gd")
var save:="user://stream-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var failures:=0
var reef: Node3D
var stream: STREAM

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,detail: String) -> void:
	if ok: return
	push_error(detail)
	failures+=1

func frames(n: int) -> void:
	for i in n: await physics_frame

func jump(to: Vector3,n:=40) -> void:
	reef.diver.position=to
	reef.diver.velocity=Vector3.ZERO
	await frames(n)

func sample(title: String) -> void:
	print(title," ",stream.stats(),"   nodes ",get_node_count())
	for id: String in stream._sectors:
		var sector:=stream._sectors[id]
		check(not sector.failed,id+" failed to load")
		if sector.active and sector.root!=null:
			check(sector.root.is_inside_tree(),id+" missing root")

func dummy(_asset: Resource) -> Node3D:
	var node:=Node3D.new()
	root.add_child(node)
	return node

func check_edges() -> void:
	var s:=STREAM.new()
	var center:=Vector3(-4800,-3,2600)
	s.add("far",Rect2(-4800,2600,5,5),dummy,"",s.LIFE)
	s.update(Vector3.ZERO)
	check(s.stats().loaded==0,"Remote block stays cold")
	s.update(center)
	for i in 10:
		s.update(center+Vector3.LEFT*(43 if i%2 else 46))
	check(s.loads==1 and s.drops==0,"Turns on the entry boundary do not churn")
	s.update(center+Vector3.LEFT*69)
	check(s.drops==1,"Past the release radius")
	s.update(center)
	s.update(Vector3.ZERO)
	check(s.loads==2 and s.drops==2,"A jump skips the intervening cells")
	s.close()

func run() -> void:
	check_edges()
	set_meta("willowbrook_profile",PROFILE.new(save))
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	stream=reef.art.stream
	var cave: Node3D=reef.caverns
	var cargo: Node=reef.cargo
	await frames(65)
	sample("Boat")
	check(stream.active("Fish/Clownfish") and stream.active("reef-kingdom.glb"),"Nearby school and rocks")
	check(not stream.active("Fish/ValleyBlue") and not stream.active("Hall0"),"Outer areas asleep")
	var fish: WeakRef=weakref(reef.art._fish[0].node)
	var plant: WeakRef=weakref(stream._sectors["reef-kingdom-gardens.glb"].asset)
	var house: WeakRef=weakref(stream._sectors["reef-kingdom.glb"].root)
	var mirror:=Vector3(-21,-25,-90.2)
	await jump(mirror,2)
	check(cave.can_turn() and cave.halls[0].gate.collision_layer==1,"Jump loads a closed gate immediately")
	cave.turn(1)
	await frames(40)
	check(cave.record==1 and cave.halls[0].angles[0]==2,"Unfinished position")
	check(plant.get_ref()==null and fish.get_ref()==null,"Garden and fish really released")
	check(house.get_ref()!=null,"Rock retained inside the wider release radius")
	var room: WeakRef=weakref(cave.halls[0])
	var kit: WeakRef=weakref(cave.halls[0].kit)
	sample("Cave")
	var remote:=Vector3(104,-7,-91)
	await jump(remote,60)
	sample("Canyon")
	check(house.get_ref()==null,"Distant collision released")
	check(room.get_ref()==null and kit.get_ref()==null and cave.panel.hall==null,"No retained puzzle geometry")
	check(stream.active("canyon-cliffs-5.res") and stream.active("canyon-garden.res"),"Canyon rocks and kelp")
	check(not stream.active("reef-kingdom.glb") and reef.art._swimming.size()<10,"West shelf and schools retired")
	await jump(mirror,12)
	check(cave.record==1 and cave.halls[0].angles[0]==2,"Rebuilt mirror keeps angle")
	for n in 4:
		cave.turn(-1)
		await frames(16)
	check(cave.stage==1 and PROFILE.new(save).snapshot().stars==4,"Gate opens once")
	for i in 2:
		await jump(remote)
		await jump(mirror)
		check(cave.stage==1 and cave.halls[0].gate.collision_layer==0 and PROFILE.new(save).snapshot().stars==4,"Gate persists without a duplicate award")
		check(reef.cargo==cargo and cargo.is_inside_tree(),"Cargo controller persists")
	# Cross a cell boundary at boost speed. Near actors and terrain must be
	# ready without teleporting into their emergency load range.
	await jump(Vector3(-11,-5,13))
	for i in 330:
		var t:=float(i)/329
		reef.diver.position=Vector3(-11,-5,13).lerp(Vector3(80,-5,-12),t)
		reef.diver.velocity=Vector3.ZERO
		await physics_frame
		if t>.66: check(stream.active("Fish/ValleySchool") and stream.active("reef-bay-5.glb"),"Fast approach")
	check(not stream.active("Fish/Clownfish") and reef.art._fish[0].node==null,"Shallows went to sleep")
	await jump(reef.spawn_position,65)
	check(reef.art._fish[0].node!=null and stream.active("reef-kingdom.glb"),"School and collision return")
	sample("Return")
	var count:=get_node_count()
	var loaded:=stream.loads
	await frames(40)
	check(get_node_count()==count and stream.loads==loaded,"Stable at rest")
	unload_current_scene()
	await frames(14)
	check(stream.stats().total==0 and stream.stats().loading==0,"Clean shutdown")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS streaming, release, fast travel, re-entry and permanent unlocks")
	quit(failures)

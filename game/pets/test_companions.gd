extends SceneTree
const PETS := preload("res://game/pets/catalog.gd")
const ACTORS := preload("res://game/pets/actors.gd")
const PROFILE := preload("res://game/progression/profile.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func frames(count: int) -> void:
	for i in count: await physics_frame

func run() -> void:
	check(PETS.SPECIES.size()==23 and PETS.make("fish")==null,"Only land and flying companions")
	var owned := []
	for kind: String in PETS.SPECIES:
		owned.append({"id":kind, "species":kind})
		var model := PETS.make(kind)
		root.add_child(model)
		var rigs := model.find_children("*","Skeleton3D",true,false)
		check(rigs.size()==1 and rigs[0].get_bone_count()>=7,kind+" joint hierarchy")
		var meshes := model.find_children("*","MeshInstance3D",true,false)
		check(meshes.size()==1 and meshes[0].skin!=null and meshes[0].mesh.get_surface_count()==1,kind+" skinned mesh")
		var animation: AnimationPlayer = model.get_node("AnimationPlayer")
		for pace: float in [1.1,6.0,0.0]:
			PETS.animate(model,pace)
			var clip := "idle" if pace==0 else ("walk" if pace<2 else "run")
			check(animation.current_animation==clip and animation.get_animation(clip).loop_mode==Animation.LOOP_LINEAR,kind+" "+clip)
			animation.advance(.2)
		model.free()
	check_save()
	await check_route(owned)
	await check_town(owned)
	unload_current_scene()
	if not failed: print("PASS all pet rigs, gaits, old saves, remote corners, narrow passages, selection, sprint and rest")
	quit(1 if failed else 0)

func check_save() -> void:
	var cfg := ConfigFile.new()
	var path := "user://pet-retirement-%d.cfg" % Time.get_ticks_usec()
	var old := {"stars":91,"fish":["goldfish"],"pet":{"kind":"fish"},
		"pets":{"activeId":"retired","owned":[{"id":"retired","species":"fish"},{"id":"keep","species":"fox"}]}}
	cfg.set_value("profile","version",PROFILE.PROFILE_VERSION)
	cfg.set_value("profile","data",old)
	check(cfg.save(path)==OK,"Create legacy fixture")
	var profile := PROFILE.new(path)
	var data := profile.snapshot()
	check(data.stars==91 and data.fish==["goldfish"] and data.pet.is_empty(),"Preserve wallet and fishing")
	check(data.get("pets")=={"activeId":null,"owned":[{"id":"keep","species":"fox"}]},"Remove retired active pet only")
	check(not profile.commit(old),"Reject new fish ownership")
	for kind: String in PETS.SPECIES:
		var legacy := PETS.state({"pet":{"kind":kind}})
		check(legacy.owned==[{"id":"legacy-pet","species":kind}],kind+" single-pet legacy mapping")
		old.pets.owned.append({"id":"old-"+kind,"species":kind})
	old.pets.activeId = "old-fox"
	cfg.set_value("profile","data",old)
	check(cfg.save(path)==OK,"Write a mixed collection with two foxes")
	profile = PROFILE.new(path)
	var expected: Dictionary = old.pets.duplicate(true)
	expected.owned.pop_front()
	check(profile.snapshot().pets==expected and profile.change_stars(1),"Retain every ID and duplicate")
	check(PROFILE.new(path).snapshot().pets==expected,"Retain selected fox across save and reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".bak"))

func box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = size
	body.add_child(collision)
	current_scene.add_child(body)
	body.position = at

func check_route(owned: Array) -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	box(Vector3(0,-.5,0),Vector3(70,1,70))
	box(Vector3(1.5,1,0),Vector3(3,2,6))
	var remote := Node3D.new()
	world.add_child(remote)
	remote.position = Vector3(-.6,0,6)
	var actors := ACTORS.new()
	remote.add_child(actors)
	actors.configure(remote,0)
	actors.synchronize({"owned":owned,"activeId":"fox"})
	await frames(4)
	var pet := actors._outside
	var first := pet.global_position
	remote.rotation.y = PI
	await frames(16)
	check(first.distance_to(pet.global_position)<.05,"Turning the remote parent cannot drag a stationary pet")
	var last := pet.global_position
	var max_step := 0.0
	var clipped := false
	for goal in [Vector3(-.6,0,-3.7),Vector3(6,0,-3.7),Vector3(6,0,4)]:
		while remote.position.distance_to(goal)>.001:
			remote.position = remote.position.move_toward(goal,.105)
			await physics_frame
			var here := pet.global_position
			max_step = maxf(max_step,here.distance_to(last))
			if here.x>-.26 and here.x<3.26 and absf(here.z)<3.26: clipped=true
			last = here
	await frames(90)
	check(not clipped and max_step<.25,"Follow around a wall without clipping or warping (max step %f)" % max_step)
	check(pet.global_position.distance_to(remote.position)<1.7,"Catch up after a blind corner")
	remote.position = Vector3(-14,0,0)
	await frames(3)
	check(pet.visible and pet.global_position.distance_to(remote.position)<1.7,"Recover after a true teleport")
	# The normal shoulder slot is outside this 1.2 m passage.
	for side in [-1,1]:
		box(Vector3(-14+side*1.1,1,-7),Vector3(1,2,8))
	await frames(3)
	last = pet.global_position
	max_step = 0.0
	clipped = false
	var entered := false
	for i in 160:
		remote.position.z -= .09
		await physics_frame
		var here := pet.global_position
		max_step = maxf(max_step,here.distance_to(last))
		if here.z < -3.1 and here.z > -10.9:
			entered = true
			if absf(here.x+14)>.30: clipped = true
		last = here
	await frames(90)
	check(entered and not clipped and max_step<.25,"Tuck behind in a narrow passage without clipping or warping")
	check(pet.global_position.x>-13.2 and pet.global_position.distance_to(remote.position)<1.7,"Return to the player's side after the passage")
	current_scene = null
	world.free()

func check_town(owned: Array) -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	# Start on the straight stretch before the musical sidewalk.
	town.player.position = Vector3(0,.04,12)
	var data: Dictionary = town.profile_snapshot()
	data.pets = {"owned":owned,"activeId":null}
	town.profile_commit(data)
	var group: ACTORS = town.outdoor_pets
	await frames(3)
	check(group.get_child_count()==0,"No unselected companions outside")
	for row: Dictionary in owned:
		data.pets.activeId = row.id
		town.profile_commit(data)
		await frames(3)
		check(group.following() and group._outside_kind==row.species and group.get_child_count()==1,row.species+" switches cleanly")
	data.pets.activeId = "dog"
	town.profile_commit(data)
	await frames(4)
	var pet := group._outside
	var animation: AnimationPlayer = pet.get_node("AnimationPlayer")
	town.player.held["up"]=true
	await frames(75)
	check(animation.current_animation=="run" and pet.global_position.distance_to(town.player.position)<2,"Running pet keeps pace")
	check(town.camera.is_position_in_frustum(pet.global_position+Vector3.UP*.24),"Visible in the Town camera")
	town.player.held.clear()
	await frames(90)
	var stop := pet.global_position
	var to_player: Vector3 = town.player.position-stop
	check(animation.current_animation=="idle" and to_player.length()>.85 and to_player.length()<1.65,"Relax near the player")
	check(pet.global_basis.z.normalized().dot(to_player.normalized())>.94,"Look at the player when resting")
	town.player.rotation.y += PI
	await frames(30)
	check(stop.distance_to(pet.global_position)<.01,"No circling or idle jitter")
	data.pets.activeId=null
	town.profile_commit(data)
	await frames(3)
	check(group.get_child_count()==0,"Leaving pets home removes outdoor actor")

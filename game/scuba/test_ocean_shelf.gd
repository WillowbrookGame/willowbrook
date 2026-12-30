extends SceneTree
## Headless, --fixed-fps 60. No host or family profile.
const SHELF := preload("res://game/scuba/ocean_shelf.gd")
const PROFILE := preload("res://game/progression/profile.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		errors+=1
		push_error(reason)

func run() -> void:
	var save := "user://shelf-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	set_meta("willowbrook_profile",PROFILE.new(save))
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	var r := current_scene
	var art: Node3D=r.art
	var stream: RefCounted=art.stream
	var d: CharacterBody3D=r.diver
	r.set_physics_process(false)
	var cache := {}
	art.shelf=SHELF.new()
	art.shelf.mount(art,cache)
	var faces: PackedVector3Array=cache.sand.get_faces()
	var worst := 0.
	for i in range(0,faces.size(),3):
		var p := (faces[i]+faces[i+1]+faces[i+2])/3.
		check(p.x<SHELF.JOIN,"Sand beneath Reef")
		worst=maxf(worst,absf(p.y+.055-art.floor_at(p)))
	check(worst<.0001,"Floor interpolation")
	for z in range(28,73):
		var seam := Vector3(-64,-3,z)
		check(absf(art.floor_at(seam)-art.floor_at(seam+Vector3.LEFT*.001))<.001,"Seam")
	var cave := Vector3(-108,-20,-120)
	check(SHELF.limit(cave,cave)==cave,"City access")
	check(art.floor_at(cave)<-29,"Old floor")
	check(SHELF.BOUNDS.limit(Vector3(-58,-3,33),Vector3(-59,-3,33)).x==-58,"Preview leaked")
	# Start on the gap between two towers. Withhold all optional
	# stream work, then leave the target tile in the failed-load state.
	r._yaw=0
	d.position=Vector3(-50,-3,32.75)
	d.velocity=Vector3.ZERO
	stream.update(d.position,true)
	# Simulate late geometry by evicting the optional layers before motion.
	for sector in stream._resident.values():
		if sector.id.begins_with("Shelf"): stream._drop(sector)
	await physics_frame
	for i in 290:
		await physics_frame
		r._swim(Vector2.LEFT,0,1./60)
	check(d.position.x< -73 and absf(d.position.y+3)<.1,"Swim below crest height")
	print("Delayed detail at ",d.position)
	var id := "Shelf/-88/10"
	stream._sectors[id].failed=true
	stream.update(d.position,true)
	for i in 155:
		await physics_frame
		r._swim(Vector2.ZERO,-1,1./60)
	check(not stream.active(id) and art.get_node("OceanShelf").visible,"Failed sector fallback")
	check(absf(d.position.y-art.floor_at(d.position)-.9)<.001,"Safe landing")
	check(r.swim_controls_active(),"Missing swim controls")
	print("Failed detail at ",d.position," floor ",art.floor_at(d.position))
	# Confirm recovery and residency on a turn and a return to the ladder.
	stream._sectors[id].failed=false
	stream.update(d.position,true)
	check(stream.active(id),"Retry")
	var start: Node3D=stream._sectors[id].root
	stream.update(d.position+Vector3.LEFT*20,true)
	check(stream._sectors[id].root==start,"Churn on reverse")
	stream.update(Vector3(-5,-2,22),true)
	await process_frame
	await process_frame
	check(not stream.active(id) and not is_instance_valid(start),"Detail held on deck approach")
	r.get_viewport().size=Vector2i(720,1152)
	await process_frame
	check(r._laid_out==r.get_viewport().get_visible_rect().size,"Portrait layout")
	print("Triangles ",faces.size()/3," max error (m) ",worst)
	r._bubbles.stop()
	r._waves.stop()
	unload_current_scene()
	# Fixed-rate tests otherwise exit before the mixer releases the MP3.
	for i in 32:
		OS.delay_msec(12)
		await process_frame
	check(stream.stats().total==0 and stream.stats().loading==0,"Sector shutdown")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not errors: print("PASS seam, old bounds, city, delayed crossing, failed detail, bottom, retry, unload and portrait HUD")
	quit(errors)

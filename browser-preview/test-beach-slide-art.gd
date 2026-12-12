extends SceneTree
## Geometry and playable route regression for the actual Island scene.
const BEACH = preload("res://game/beach_layout.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	set_meta("fishing_save_override","user://beach-slide-test-%s.cfg" % Time.get_ticks_usec())
	change_scene_to_file("res://game/beach.tscn")
	await scene_changed
	var beach := current_scene
	var slide := beach.get_node("BeachLayout").find_child("BeachSlide",true,false) as Node3D
	var art := slide.get_node("IslandSlideArt") as Node3D
	var meshes := {}
	for part: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		var world_faces := part.mesh.get_faces()
		for i in world_faces.size():
			world_faces[i] = part.to_global(world_faces[i])
		meshes[String(part.name)] = world_faces
	_check(meshes.has("ChuteSurface") and meshes.has("LookoutCanopy") and not meshes.has("ShackRoof") and not meshes.has("ShackTimber"),"Actual Beach instantiates the freestanding chute and canopy, with no shack")
	if not meshes.has("ChuteSurface"):
		quit(1)
		return
	var blocker: CollisionShape3D = slide.get_node("SolidBody/BoxCollision")
	_check(blocker.shape.size.is_equal_approx(Vector3(2.6,3.2,2.85)) and blocker.global_position.is_equal_approx(Vector3(-46.05,1.6,6.25)),"Collision only covers the slide tower")
	await physics_frame
	var space:=slide.get_world_3d().direct_space_state
	for z in [6.0,8.5,11.1]:
		var walk:=PhysicsRayQueryParameters3D.create(Vector3(-43.9,.7,z),Vector3(-39.5,.7,z))
		_check(space.intersect_ray(walk).is_empty(),"The removed shack leaves open walking space at z %.1f" % z)
	var rider_x: float = BEACH.SLIDE_ENTRY.x
	for n in range(81):
		var t: float = lerpf(BEACH.SLIDE_CREST_TIME,BEACH.SLIDE_GLIDE_END,n/80.0)
		var rider: Vector3 = BEACH.slide_pose(t)
		for offset: float in [-.28,0.0,.28]:
			var at := rider+Vector3(offset,0,0)
			_check(_hits(meshes.ChuteSurface,at+Vector3.UP*.016,at+Vector3.DOWN*.016),"Chute supports actual seated path at %.3fs x=%.2f" % [t,offset])
			_check(not _hits(meshes.ChuteUnderframe,at+Vector3.UP*.016,at+Vector3.UP*.63),"Underframe does not stick through the chute")
	for n in range(91):
		var t: float = BEACH.SLIDE_SECONDS*n/90.0
		var rider: Vector3 = BEACH.slide_pose(t)
		var seated: bool = BEACH.slide_is_seated(t)
		for part: String in ["ChuteSurface","TowerFrame","LookoutCanopy","SurfDecor"]:
			for offset: float in [-.53,0.0,.53]:
				var at := rider+Vector3(offset,0,0)
				_check(not _hits(meshes.get(part,PackedVector3Array()),at+Vector3.UP*.45,at+Vector3.UP*(1.23 if seated else 1.66)),"%s stays out of body/head sweep at %.3fs" % [part,t])
	_check(not BEACH.is_water(BEACH.slide_pose(BEACH.SLIDE_SECONDS)),"Slide finishes on dry ground")
	var player: CharacterBody3D = beach.player
	var entry_marker: MeshInstance3D = slide.get_node("SlideEntryMarker")
	_check(absf(entry_marker.global_position.x-rider_x)<.001 and absf(entry_marker.global_position.z-BEACH.SLIDE_ENTRY.z)<.001,"Original marked entry remains within reach")
	player.position = BEACH.SLIDE_ENTRY+Vector3.UP*.04
	await physics_frame
	_check(beach._interaction_text().contains("slide"),"Actual Beach exposes slide boarding through the normal interaction")
	beach._interact()
	_check(beach.beach_activities.is_sliding() and not player.is_physics_processing(),"Boarding disables the on-foot player while riding")
	for i in range(21): await physics_frame
	_check(beach.arena_animation.current_animation=="walk","Walk animation plays during the ladder approach")
	beach.beach_activities.tick_slide(player,beach.arena_avatar,beach.fishing_ui,2.60-beach.beach_activities.slide_time)
	for i in range(4): await physics_frame
	_check(beach.arena_animation.current_animation=="sit" and player.position.is_equal_approx(BEACH.slide_pose(beach.beach_activities.slide_time)),"Real rider uses the unchanged seated chute path and animation")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		var camera := Camera3D.new()
		beach.add_child(camera)
		camera.position=Vector3(-58.5,10.15,23.0)
		camera.look_at(Vector3(-42.8,2.0,8.0))
		camera.fov=53.0
		camera.make_current()
		beach.get_node("WorldHUD").hide()
		for i in 3: await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("user://willowbrook-beach-slide.png")==OK,"Capture in-game slide")
		print("BEACH_SLIDE_CAPTURE ",ProjectSettings.globalize_path("user://willowbrook-beach-slide.png"))
	beach.beach_activities.tick_slide(player,beach.arena_avatar,beach.fishing_ui,3.0)
	_check(not beach.beach_activities.is_sliding() and player.is_physics_processing() and player.position.is_equal_approx(BEACH.slide_pose(BEACH.SLIDE_SECONDS)),"Slide releases on foot at original sand exit")
	for i in range(5): await physics_frame
	_check(player.position.is_finite() and absf(player.position.z-14.35)<.20 and not beach.beach_activities.is_sliding(),"Solid sand holds the player after dismount")
	print("Beach slide art and ride checks: ",failures," failures")
	quit(failures)

func _hits(faces: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
	for i in range(0,faces.size(),3):
		if Geometry3D.segment_intersects_triangle(from,to,faces[i],faces[i+1],faces[i+2]) != null:
			return true
	return false

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

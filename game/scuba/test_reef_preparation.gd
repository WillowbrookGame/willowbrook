extends SceneTree
## Exercise the private platform world without a network or the live profile.
const JOB := preload("res://game/scuba/reef_preparation.gd")
const PROFILE := preload("res://game/progression/profile.gd")
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if value: return
	failures+=1
	push_error(label)

func run() -> void:
	var path:="user://reef-prep-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	set_meta("willowbrook_profile",PROFILE.new(path))
	set_meta("willowbrook_save_override",path)
	set_meta("fishing_save_override","")
	var broken:=JOB.new()
	broken.prefetch_only=false
	broken._pending.push_front("res://game/scuba/missing-test-part.glb")
	broken.advance(root,"male-a")
	check(broken.failed and not broken.check_entry() and not broken.view,"Failed request stays closed")
	for stop in ["_build_rescue","_build_garden","sort materials","ready"]:
		var job:=JOB.new()
		for i in 30:
			job.advance(root,"male-a")
		check(not job.view and not job.ready and not job.failed,"Deck files alone cannot start the Reef")
		job.prefetch_only=false
		for i in 500:
			if job.failed or job.task==stop: break
			check(not job.check_entry(),"Early entry accepted")
			job.advance(root,"male-a")
			await process_frame
		check(not job.failed and job.task==stop,"Preparation stopped before "+stop)
		if job.reef:
			var scene: WeakRef=weakref(job.reef)
			var view: WeakRef=weakref(job.view)
			check(not job.reef.can_process() and not job.reef.swim_controls_active(),"Dormant simulation")
			check(not job.reef._bubbles.playing and not job.reef._presence,"No audio or zone binding")
			if stop=="ready":
				var count: int=job.reef.art.stream.stats().active
				job.reef.art.stream.update(job.reef.spawn_position,true)
				check(job.check_entry() and count>0 and count==job.reef.art.stream.stats().active,"Near sectors missing")
				check(job.reef.rescue.inlet.jellies.size()==9,"Incomplete garden")
				check(job.reef.camera.cull_mask==job._camera_mask and job._camera_mask!=0,"Camera mask lost")
				var pebble=job.reef.rescue.pebble
				for sibling in job.reef.rescue.inlet.family:
					check(pebble.eyes!=sibling.eyes and pebble.eyes.mesh==sibling.eyes.mesh,"Family eyes")
					check(pebble.fins[0]!=sibling.fins[0] and pebble.fins[0].mesh==sibling.fins[0].mesh,"Family fins")
					check(not sibling.visible,"Family revealed before reunion")
			job.close()
			await process_frame
			await process_frame
			check(not scene.get_ref() and not view.get_ref() and not job.check_entry(),"Cancelled world retained")
	if not failures: print("PASS deck-only files, failure, retry, mid-build cancel, staged launch, dormant controls and release")
	quit(failures)

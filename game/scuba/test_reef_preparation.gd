extends SceneTree
## Exercise the private platform world without a network or the live profile.
const JOB := preload("res://game/scuba/reef_preparation.gd")
const PROFILE := preload("res://game/progression/profile.gd")
var failures:=0

# Exercise the connected viewport without joining a live charter.
class Deck extends Node:
	func mount_reef(view: SubViewport) -> SubViewportContainer:
		var screen:=SubViewportContainer.new()
		screen.hide()
		add_child(screen)
		screen.add_child(view)
		return screen

	func align_reef(_reef: Node3D) -> void:
		pass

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
	var deck:=Deck.new()
	root.add_child(deck)
	for stop in ["_build_rescue","_build_garden","_build_kingdom","_build_hermit","sort materials","static collisions","ready"]:
		var job:=JOB.new()
		var host: Node=deck if stop in ["static collisions","ready"] else root
		for i in 30:
			job.advance(host,"male-a")
		check(not job.view and not job.ready and not job.failed,"Deck files alone cannot start the Reef")
		job.prefetch_only=false
		for i in 500:
			if job.failed or job.task==stop: break
			check(not job.check_entry(),"Early entry accepted")
			job.advance(host,"male-a")
			await process_frame
		check(not job.failed and job.task==stop,"Preparation stopped before "+stop)
		if job.reef:
			var scene: WeakRef=weakref(job.reef)
			var view: WeakRef=weakref(job.view)
			check(not job.reef.can_process() and not job.reef.swim_controls_active(),"Dormant simulation")
			check(not job.reef._bubbles.playing and not job.reef._presence,"No audio or zone binding")
			if stop=="_build_hermit":
				check(job.reef.kingdom.hollow.crabs.size()==1,"Hermit placement did not yield")
			if stop=="ready":
				var art=job.reef.art
				for eye_y in [-2.,2.,-2.]:
					art.update_waterline(job.reef.diver.position,Vector3(0,eye_y,0))
					check(art._above==(eye_y>0),"Waterline failed to switch")
					check(not art._coast and not art._east_coast,"Standalone islands in the connected Reef")
				var school=job.reef.kingdom.school
				var hollow=job.reef.kingdom.hollow
				check(school.fish.size()==8 and school._beacons.size()==4,"Incomplete school")
				check(school._beacons[0].mesh==school._beacons[2].mesh,"Arch geometry not reused")
				check(hollow.crabs.size()==3 and hollow.stands.size()==3,"Missing hermits")
				for i in hollow.crabs.size():
					var crab=hollow.crabs[i]
					var item=hollow.shells[i]
					check(item.mesh==crab.home.mesh and item.mesh==crab.preview.get_node("Shell").mesh,"Shell mesh")
					check(crab.home.material_override.emission_enabled and not item.material_override.emission_enabled,"Shell glow")
					check(item.visible and not crab.home.visible and not crab.preview.visible,"Initial shell state")
					if i>0:
						check(crab.eyes!=hollow.crabs[0].eyes and crab.eyes.mesh==hollow.crabs[0].eyes.mesh,"Independent crab animation")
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
	if not failures: print("PASS deck-only files, failure, retry, mid-build cancel, staged launch, connected horizon, dormant controls and release")
	quit(failures)

extends "res://tools/mainland_m5/base.gd"
func route():
	var profile:=AccountQuest.new()
	profile.client=session
	set_meta("willowbrook_profile",profile)
	skate=town.town_skating
	var state:=Quest.state(town)
	check(town.mainland.park==null and state.permit and state.tricks==511,"Restart with original park")
	await start_at(town.skate_town.gate.global_position+Vector3.UP*.1)
	town._interact()
	await scene_changed
	await frames(25)
	var classic=current_scene
	check(classic.scene_file_path==Quest.PARK and classic.visit.has_board(),"Standalone fallback")
	check(Quest.state(classic)==state and not Quest.claim_board(classic) and not Quest.issue_permit(classic),"No repeat claim")
	check(session._pending_skate.is_empty(),"No duplicate writes")
	print("Classic restored ",Quest.state(classic)," zone ",session.zone)
	await shot("fallback")
	classic.queue_free()
	await frames(2)

extends "res://game/vet/test_paw_visit.gd"
const VARIETY:=preload("res://game/vet/varied_visit.gd")
var exam_transform:=Transform3D.IDENTITY
var exam_fov:=0.0
var account_fixture: Node

class AccountFixture extends Node:
	signal vet_care_reply(message: Dictionary)
	const REQUIRED:={"paw":1,"mud":6,"tangles":3,"leaves":3,"sap":2}
	var kind:=""
	var visit:="0".repeat(24)
	var confirmed:=0
	var credited:=0
	var rejected:=0

	func vet_care_command(operation: String, data: Dictionary) -> bool:
		var packet:={"ok":true,"operation":operation,"visit":visit}
		match operation:
			"start":
				kind=str(data.caseId)
				confirmed=0
				packet.request=data.request
				if not REQUIRED.has(kind): rejected+=1
			"stroke":
				if data.visit!=visit or int(data.step)!=confirmed+1 or int(data.step)>int(REQUIRED.get(kind,0)):
					rejected+=1
				else: confirmed=int(data.step)
			"finish":
				if data.visit!=visit or confirmed!=int(REQUIRED.get(kind,0)):
					rejected+=1
				else:
					credited+=2
					packet.earned=2
		packet.step=confirmed
		vet_care_reply.emit.call_deferred(packet)
		return true

func run() -> void:
	set_meta("willowbrook_save_override","user://vet-paw-qa-%d.cfg" % Time.get_ticks_usec())
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town:=current_scene
	town.player.position=TOWN.BUSINESS_DOORS.vet+Vector3(0,.04,1.30)
	key(KEY_E)
	if not town.changing:
		push_error("Vet door did not open")
		quit(1)
		return
	await scene_changed
	await frames(5)
	var map:=current_scene
	var desk: Node3D=map.room
	var k: Node3D=desk._visit
	check(k.get_script()==VARIETY,"The varied clinic is selected without debug overrides")
	if OS.get_environment("WB_VET_ACCOUNT_SIM")=="1":
		account_fixture=AccountFixture.new()
		k.add_child(account_fixture)
		k.account=account_fixture
		account_fixture.vet_care_reply.connect(k._account_reply)
	var initial: int=map.profile.get_stars()
	map.player.position=Vector3(0,.04,1.2)
	key(KEY_E)
	for button in desk.fields.find_children("*","Button",true,false):
		if button.text=="Start clinic shift": button.pressed.emit();break
	map.player.position=CARE.STOOL+Vector3.UP*.04
	key(KEY_E)
	await care(k)
	check(k.patient==VARIETY.Patient.PAW,"First visit is the familiar sore paw")
	exam_transform=k.camera.transform
	exam_fov=k.camera.fov
	check_tray(k,"The full tray is visible before looking at the paw")
	check(not k.paw_hint.visible,"The lifted paw is the clue, with no floating Look here label")
	await image_at("WB_VET_READY_IMAGE")
	check(k.paw_screen().distance_to(k.paw_screen(false))>22.0,"Both paws have distinct targets")
	click(k.paw_screen())
	await frames(2)
	check_camera(k,"The exam view does not zoom in on the sore paw")
	check_tray(k,"The same three tools stay out when inspecting the paw")
	await image_at("WB_VET_PAW_FIXED_IMAGE")
	click(k.brush_screen())
	check(k.case_step==PAW.Case.CHOOSE and k.hint.contains("not a brush"),"The brush gives a clue on the paw case")
	click(k.tool_screen(true))
	var burr: Vector2=k.camera.unproject_position(k.burr_world())
	touch(burr,true)
	drag(burr+Vector2(0,-109))
	touch(burr+Vector2(0,-109),false)
	await frames(42)
	check(k.case_step==PAW.Case.WELL,"Sore paw completes using the existing motion")
	check_camera(k,"Burr removal does not zoom back out")
	check_tray(k,"The tools return to their places when the paw is treated")
	await hand_back(k,map.profile,initial,0)
	var seen: Array[int]=[]
	for order in 4:
		await care(k)
		check_camera(k,"The next case keeps the same angle")
		var kind: int=k.patient
		seen.append(kind)
		check(kind in VARIETY.FIRST_BATCH and seen.count(kind)==1,"Each new case appears once before repeats")
		if k.coat_marks.is_empty():
			push_error("A coat case needs visible marks")
			quit(1)
			return
		check_tray(k,"All tools remain on the tray across cases")
		var sponge_point: Vector2=k.sponge_screen()
		var brush_point: Vector2=k.brush_screen()
		var tweezer_point: Vector2=k.tool_screen(true)
		for target in [sponge_point,brush_point,tweezer_point]:
			check(root.get_visible_rect().has_point(target),"Every physical tool fits in the view")
		var wrong:=sponge_point if kind==VARIETY.Patient.TANGLES or kind==VARIETY.Patient.LEAVES else brush_point
		tap(wrong)
		check(k.selected==VARIETY.CareTool.NONE and k.hint.begins_with("Try"),"Wrong tool gives a helpful hint")
		if order==0:
			key(KEY_ESCAPE)
			check(not k.focused,"Step away returns to the walking view")
			check_tray(k,"Stepping away leaves all tools on the tray")
			key(KEY_E)
			await frames(3)
			check(k.focused and k.patient==kind,"Reentering resumes the same puppy")
		match kind:
			VARIETY.Patient.LEAVES:
				await image_at("WB_VET_LEAF_IMAGE")
				await treat_leaves(k,tweezer_point)
			VARIETY.Patient.SAP:
				await image_at("WB_VET_SAP_IMAGE")
				await treat_sap(k,sponge_point)
			_:
				var mud:=kind==VARIETY.Patient.MUD
				await image_at("WB_VET_MUD_IMAGE" if mud else "WB_VET_TANGLE_IMAGE")
				tap(sponge_point if mud else brush_point)
				check(k.selected==(VARIETY.CareTool.SPONGE if mud else VARIETY.CareTool.BRUSH),"Tap the proper coat tool")
				var d:=Vector2(.8,.6) if mud else k.brush_direction() as Vector2
				if not mud:
					var at: Vector2=k.mark_screen(0)
					swipe(at+d*40,at-d*40)
					check(k.worked[0]==0.0 and k.hint.contains("head toward tail"),"Brushing backwards cannot clear a tangle")
				wipe(k,d)
		check(k.case_step==PAW.Case.WELL,"The correct care makes the puppy happy")
		check_camera(k,"The camera remains fixed in every case")
		check_tray(k,"All three tools are back at the end")
		await hand_back(k,map.profile,initial,order+1)
	check(seen.size()==4 and VARIETY.FIRST_BATCH.all(func(kind: int) -> bool: return seen.has(kind)),"Five unique visits before a repeat")
	await care(k)
	check(k.patient!=seen.back(),"No immediate repeat across shuffled batches")
	if is_instance_valid(account_fixture):
		check(account_fixture.rejected==0 and account_fixture.credited==10,"All five real treatments sent their complete account-wallet sequences")
	if failures==0: print("PASS five clinic cases: paw, mud, tangles, leaves, and sap; fixed camera, physical tray, unique shuffle, and exactly two Stars each.")
	quit(1 if failures else 0)

func tap(point: Vector2) -> void:
	touch(point,true)
	touch(point,false)

func swipe(from: Vector2, to: Vector2) -> void:
	touch(from,true)
	drag(to)
	touch(to,false)

func wipe(k: Node3D, d: Vector2) -> void:
	for pass_no in 6:
		for i in k.coat_marks.size():
			if k.worked[i]>=1.0: continue
			var at: Vector2=k.mark_screen(i)
			check(root.get_visible_rect().has_point(at),"The mark is inside the camera")
			swipe(at-d*36,at+d*36)

func treat_leaves(k: Node3D, tweezers_point: Vector2) -> void:
	check(k.coat_marks.size()==3,"There are three leaf targets")
	tap(tweezers_point)
	check(k.selected==VARIETY.CareTool.TWEEZERS,"Tweezers are right for leaves")
	var first: Vector2=k.mark_screen(0)
	touch(first,true)
	drag(first+Vector2(9,-6))
	touch(first+Vector2(9,-6),false)
	check(k.leaf_grab<0 and k.worked[0]==0.0,"A short leaf pull releases safely")
	for i in k.coat_marks.size():
		var at: Vector2=k.mark_screen(i)
		touch(at,true)
		drag(at+Vector2(0,-18))
		await frames(2)
		check(k.leaf_grab==i and k.coat_marks[i].global_position.distance_to(k.pointer_tweezers.global_position)<.01,"The leaf moves with the tips when gripped")
		drag(at+Vector2(0,-84))
		touch(at+Vector2(0,-84),false)
		await frames(32)
		check(not k.coat_marks[i].visible and k.worked[i]==1.0,"Each leaf comes free separately")

func treat_sap(k: Node3D, sponge_point: Vector2) -> void:
	check(k.coat_marks.size()==2,"There are two sap spots")
	tap(sponge_point)
	check(k.selected==VARIETY.CareTool.SPONGE,"The sponge is right for sap")
	var at: Vector2=k.mark_screen(0)
	swipe(at-Vector2(31,0),at+Vector2(31,0))
	check(k.worked[0]==0.0,"A quick swipe alone cannot remove sticky sap")
	for i in k.coat_marks.size():
		at=k.mark_screen(i)
		touch(at,true)
		await frames(36)
		touch(at,false)
		check(k.softened[i]>=VARIETY.SAP_SOAK and k.coat_marks[i].get_node(^"Softened").visible,"Hold the sponge to change the sap to visible foam")
		check(k.worked[i]==0.0,"Softening alone is not a completed wipe")
	wipe(k,Vector2(.8,.6))

func check_tray(k: Node3D, message: String) -> void:
	check(k.sponge.is_visible_in_tree() and k.brush.is_visible_in_tree() and k.tweezers.is_visible_in_tree() and k.tray.is_visible_in_tree(),message)

func check_camera(k: Node3D, message: String) -> void:
	check(k.camera.transform.is_equal_approx(exam_transform) and is_equal_approx(k.camera.fov,exam_fov),message)

func care(k: Node3D) -> void:
	for i in 950:
		if k.state==CARE.Visit.CARE: break
		await process_frame
	await frames(3)
	check(k.state==CARE.Visit.CARE and k.focused,"The next puppy is ready at the station")

func hand_back(k: Node3D, profile: RefCounted, initial: int, index: int) -> void:
	var signed_in:=is_instance_valid(account_fixture)
	check(profile.get_stars()==(initial if signed_in else initial+index*2),"No local Stars before handoff")
	if signed_in:
		for i in 8:
			k.wallet_ack_at=Time.get_ticks_msec()-275
			await frames(4)
		check(k.wallet_ack==int(AccountFixture.REQUIRED[k._wallet_case()]),"Completed care is acknowledged by the wallet path")
	click(k._screen_center())
	await frames(82)
	check(profile.get_stars()==(initial if signed_in else initial+(index+1)*2),"Signed-in visits never edit local Stars; offline handoff saves two")
	click(k._screen_center())
	await frames(2)
	check(k.paid==(index+1)*2 and k.visits==index+1,"Repeated tap cannot pay twice")

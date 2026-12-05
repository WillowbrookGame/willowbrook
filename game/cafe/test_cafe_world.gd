extends SceneTree
const WORLD := preload("res://game/cafe/kitchen_world.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const RECIPE := preload("res://game/cafe/kitchen_recipe.gd")
const TOWN := preload("res://game/town_layout.gd")
var failed:=0

class CafeAccount:
	extends Node
	signal cafe_reply(message: Dictionary)
	var events: Array[Dictionary] = []
	func cafe_command(operation: String, shift: String, details: Dictionary = {}) -> bool:
		events.append({"operation":operation,"shift":shift,"details":details.duplicate()})
		return true

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed+=1
		push_error(why)

func event_key(code: Key) -> void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=code
	ev.pressed=true
	root.push_input(ev,true)

func tap_pad_a(k: Node3D, target := "plated") -> void:
	k.point=k.point_for(target)
	for down: bool in [true,false]:
		var ev:=InputEventJoypadButton.new()
		ev.device=0
		ev.button_index=JOY_BUTTON_A
		ev.pressed=down
		root.push_input(ev,true)

func button(pos: Vector2, down: bool) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=down
	ev.position=pos
	ev.global_position=pos
	root.push_input(ev,true)

func move(pos: Vector2) -> void:
	var ev:=InputEventMouseMotion.new()
	ev.position=pos
	ev.global_position=pos
	root.push_input(ev,true)

func drag(k: Node3D, src: String, dest: String) -> void:
	var start:Vector2=k.point_for(src)
	var finish:Vector2=k.point_for(dest)
	button(start,true)
	move(start.lerp(finish,.6))
	move(finish)
	button(finish,false)

func touch_drag(k: Node3D, src: String, dest: String) -> void:
	var press:=InputEventScreenTouch.new()
	press.index=6
	press.pressed=true
	press.position=k.point_for(src)
	root.push_input(press,true)
	var motion:=InputEventScreenDrag.new()
	motion.index=6
	motion.position=k.point_for(dest)
	root.push_input(motion,true)
	var release:=InputEventScreenTouch.new()
	release.index=6
	release.position=motion.position
	release.pressed=false
	root.push_input(release,true)

func frames(n: int) -> void:
	for i in n: await process_frame

func walk(player: CharacterBody3D, at: Vector3) -> bool:
	for i in 175:
		var gap:Vector3=(at-player.position).slide(Vector3.UP)
		if gap.length()<.07:
			player.touch_motion=Vector2.ZERO
			return true
		var local:Vector3=(gap*1.4).limit_length(.65).rotated(Vector3.UP,-player.rotation.y)
		player.touch_motion=Vector2(local.x,local.z)
		await physics_frame
	player.touch_motion=Vector2.ZERO
	push_error("Blocked on way to %s at %s" % [at,player.position])
	return false

func run() -> void:
	var ticket_test:=RECIPE.new()
	ticket_test.set_ticket(RECIPE.COMBO)
	ticket_test.stage=RECIPE.PLATED
	check(ticket_test.serve_dish(RECIPE.TOAST) and ticket_test.earned_stars==0,"Grilled cheese can also be delivered first")
	ticket_test.tick(RECIPE.COMBO_LIMIT+.01)
	ticket_test.soup_bowled=true
	check(ticket_test.missed==1 and not ticket_test.serve_dish(RECIPE.SOUP) and ticket_test.earned_stars==0,"An expired partial combo cannot pay")
	ticket_test.set_ticket(RECIPE.SOUP)
	check(ticket_test.serve_dish(RECIPE.SOUP) and ticket_test.earned_stars==2,"An expired combo cannot alter the next ticket's payout")
	var save_path := "user://cafe-paid-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	set_meta("willowbrook_save_override",save_path)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town:=current_scene
	var door:Vector3=TOWN.BUSINESS_DOORS.cafe
	town.player.position=door+Vector3(0,.04,-1.3)
	event_key(KEY_E)
	if not town.changing: push_error("No Cafe entry"); quit(1); return
	await scene_changed
	await frames(6)
	var map:=current_scene
	var room:Node3D=map.room
	var player:CharacterBody3D=map.player
	player.position=Vector3(4.5,.04,-3.7)
	event_key(KEY_E)
	check(not room.has_method("open_cafe_shift"),"The separate 2D practice is gone")
	if room.active_panel!="cafe_shift": push_error("No shift at the barista"); quit(1); return
	var k:Node3D=room._world
	k.order_rng.seed=183
	var observed_repeat:=false
	var last_dish:=-1
	for block in 8:
		var counts: Dictionary={}
		for i in 7:
			var dish:int=k._next_dish()
			counts[dish]=int(counts.get(dish,0))+1
			if i>0 and dish==last_dish: observed_repeat=true
			last_dish=dish
		check(counts=={RECIPE.TOAST:2,RECIPE.SOUP:2,RECIPE.LEMONADE:2,RECIPE.COMBO:1},"Each shuffled set has all four menu tickets")
	check(observed_repeat,"Shuffled customers can repeat a dish")
	k.order_bag.assign([RECIPE.TOAST,RECIPE.SOUP,RECIPE.TOAST,RECIPE.SOUP,RECIPE.SOUP,RECIPE.SOUP,RECIPE.SOUP,RECIPE.COMBO,RECIPE.LEMONADE,RECIPE.TOAST])
	room._start_shift_button.pressed.emit()
	check(k.active and not map.zone_modal and k.patron.visible and k.walking==WORLD.Walk.ENTERING,
		"Clocking in leaves walking controls and spawns an arriving customer")
	check(not k.near_station(),"Can't open prep view from the public side")
	for at in [Vector3(4.5,0,-1.95),Vector3(-4.04,0,-1.9),Vector3(-4.04,0,-4.54),WORLD.WORK]:
		check(await walk(player,at),"Walkable route around real counter")
	check(room.interaction_prompt()==room.PREP_PROMPT,"The prep view can only be opened behind the counter")
	if not k.near_station(): quit(1); return
	event_key(KEY_E)
	await frames(7)
	check(k.focused and root.get_camera_3d()==k.camera and map.zone_modal and is_instance_valid(k.assets.PrepCounter),"Work position uses a camera in the same 3D room")
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty(): k.lost_focus=false
	for i in 500:
		if k.walking==WORLD.Walk.ORDERING: break
		await frames(1)
	check(k.order.text.contains("38s"),"The first customer also gets a visible countdown")
	var facing:Vector3=(k.to_global(WORLD.SET.skillet)-k.cook.global_position).slide(Vector3.UP).normalized()
	check(k.cook.visible and k.cook.global_basis.z.normalized().dot(facing)>.98,"The player faces the skillet on entering prep mode")
	check(k.walking==WORLD.Walk.ORDERING and k.order.text.contains("Grilled cheese") and k.patron.position.distance_to(WORLD.TRAVEL.back())<.03,"Customer walks to the counter and orders in the scene")
	for id in ["board","skillet","plate","serve","butter","cheese","lid","spatula"]:
		check(root.get_visible_rect().has_point(k.point_for(id)),"Camera covers the real "+id+" asset")
	check(k.glow.visible and k.station_glow.visible,"A new grilled-cheese cook sees both guidance rings")
	touch_drag(k,"pot","pot")
	check(k.at_soup and k.glow.visible and k.station_glow.visible,"The unlearned soup station still shows its guidance rings")
	drag(k,"tomatoes","soup_bowl")
	check(k.model.soup_started<0.0,"Tomatoes do not cook in a serving bowl")
	drag(k,"tomatoes","pot")
	check(k.model.soup_started>=0.0 and k.assets.PotSoup.visible and not k.model.soup_order,"Soup can start before a soup customer orders")
	drag(k,"ladle","soup_bowl")
	check(not k.model.soup_bowled,"Raw tomatoes cannot be ladled")
	button(k.point_for("skillet"),true)
	button(k.point_for("skillet"),false)
	check(not k.at_soup,"Clicking the skillet switches back without resetting soup")
	drag(k,"cheese","board")
	check(not k.model.cheese,"Wrong first ingredient won't advance the recipe")
	var original:Vector3=k.assets.Butter.global_position
	button(k.point_for("butter"),true)
	move(k.point_for("board"))
	check(k.carried==k.assets.Butter and original.distance_to(k.assets.Butter.global_position)>.3,
		"Dragging changes the real Blender mesh transform")
	button(k.point_for("board"),false)
	touch_drag(k,"cheese","board")
	drag(k,"lid","board")
	check(k.model.stage==RECIPE.RAW,"Butter, cheese and top slice assemble the sandwich")
	drag(k,"sandwich","skillet")
	drag(k,"spatula","skillet")
	check(k.model.stage==RECIPE.SIDE_ONE,"A spatula cannot flip it before golden")
	k.model.tick(RECIPE.SIDE_ONE_TIME+.05)
	k._props()
	touch_drag(k,"spatula","skillet")
	check(k.model.stage==RECIPE.SIDE_TWO and k.flip>.0,"Touch drag flips the 3D sandwich")
	k.model.tick(RECIPE.SIDE_TWO_TIME+.05)
	k._props()
	drag(k,"sandwich","plate")
	check(k.model.stage==RECIPE.PLATED,"Cooked sandwich lands on the actual plate")
	check(k.model.soup_portions==3,"A batch finishes simmering while the player makes a sandwich")
	tap_pad_a(k,"pot")
	drag(k,"ladle","soup_bowl")
	tap_pad_a(k,"soup_meal")
	check(k.at_soup and k.model.soup_bowled and k.model.soup_portions==2 and k.handoff==0,"The cook can ladle ahead but cannot serve soup to a grilled-cheese customer")
	tap_pad_a(k,"skillet")
	drag(k,"plated","serve")
	check(k.handoff==0 and map.profile.get_stars()==0,"Dragging the plate away is not a serve click")
	touch_drag(k,"plated","plated")
	check(k.handoff>0 and k.model.served==0 and map.profile.get_stars()==0,"Tapping the plate starts the handoff but does not prepay")
	event_key(KEY_ESCAPE)
	check(k.focused,"Walking controls are held until the handoff finishes")
	while k.handoff>0 and k.handoff<WORLD.PAY_TIME: await frames(1)
	check(k.model.served==1 and k.order.text=="Thanks!" and k.handoff>0,"The customer receives the meal before payout")
	check(k.cook.global_basis.z.normalized().dot(Vector3.BACK)>.8 and k.assets.Plate.position.distance_to(WORLD.PASS)<.20 and k.guest_arms.size()==2,"Cook turns toward the customer and hands the actual plate across the counter")
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(args[0])==OK,"Rendered 3D handoff capture")
	await frames(55)
	check(k.handoff==0 and k.cook.global_basis.z.normalized().dot(facing)>.98,"Cook automatically faces the skillet again")
	check(not k.glow.visible and not k.station_glow.visible,"Both grilled-cheese rings disappear after the first successful handoff")
	var standing:=player.position
	event_key(KEY_ESCAPE)
	await frames(7)
	check(not k.focused and root.get_camera_3d()==map.camera and not map.zone_modal and player.position.distance_to(standing)<.12,
		"Step away restores walking without teleporting the cook")
	var first:Node3D=k.patron
	for i in 1000:
		if k.walking==WORLD.Walk.ORDERING and k.patron!=first: break
		await frames(1)
	check(k.patron!=first and k.walking==WORLD.Walk.ORDERING,"First customer leaves and a second walks in")
	check(map.profile.get_stars()==2,"The first correct serve pays immediately")
	event_key(KEY_E)
	k.model.customer_since=k.model.time-k.model.ticket_limit()
	await frames(3)
	check(k.model.missed==1 and map.profile.get_stars()==2,"Missed order neither pays nor deducts")
	check(await next_order(k),"Third customer arrives after a missed order")
	tap_pad_a(k,"pot")
	check(k.station_glow.visible,"Missing the soup order did not remove the soup guidance")
	tap_pad_a(k,"skillet")
	check(not k.glow.visible and not k.station_glow.visible,"Switching back to grilled cheese does not bring back learned hints")
	drag(k,"butter","board")
	drag(k,"cheese","board")
	drag(k,"lid","board")
	drag(k,"sandwich","skillet")
	k.model.tick(RECIPE.SIDE_ONE_TIME+.10)
	k._props()
	check(k.model.golden() and not k.pan_smoke[0].visible,"Golden toast has a grace period with no smoke")
	k.model.tick(RECIPE.BURN_WINDOW-WORLD.SMOKE_WARNING+.43)
	k._props()
	check(k.model.golden() and k.pan_smoke[0].visible and k.cook_hint.text=="Flip now!","Smoke warns early without burning the sandwich")
	if args.size()>1 and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(args[1])==OK,"Rendered burn-warning capture")
	k.model.tick(WORLD.SMOKE_WARNING-.38)
	k._props()
	check(k.model.stage==RECIPE.BURNT and k.assets.OverdoneSandwich.visible and k.cook_hint.text.contains("Scrap"),"Burnt toast is visibly distinct")
	drag(k,"sandwich","plate")
	check(k.model.stage==RECIPE.BURNT and map.profile.get_stars()==2,"Overdone toast cannot be plated, and burns do not deduct Stars")
	drag(k,"sandwich","scrap")
	check(k.model.stage==RECIPE.PREP and not k.pan_smoke[0].visible,"Scrapping toast clears the smoke and lets you remake it")
	for i in 3:
		if k.model.soup_order:
			check(k.order.text.contains("Tomato soup"),"Customer orders tomato soup, not grilled cheese")
			await cook_soup(k,args[2] if args.size()>2 else "")
		else:
			tap_pad_a(k,"skillet")
			await cook_and_serve(k,i==2)
		check(k.model.served==i+2 and map.profile.get_stars()==2*(i+2),"Each additional clean serve pays 2 Stars")
		check(await next_order(k),"Customers keep arriving past the old three-order limit")
	check(not k.glow.visible and not k.station_glow.visible,"The soup circles are gone after serving soup")
	check(k.model.soup_order and k.model.soup_portions==1,"Soup survives a timeout, repeat orders, and another sandwich")
	await cook_soup(k,"")
	check(k.model.soup_portions==0 and map.profile.get_stars()==10,"The same pot feeds exactly three paid soup orders")
	check(await next_order(k) and k.model.soup_order,"Another soup customer arrives")
	drag(k,"ladle","soup_bowl")
	check(not k.model.soup_bowled and not k.assets.PotSoup.visible,"An empty pot cannot fill a fourth bowl")
	drag(k,"tomatoes","pot")
	check(k.model.soup_started>=0.0 and not k.model.soup_ready(),"After three bowls, fresh tomatoes start a new batch")
	check(not k.model.finished and k.active,"Shift stays open after serving several customers")
	k.model.customer_since=k.model.time-k.model.ticket_limit()
	await frames(3)
	check(await next_order(k) and k.model.ticket==RECIPE.COMBO,"A combo arrives after the unsatisfied soup order")
	check(k.order.text.contains("52s") and k.order.text.contains("Grilled cheese + tomato soup"),"A combo ticket names both dishes and gets more time")
	var combo_guest:Node3D=k.patron
	check(k.model.soup_ready(),"The next batch is ready for the combo")
	await cook_soup(k,"",true)
	await frames(65)
	check(k.patron==combo_guest and k.walking==WORLD.Walk.ORDERING and k.model.delivered==RECIPE.SOUP and map.profile.get_stars()==10,"The customer waits for the sandwich without any partial payout")
	tap_pad_a(k,"pot")
	drag(k,"ladle","soup_bowl")
	tap_pad_a(k,"soup_meal")
	check(k.handoff==0 and map.profile.get_stars()==10,"Duplicate soup cannot resolve a combo")
	tap_pad_a(k,"skillet")
	await cook_and_serve(k,true)
	check(k.model.ticket_closed and k.model.delivered==RECIPE.COMBO and map.profile.get_stars()==13,"Completing both items pays 3 Stars exactly once")
	check(await next_order(k) and k.model.ticket==RECIPE.LEMONADE,"A lemonade customer joins the same shift")
	await serve_lemonade(k,args[3] if args.size()>3 else "")
	check(k.model.ticket_closed and map.profile.get_stars()==15,"A lemonade ticket pays 2 Stars")
	k._settle()
	var reloaded:=PROFILE.new(save_path)
	check(reloaded.get_stars()==15,"Re-settling does not pay twice and pay survives reload")
	check(reloaded.cafe_recipes()=={"grilled_cheese":true,"tomato_soup":true,"lemonade":true},"Each recipe's first completed order is remembered after reload")
	event_key(KEY_ESCAPE)
	player.position=Vector3(4.5,.04,-3.7)
	event_key(KEY_E)
	for candidate in room.fields.find_children("*","Button",true,false):
		if candidate.text=="End shift": candidate.pressed.emit(); break
	check(not k.active and map.profile.get_stars()==15,"Clocking out keeps the earned Stars with no extra payment")
	k.start_shift(true)
	player.position=WORLD.WORK+Vector3.UP*.04
	event_key(KEY_E)
	check(await next_order(k,false),"A new shift's first customer arrives")
	check(not k.glow.visible and not k.station_glow.visible,"A new shift does not turn the circles back on")
	k.model.customer_since=k.model.time-k.model.ticket_limit()
	await frames(3)
	check(k.model.missed==1 and k.walking==WORLD.Walk.LEAVING,"The first customer actually leaves if their timer expires")
	k._settle()
	check(map.profile.get_stars()==15,"A missed order never pays Stars")
	k.end_shift()
	var account:=CafeAccount.new()
	room.add_child(account)
	k.account=account
	k.learned_recipes.erase("lemonade")
	account.cafe_reply.connect(k._online_reply)
	k.start_shift(true)
	player.position=WORLD.WORK+Vector3.UP*.04
	event_key(KEY_E)
	check(await next_order(k,false),"Browser Cafe still uses the physical prep view")
	await frames(3)
	check(not k.online_ticket.is_empty(),"The physical customer requests an account order")
	account.cafe_reply.emit({"operation":"order","shift":k.online_shift,"ticket":k.online_ticket,"kind":RECIPE.LEMONADE,"remainingMs":38000,"ok":true})
	await serve_lemonade(k,"")
	check(account.events.any(func(e): return e.operation=="prep" and e.details.get("source")=="pitcher"),"The physical drag reaches the account protocol")
	check(account.events.any(func(e): return e.operation=="serve" and e.details.get("dish")==RECIPE.LEMONADE),"The physical handoff reaches the account protocol")
	check(k.paid_stars==0 and map.profile.get_stars()==15,"Browser handoff does not pay the desktop wallet or pre-credit the shift")
	var ack:={"operation":"serve","shift":k.online_shift,"ticket":account.events.filter(func(e): return e.operation=="serve").back().details.ticket,"dish":RECIPE.LEMONADE,"earned":2,"complete":true,"ok":true}
	account.cafe_reply.emit(ack)
	account.cafe_reply.emit(ack)
	check(k.paid_stars==2 and map.profile.get_stars()==15,"Account acknowledgement counts exactly once without touching local Stars")
	if failed==0: print("PASS world Cafe: physical kitchen, customer orders, 3D dragging, shuffled combo and lemonade orders, clickable stations, three-bowl prep-ahead batches, recipe-specific tutorial completion, burn warning and recovery, animated handoff by mouse/touch/controller, and correct Stars.")
	quit(failed)

func next_order(k: Node3D, require_new := true) -> bool:
	var previous: Node3D=k.patron
	for i in 1300:
		if k.walking==WORLD.Walk.ORDERING and (not require_new or k.patron!=previous): return true
		await frames(1)
	return false

func cook_and_serve(k: Node3D, controller := false) -> void:
	drag(k,"butter","board")
	drag(k,"cheese","board")
	drag(k,"lid","board")
	drag(k,"sandwich","skillet")
	k.model.tick(RECIPE.SIDE_ONE_TIME+.05)
	k._props()
	drag(k,"spatula","skillet")
	k.model.tick(RECIPE.SIDE_TWO_TIME+.05)
	k._props()
	drag(k,"sandwich","plate")
	if controller: tap_pad_a(k)
	else:
		button(k.point_for("plated"),true)
		button(k.point_for("plated"),false)
	await frames(75)

func cook_soup(k: Node3D, capture: String, part_of_combo := false) -> void:
	for id in ["tomatoes","pot","ladle","soup_bowl"]:
		check(root.get_visible_rect().has_point(k.point_for(id)),"Camera shows soup tool "+id)
	tap_pad_a(k,"pot")
	check(k.at_soup,"Controller can select soup station without opening a menu")
	var portions:int=k.model.soup_portions
	if not k.model.soup_bowled:
		drag(k,"ladle","soup_bowl")
		check(k.model.soup_bowled and k.model.soup_portions==portions-1,"A ready stockpot serves one portion without simmering again")
	else:
		check(k.model.soup_portions==portions,"A bowl made early is still available")
	if not capture.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(capture)==OK,"Rendered the finished tomato soup")
	tap_pad_a(k,"soup_meal")
	await frames(107)
	check(k.order.text.contains("Grilled cheese" if part_of_combo else "Thanks!") and k.assets.BowlSoup.visible and not k.model.soup_bowled,"Soup handoff consumes only the reserved bowl")

func serve_lemonade(k: Node3D, capture: String) -> void:
	check(root.get_visible_rect().has_point(k.point_for("pitcher")) and root.get_visible_rect().has_point(k.point_for("glass")),"The third station is in the prep camera: %s %s / %s" % [k.point_for("pitcher"),k.point_for("glass"),root.get_visible_rect()])
	touch_drag(k,"pitcher","pitcher")
	check(k.station==RECIPE.LEMONADE and k.station_glow.visible,"Tap the pitcher to select the drink station")
	tap_pad_a(k,"lemon_meal")
	check(k.handoff==0,"An empty glass cannot be served")
	drag(k,"pitcher","pot")
	check(not k.model.glass_full,"Aiming the pitcher at the pot does not fill the glass")
	touch_drag(k,"pitcher","glass")
	check(k.model.glass_full and k.assets.GlassLemonade.visible,"Pour directly into the glass, without a timer")
	if not capture.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(capture)==OK,"Rendered the lemonade at the drink station")
	tap_pad_a(k,"lemon_meal")
	await frames(215)
	check(not k.model.glass_full and not k.station_glow.visible,"The first lemonade handoff removes its coaching circles")

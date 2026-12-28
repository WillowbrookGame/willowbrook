extends Node3D
## Physical cooking behind the Cafe counter; browser Stars are settled by the account server.
const ART := preload("res://game/cafe/kitchen_art/cafe-kitchen-kit.glb")
const AV := preload("res://game/avatars/catalog.gd")
const RECIPE := preload("res://game/cafe/kitchen_recipe.gd")
const WORK := Vector3(-5.45,0,-4.57)
const PASS := Vector3(-5.45,1.09,-3.30)
const PICK_UP := Vector3(-6.55,0,-4.97)
const DRINK_WORK := Vector3(-.87,0,-4.55)
const DRINK_PICK_UP := Vector3(-1.04,0,-4.93)
const SOUP_WORK := Vector3(-2.45,0,-4.58)
const SOUP_PICK_UP := Vector3(-3.10,0,-4.94)
const SKILLET_HINT := Vector3(-5.57,1.68,-5.79)
const SET_DOWN := Vector3(-5.45,0,-3.89)
const PICK_TIME := .33
const TURN_TIME := .79
const PAY_TIME := 1.13
const SERVE_TIME := 1.87
const SMOKE_WARNING := 3.0 # Portion of the existing golden window with a visible warning.
const SMOKE_COUNT := 7
const TRAVEL := [
	Vector3(0,.02,6.48),Vector3(-1.48,.02,5.40),Vector3(-1.48,.02,-1.79),
	Vector3(-3.13,.02,-2.18),Vector3(-5.45,.02,-2.55)
]
const GUEST_SPEED := 2.18
const PATRONS := [["regular","female-d"],["commuter","male-e"],["reader","female-b"]]
const SOURCE := ["butter","cheese","lid","spatula","sandwich","tomatoes","ladle","pitcher"]
const TARGET := ["board","skillet","plate","scrap","pot","soup_bowl","glass"]
const SET := {
	"butter":Vector3(-3.66,1.05,-6.13), "cheese":Vector3(-3.99,1.05,-5.70),
	"lid":Vector3(-4.10,1.05,-6.31), "board":Vector3(-4.66,1.05,-6.08),
	"skillet":Vector3(-5.72,1.27,-6.03), "spatula":Vector3(-5.42,1.055,-5.50),
	"plate":Vector3(-6.65,1.05,-5.55), "scrap":Vector3(-7.29,1.05,-5.74), "serve":PASS,
	"pot":Vector3(-2.43,1.27,-6.14), "tomatoes":Vector3(-1.75,1.05,-5.95),
	"ladle":Vector3(-2.38,1.05,-5.53), "soup_bowl":Vector3(-2.98,1.05,-5.53),
	"pitcher":Vector3(-.79,1.05,-6.16), "glass":Vector3(-1.09,1.05,-5.54)
}
enum Walk { OFF, ENTERING, ORDERING, LEAVING, DONE }
var model := RECIPE.new()
var active := false
var focused := false
var walking := Walk.OFF
var player: CharacterBody3D
var host: Node3D
var camera: Camera3D
var patron: Node3D
var guest: Node3D
var guest_skin: Skeleton3D
var guest_arms: Array[int] = []
var anim: AnimationPlayer
var order: Label3D
var route := 0
var cook_hint: Label3D
var pan_smoke: Array[MeshInstance3D] = []
var direction: Node3D
var glow: MeshInstance3D
var station_glow: MeshInstance3D
var learned_recipes: Dictionary = {}
var flip := .0
var handoff := .0
var order_rng := RandomNumberGenerator.new()
var order_bag: Array[int] = []
var station := RECIPE.TOAST
var at_soup: bool:
	get: return station==RECIPE.SOUP
var handoff_dish := RECIPE.TOAST
var station_pressed := ""
var plate_pressed := false
var plate_press_at := Vector2.ZERO
var cook: Node3D
var cook_rest: Transform3D
var cook_skin: Skeleton3D
var cook_arms: Array[int] = []
var tray_at := Vector3.ZERO
var idle_cook_at := WORK
var assets: Dictionary = {}
var held := ""
var carried: Node3D
var point := Vector2.ZERO
var stick := Vector2.ZERO
var mouse := false
var finger := -1
var pad := -1
var a_down := false
var cursor: Label
var banner: Label
var steps: Label
var back: Button
var hud_root: Control
var lost_focus := false
var pays_stars := false
var settled_earnings := 0
var paid_stars := 0
var save_failed := false

var account: Node
var online_shift := ""
var online_ticket := ""
var online_order_ready := false
var online_deadline := 0
var online_paused_at := 0
var online_order_retry := 0
var online_problem := ""
var pending_serve: Dictionary = {}
var serve_retry := 0
var serve_attempts := 0

func configure(map: Node3D, walker: CharacterBody3D, browser_account: Node = null) -> void:
	host=map
	player=walker
	account=browser_account
	if account!=null: account.cafe_reply.connect(_online_reply)
	var profile: RefCounted=host.get("profile")
	if profile!=null: learned_recipes=profile.cafe_recipes()
	order_rng.randomize()
	name="CafeShift3D"
	var kit := ART.instantiate() as Node3D
	add_child(kit)
	var layout := {
		"PrepCounter":Vector3(-5.43,0,-6.02), "ServiceCounter":Vector3(-6.18,0,-3.18),
		"Range":Vector3(-5.72,1.046,-6.03), "PrepBoard":SET.board, "Butter":SET.butter,
		"Cheese":SET.cheese, "Bread":SET.lid, "Skillet":SET.skillet, "Spatula":SET.spatula,
		"Plate":SET.plate, "ScrapBowl":SET.scrap, "Bell":Vector3(-4.89,1.05,-3.18),
		"RawSandwich":SET.board, "ToastSandwich":SET.skillet, "OverdoneSandwich":SET.skillet,
		"ButterSpread":SET.board, "SoupCounter":Vector3(-2.34,0,-6.02),
		"SoupPot":SET.pot, "PotSoup":SET.pot+Vector3.UP*.22, "TomatoBowl":SET.tomatoes,
		"Ladle":SET.ladle, "SoupBowl":SET.soup_bowl, "BowlSoup":SET.soup_bowl, "LemonadeCounter":Vector3(-.94,0,-6.02),
		"LemonPitcher":SET.pitcher, "LemonGlass":SET.glass, "GlassLemonade":SET.glass
	}
	for id: String in layout:
		var prop := kit.find_child(id,true,false) as Node3D
		assert(prop!=null,"Blender kit is missing "+id)
		prop.reparent(self,false)
		prop.position=layout[id]
		assets[id]=prop
	kit.queue_free()
	assets.Spatula.rotation.y=-.58
	assets.Skillet.rotation.y=-.32
	var soup_range: Node3D=assets.Range.duplicate()
	add_child(soup_range)
	soup_range.position=Vector3(SET.pot.x,1.046,SET.pot.z)
	assets["SoupRange"]=soup_range
	_solid("Prep cabinets",Vector3(-5.43,.51,-6.02),Vector3(4.61,1.02,1.25))
	_solid("Soup cabinets",Vector3(-2.34,.51,-6.02),Vector3(1.58,1.02,1.25))
	_solid("Lemonade cabinets",Vector3(-.94,.51,-6.02),Vector3(1.24,1.02,1.25))
	_solid("Service counter",Vector3(-6.18,.51,-3.18),Vector3(3.34,1.02,.77))
	assets["BottomBread"]=assets.Bread.duplicate()
	add_child(assets.BottomBread)
	assets["FillCheese"]=assets.Cheese.duplicate()
	add_child(assets.FillCheese)
	assets.FillCheese.scale=Vector3(1.12,.36,1.14)
	direction=Node3D.new()
	add_child(direction)
	direction.position=WORK+Vector3.UP*.022
	_sign(direction,"Prep station",Vector3.UP*.14,34,.011)
	_ring(direction,.56,.018)
	direction.hide()
	glow=_ring(self,.32,.013)
	glow.hide()
	station_glow=_ring(self,.38,.018)
	station_glow.hide()
	cook_hint=_sign(self,"",SKILLET_HINT,30,.009)
	_build_pan_smoke()
	camera=Camera3D.new()
	camera.name="OnLocationPrepCamera"
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.fov=66.0
	camera.near=.055
	add_child(camera)
	camera.position=Vector3(-3.77,5.57,-6.90)
	camera.look_at(to_global(Vector3(-3.83,.80,-4.34)))
	get_viewport().size_changed.connect(_frame_station)
	_frame_station()
	_build_hud()
	_props()

func _frame_station() -> void:
	var viewport:=get_viewport().get_visible_rect().size
	var aspect:=viewport.x/maxf(1.0,viewport.y)
	camera.fov=maxf(72.0,rad_to_deg(2.0*atan(tan(deg_to_rad(38.0))/maxf(.48,aspect))))

func _solid(title: String, at: Vector3, size_: Vector3) -> void:
	var body:=StaticBody3D.new()
	body.name=title
	add_child(body)
	body.position=at
	var c:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size_
	c.shape=box
	body.add_child(c)

func _ring(parent: Node3D, radius: float, thickness: float) -> MeshInstance3D:
	var instance:=MeshInstance3D.new()
	var mesh:=TorusMesh.new()
	mesh.inner_radius=radius-thickness
	mesh.outer_radius=radius+thickness
	mesh.rings=32
	mesh.ring_segments=8
	instance.mesh=mesh
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("#f5cd71")
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.material_override=paint
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func _sign(parent: Node3D, copy: String, at: Vector3, pt: int, units: float) -> Label3D:
	var label:=Label3D.new()
	label.text=copy
	label.font_size=pt
	label.outline_size=8
	label.pixel_size=units
	label.modulate=Color("#fff3ce")
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	label.position=at
	return label

func _build_pan_smoke() -> void:
	# Small camera-facing wisps, independent of the renderer's particle support.
	var falloff:=Gradient.new()
	falloff.offsets=PackedFloat32Array([0.0,.32,.68,1.0])
	falloff.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.86),Color(1,1,1,.22),Color(1,1,1,0)])
	var texture:=GradientTexture2D.new()
	texture.width=64
	texture.height=64
	texture.gradient=falloff
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.5)
	texture.fill_to=Vector2(1,.5)
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	for i in SMOKE_COUNT:
		var puff:=MeshInstance3D.new()
		puff.name="SkilletSmoke%d" % i
		puff.mesh=quad
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint:=StandardMaterial3D.new()
		paint.albedo_texture=texture
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		paint.billboard_keep_scale=true
		puff.material_override=paint
		add_child(puff)
		puff.hide()
		pan_smoke.append(puff)

func _update_pan_smoke(overdone: bool) -> bool:
	var in_pan: bool=model.stage in [RECIPE.SIDE_ONE,RECIPE.SIDE_TWO,RECIPE.BURNT]
	# A burnt first side differs by .6s; subtract the real cook duration while still cooking.
	var preburn_at: float=model.cook_duration()+RECIPE.BURN_WINDOW-SMOKE_WARNING
	var age: float=model.elapsed()-preburn_at
	var warning: bool=active and in_pan and age>=0.0 and not overdone
	var smokey: bool=warning or (active and overdone)
	for i in pan_smoke.size():
		var puff:=pan_smoke[i]
		var stagger:=i*.17
		puff.visible=smokey and age>=stagger
		if not puff.visible: continue
		var life:=fposmod(age-stagger,1.21)/1.21
		var drift:=sin(i*2.40+life*2.5)*lerpf(.04,.24,life)
		puff.position=SET.skillet+Vector3(drift-.23*life,.10+.67*life,-.20*life)
		puff.scale=Vector3.ONE*lerpf(.12,.59,life)*(1.2 if overdone else 1.0)
		var paint:=puff.material_override as StandardMaterial3D
		var color:=Color("#4e4551") if overdone else Color("#776a74")
		color.a=sin(life*PI)*(.78 if overdone else .59)
		paint.albedo_color=color
	return warning

func _hud_label(px: int) -> Label:
	var label:=Label.new()
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_constant_override("outline_size",9)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(label)
	return label

func _build_hud() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=31
	add_child(layer)
	hud_root=Control.new()
	layer.add_child(hud_root)
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	banner=_hud_label(21)
	banner.position=Vector2(18,28)
	steps=_hud_label(23)
	steps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	steps.offset_top=-73
	steps.offset_bottom=-15
	steps.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	back=Button.new()
	back.text="Step away"
	hud_root.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left=-154
	back.offset_right=-20
	back.offset_top=75
	back.offset_bottom=124
	back.pressed.connect(leave_station)
	cursor=_hud_label(32)
	cursor.text="+"
	hud_root.hide()
	cursor.hide()
	back.hide()

func start_shift(earn_stars := false) -> void:
	end_shift()
	pays_stars=earn_stars
	if account!=null: online_shift=Crypto.new().generate_random_bytes(12).hex_encode()
	station=RECIPE.TOAST
	active=true
	hud_root.show()
	direction.show()
	_new_customer()
	_props()

func end_shift() -> void:
	if account!=null and not online_shift.is_empty(): account.cafe_command("end",online_shift)
	online_shift=""
	online_ticket=""
	online_order_ready=false
	online_paused_at=0
	online_problem=""
	pending_serve.clear()
	if focused: leave_station(true)
	active=false
	walking=Walk.OFF
	handoff=0
	back.disabled=false
	flip=0
	pays_stars=false
	settled_earnings=0
	paid_stars=0
	save_failed=false
	if is_instance_valid(patron):
		patron.hide()
		patron.queue_free()
	patron=null
	hud_root.hide()
	direction.hide()
	model.reset()
	_props()

func near_station() -> bool:
	var feet:=player.position-WORK
	return active and not focused and not model.finished and absf(feet.x)<1.20 and feet.z>-.56 and feet.z<.68 and absf(feet.y)<.52

func enter_station() -> void:
	if not near_station(): return
	if account!=null and not _resume_online():
		online_problem="Cafe account connection is unavailable. Sign in and start a new shift."
		return
	focused=true
	lost_focus=false
	host._release_look()
	host.set_zone_modal(true)
	camera.make_current()
	host.get_node("WorldHUD").hide()
	direction.hide()
	back.show()
	cook=host.get("arena_avatar") as Node3D
	if is_instance_valid(cook):
		cook_rest=cook.transform
		cook_skin=_skeleton(cook)
		cook_arms=_arms(cook_skin)
	idle_cook_at=_work_spot()
	_pose_cook(idle_cook_at,_work_target(),0.0,Vector3.ZERO)
	point=point_for("pitcher" if station==RECIPE.LEMONADE else ("tomatoes" if at_soup else "butter"))
	stick=Vector2.ZERO
	a_down=false

func leave_station(force := false) -> void:
	if not focused or (handoff>0 and not force): return
	_pause_online()
	if is_instance_valid(cook): cook.transform=cook_rest
	cook=null
	cook_skin=null
	cook_arms.clear()
	focused=false
	_cancel()
	host.camera.make_current()
	host.get_node("WorldHUD").show()
	host.set_zone_modal(false)
	direction.visible=active and not model.finished
	back.hide()
	back.disabled=false
	cursor.hide()
	glow.hide()
	station_glow.hide()
	stick=Vector2.ZERO

func _next_dish() -> int:
	# Shuffle the menu, with combos less frequent than individual items.
	if order_bag.is_empty():
		order_bag.assign([RECIPE.TOAST,RECIPE.TOAST,RECIPE.SOUP,RECIPE.SOUP,RECIPE.LEMONADE,RECIPE.LEMONADE,RECIPE.COMBO])
		for i in range(order_bag.size()-1,0,-1):
			var j:=order_rng.randi_range(0,i)
			var swap:=order_bag[i]
			order_bag[i]=order_bag[j]
			order_bag[j]=swap
	return int(order_bag.pop_front())

func _new_customer() -> void:
	model.set_ticket(_next_dish() if account==null else RECIPE.TOAST)
	online_ticket=""
	online_order_ready=false
	online_deadline=0
	online_order_retry=0
	if is_instance_valid(patron):
		patron.hide()
		patron.queue_free()
	patron=Node3D.new()
	patron.name="CafeCustomer"
	add_child(patron)
	patron.position=TRAVEL[0]
	var look: Array=PATRONS[(model.served+model.missed)%PATRONS.size()]
	guest=AV.instantiate_neighbor(look[0],look[1])
	patron.add_child(guest)
	guest.scale=Vector3.ONE*2.40
	guest_skin=_skeleton(guest)
	guest_arms=_arms(guest_skin)
	anim=AV.animator(guest)
	order=_sign(patron,"",Vector3.UP*1.83,32,.009)
	route=1
	walking=Walk.ENTERING
	anim.play("walk",.15,GUEST_SPEED/(guest.scale.x*AV.GROUND_MOTION.WALK_SPEED))

func _walk(delta: float) -> void:
	if walking not in [Walk.ENTERING,Walk.LEAVING]: return
	var goal: Vector3=TRAVEL[route]
	var vector:=goal-patron.position
	if vector.length()>.013:
		patron.position=patron.position.move_toward(goal,delta*GUEST_SPEED)
		guest.rotation.y=lerp_angle(guest.rotation.y,atan2(vector.x,vector.z),1.0-exp(-delta*14.0))
	if patron.position.distance_to(goal)>.014: return
	if walking==Walk.ENTERING:
		route+=1
		if route>=TRAVEL.size():
			walking=Walk.ORDERING
			guest.rotation.y=PI
			anim.play("idle",.15)
			order.modulate=Color("#fff3ce")
			model.customer_since=model.time
			if account==null: _update_order_clock()
	else:
		route-=1
		if route<0:
			if model.finished:
				patron.hide()
				walking=Walk.DONE
			else: _new_customer()

func _leave_customer() -> void:
	if walking!=Walk.ORDERING: return
	walking=Walk.LEAVING
	route=TRAVEL.size()-2
	order.text=""
	anim.play("walk",.15,GUEST_SPEED/(guest.scale.x*AV.GROUND_MOTION.WALK_SPEED))

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		lost_focus=true
		if focused: _pause_online()
		_cancel()
		stick=Vector2.ZERO
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		lost_focus=false
		if focused: _resume_online()

func _process(delta: float) -> void:
	if not active or lost_focus: return
	_walk(delta)
	if account!=null:
		var now:=Time.get_ticks_msec()
		if not pending_serve.is_empty() and not save_failed and now>=serve_retry: _send_serve()
		if focused and walking==Walk.ORDERING and not online_order_ready and pending_serve.is_empty() and online_problem.is_empty() and now>=online_order_retry:
			if online_ticket.is_empty(): online_ticket=Crypto.new().generate_random_bytes(12).hex_encode()
			online_order_retry=now+1200
			account.cafe_command("order",online_shift,{"ticket":online_ticket})
		if online_order_ready and handoff<=0 and not model.ticket_closed:
			model.customer_since=model.time-(model.ticket_limit()-maxf(0.0,(online_deadline-now)/1000.0))
	if focused:
		var taking_order:=walking==Walk.ORDERING and handoff<=0 and (account==null or online_order_ready)
		var missed_before:int=model.missed
		if handoff>0 and not model.ticket_closed: model.customer_since+=delta
		model.tick(delta,taking_order)
		if model.missed>missed_before:
			_cancel()
			_leave_customer()
		elif taking_order: _update_order_clock()
	if handoff>0: _animate_serve(delta)
	elif focused:
		idle_cook_at=idle_cook_at.move_toward(_work_spot(),delta*4.4)
		_pose_cook(idle_cook_at,_work_target(),0.0,Vector3.ZERO)
	flip=maxf(0,flip-delta)
	if focused and stick.length()>.18:
		point=(point+stick.limit_length()*delta*760).clamp(Vector2.ZERO,get_viewport().get_visible_rect().size)
		cursor.show()
		cursor.position=point-Vector2(10,23)
		if not held.is_empty(): _carry()
	_props()
	_status()

func _update_order_clock() -> void:
	var seconds:=ceili(model.patience()*model.ticket_limit())
	var remaining: int=model.ticket & ~model.delivered
	var label: String={RECIPE.TOAST:"Grilled cheese",RECIPE.SOUP:"Tomato soup",RECIPE.COMBO:"Grilled cheese + tomato soup",RECIPE.LEMONADE:"Lemonade"}.get(remaining,"")
	order.text=("%s\n%ds" if remaining==RECIPE.COMBO else "%s, please!  %ds") % [label,seconds]
	order.modulate=Color("#ff9b77") if seconds<=10 else Color("#fff3ce")

func _pose_cook(at: Vector3, look: Vector3, reach: float, tray: Vector3) -> void:
	if not is_instance_valid(cook): return
	cook.show() # Work camera is independent of the walking camera's tight-view visibility.
	cook.global_position=to_global(at)+Vector3.UP*player.position.y
	var facing:=look-at
	if Vector2(facing.x,facing.z).length_squared()>.001:
		cook.global_rotation=Vector3(0,atan2(facing.x,facing.z),0)
	_reach_for(cook_skin,cook_arms,cook,reach,tray)

func _skeleton(actor: Node3D) -> Skeleton3D:
	var rigs:=actor.find_children("*","Skeleton3D",true,false)
	return rigs.front() as Skeleton3D if not rigs.is_empty() else null

func _arms(rig: Skeleton3D) -> Array[int]:
	var indices: Array[int]=[]
	if is_instance_valid(rig):
		for arm_name in ["arm-left","arm-right"]:
			var idx:=rig.find_bone(arm_name)
			if idx>=0: indices.append(idx)
	return indices

func _reach_for(rig: Skeleton3D, arms: Array[int], actor: Node3D, reach: float, tray: Vector3) -> void:
	if not is_instance_valid(rig) or arms.size()!=2 or reach<=0: return
	var torso:=rig.get_bone_parent(arms[0])
	if torso>=0:
		var torso_rest:=rig.get_bone_rest(torso).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(torso,torso_rest*Quaternion(Vector3.RIGHT,.20*reach))
	for i in 2:
		var bone:=arms[i]
		var parent_pose:=rig.get_bone_global_pose(rig.get_bone_parent(bone))
		var rest:=rig.get_bone_rest(bone)
		var to_arm:Transform3D=(rig.global_transform*parent_pose).affine_inverse()
		var side:=actor.global_basis.x.normalized()*(.20 if i==0 else -.20)
		var aim:Vector3=to_arm*(to_global(tray)+side)-rest.origin
		var arm_pose:=Quaternion(Vector3.DOWN,aim.normalized()) if aim.length_squared()>.0001 else Quaternion.IDENTITY
		rig.set_bone_pose_rotation(bone,rest.basis.get_rotation_quaternion().slerp(arm_pose,reach))

func _work_spot() -> Vector3:
	if station==RECIPE.LEMONADE: return DRINK_WORK
	return SOUP_WORK if at_soup else WORK

func _work_target() -> Vector3:
	if station==RECIPE.LEMONADE: return SET.pitcher
	return SET.pot if at_soup else SET.skillet

func _meal_home() -> Vector3:
	if station==RECIPE.LEMONADE: return SET.glass
	return SET.soup_bowl if at_soup else SET.plate

func _animate_serve(delta: float) -> void:
	var before:=handoff
	handoff=minf(SERVE_TIME,handoff+delta*(.54 if handoff_dish==RECIPE.LEMONADE else (.68 if handoff_dish==RECIPE.SOUP else 1.0)))
	var workstation:=_work_spot()
	var appliance:=_work_target()
	var pickup:=DRINK_PICK_UP if handoff_dish==RECIPE.LEMONADE else (SOUP_PICK_UP if handoff_dish==RECIPE.SOUP else PICK_UP)
	var meal_home:=_meal_home()
	var stance:=idle_cook_at
	var facing:=appliance
	var reach:=0.0
	if handoff<PICK_TIME:
		var eased:=smoothstep(0.0,PICK_TIME,handoff)
		stance=idle_cook_at.lerp(pickup,eased)
		facing=appliance.lerp(meal_home,eased)
		tray_at=meal_home
		reach=eased
	elif handoff<TURN_TIME:
		var eased:=smoothstep(PICK_TIME,TURN_TIME,handoff)
		stance=pickup.lerp(SET_DOWN,eased)
		# Swing across the aisle to turn rather than interpolating through a zero heading.
		var pick_yaw:=atan2(meal_home.x-pickup.x,meal_home.z-pickup.z)
		var yaw:=lerp_angle(pick_yaw,0.0,eased)
		var forward:=Vector3(sin(yaw),0,cos(yaw))
		facing=stance+forward
		var grip:=stance+forward*.48+Vector3.UP*1.03
		var pickup_grip:=pickup+Vector3(sin(pick_yaw)*.48,1.03,cos(pick_yaw)*.48)
		tray_at=grip+(meal_home-pickup_grip)*(1.0-eased)+Vector3.UP*(sin(eased*PI)*.12)
		reach=1.0
	elif handoff<PAY_TIME:
		stance=SET_DOWN
		facing=PASS
		var eased:=smoothstep(TURN_TIME,PAY_TIME,handoff)
		tray_at=(SET_DOWN+Vector3(0,1.03,.48)).lerp(PASS,eased)
		reach=1.0
	else:
		if before<PAY_TIME:
			var served_dish: bool=model.serve_dish(handoff_dish)
			if served_dish and account!=null:
				pending_serve={"ticket":online_ticket,"dish":handoff_dish}
				serve_attempts=0
				_send_serve()
			if served_dish and model.ticket_closed:
				for dish in [RECIPE.TOAST,RECIPE.SOUP,RECIPE.LEMONADE]:
					if (model.delivered & dish)!=0: learned_recipes[_recipe_id(dish)]=true
				if account==null: _settle()
				order.text="Thanks!"
				order.modulate=Color("#fff3ce")
			elif not model.ticket_closed: _update_order_clock()
		var eased:=smoothstep(PAY_TIME,SERVE_TIME,handoff)
		stance=SET_DOWN.lerp(workstation,eased)
		var angle:=lerp_angle(0.0,atan2(appliance.x-workstation.x,appliance.z-workstation.z),eased)
		facing=stance+Vector3(sin(angle),0,cos(angle))
		tray_at=PASS.lerp(Vector3(PASS.x,1.05,-2.98),smoothstep(PAY_TIME,PAY_TIME+.34,handoff))
		reach=1.0-smoothstep(PAY_TIME,PAY_TIME+.19,handoff)
	_pose_cook(stance,facing,reach,Vector3(PASS.x,tray_at.y,minf(tray_at.z,PASS.z)))
	if handoff>TURN_TIME and is_instance_valid(guest):
		_reach_for(guest_skin,guest_arms,guest,smoothstep(TURN_TIME,PAY_TIME,handoff),tray_at)
	if handoff>=SERVE_TIME:
		idle_cook_at=workstation
		handoff=0.0
		back.disabled=false
		if model.ticket_closed: _leave_customer()
		else: _update_order_clock()

func _recipe_id(dish: int) -> String:
	if dish==RECIPE.LEMONADE: return "lemonade"
	return "tomato_soup" if dish==RECIPE.SOUP else "grilled_cheese"

func _pause_online() -> void:
	if account!=null and active and online_paused_at==0 and account.cafe_command("pause",online_shift):
		online_paused_at=Time.get_ticks_msec()

func _resume_online() -> bool:
	if account==null or not active: return true
	if not account.cafe_command("start",online_shift): return false
	if online_paused_at>0:
		if online_deadline>0: online_deadline+=Time.get_ticks_msec()-online_paused_at
		online_paused_at=0
	return true

func _send_serve() -> void:
	if pending_serve.is_empty(): return
	if serve_attempts>=5:
		save_failed=true
		return
	serve_attempts+=1
	serve_retry=Time.get_ticks_msec()+1200
	account.cafe_command("serve",online_shift,pending_serve)

func _online_reply(message: Dictionary) -> void:
	if not active or message.get("shift")!=online_shift: return
	match message.operation:
		"order":
			if message.ticket!=online_ticket or online_order_ready or walking!=Walk.ORDERING: return
			if message.ok:
				model.set_ticket(int(message.kind))
				online_order_ready=true
				online_deadline=Time.get_ticks_msec()+int(message.remainingMs)
				if online_paused_at>0: online_paused_at=Time.get_ticks_msec()
				model.customer_since=model.time
				_update_order_clock()
			elif not message.get("retry",false): online_problem=str(message.error)
		"serve":
			if pending_serve.is_empty() or message.ticket!=pending_serve.ticket or int(message.dish)!=pending_serve.dish: return
			if message.ok:
				if message.complete:
					paid_stars+=int(message.earned)
					var profile: RefCounted=host.get("profile")
					if profile!=null: profile.save_cafe_progress(learned_recipes,0)
				pending_serve.clear()
				save_failed=false
			elif not message.get("retry",false):
				pending_serve.clear()
				save_failed=false
				online_problem=str(message.error)+" End the shift to try again."
		"start","prep":
			if not message.ok and not message.get("retry",false): online_problem=str(message.error)

func _settle() -> void:
	if account!=null:
		if not pending_serve.is_empty():
			save_failed=false
			serve_attempts=0
			_send_serve()
		return
	if not active or model.earned_stars<=settled_earnings: return
	var profile: RefCounted=host.get("profile")
	if profile==null: return
	var reward: int=(model.earned_stars-settled_earnings) if pays_stars else 0
	var before: int=profile.get_stars()
	# Credit the same local wallet used by other jobs, without exceeding its limit.
	var amount := mini(reward,9007199254740991-before)
	if profile.save_cafe_progress(learned_recipes,amount):
		settled_earnings=model.earned_stars
		paid_stars+=amount
		save_failed=false
	else: save_failed=true

func _status() -> void:
	banner.text="Sunny Cafe  |  %d served   %d missed" % [model.served,model.missed]
	if pays_stars: banner.text+="   |   +%d Stars" % paid_stars
	if not online_problem.is_empty(): steps.text=online_problem
	elif save_failed: steps.text="Couldn't confirm your Stars. Talk to the barista to retry."
	elif not focused: steps.text="Walk around the right end of the counter, then use the marked prep station."
	elif handoff>0: steps.text="Serving your customer..."
	elif at_soup: steps.text=""
	elif station==RECIPE.LEMONADE:
		steps.text="Click or tap the glass to serve" if _can_serve_order() else ""
	elif walking!=Walk.ORDERING: steps.text="Waiting for the next customer..."
	elif model.stage==RECIPE.PLATED and model.needs(RECIPE.TOAST): steps.text="Click or tap the plate to serve   |   Controller: aim and tap A"
	elif not model.needs(RECIPE.TOAST): steps.text=""
	else:
		steps.text=(model.notice if not model.notice.is_empty() else model.hint())+"\nDrag with mouse or touch   |   Controller: hold A and move"

func _place(id: String, at: Vector3, see: bool) -> void:
	var prop:Node3D=assets[id]
	if prop==carried: return
	prop.position=at
	prop.visible=see

func _props() -> void:
	var state:int=model.stage
	var in_pan:bool=state in [RECIPE.SIDE_ONE,RECIPE.SIDE_TWO,RECIPE.BURNT]
	var prep:bool=state==RECIPE.PREP
	var serving_toast:bool=handoff>0 and handoff_dish==RECIPE.TOAST
	var serving_soup:bool=handoff>0 and handoff_dish==RECIPE.SOUP
	var serving_lemonade:bool=handoff>0 and handoff_dish==RECIPE.LEMONADE
	_place("Bread",SET.lid,active)
	_place("BottomBread",SET.board+Vector3.UP*.062,active and prep)
	_place("ButterSpread",SET.board+Vector3.UP*.119,active and prep and model.buttered)
	_place("FillCheese",SET.board+Vector3.UP*.127,active and prep and model.cheese)
	_place("Butter",SET.butter,active)
	_place("Cheese",SET.cheese,active)
	_place("Spatula",SET.spatula,true)
	var raw_at:Vector3=SET.board+Vector3.UP*.06 if state==RECIPE.RAW else SET.skillet+Vector3.UP*.051
	var raw_pan:bool=state==RECIPE.SIDE_ONE and not model.golden()
	_place("RawSandwich",raw_at,active and (state==RECIPE.RAW or raw_pan))
	var toast_at:Vector3=(tray_at if serving_toast else SET.plate)+Vector3.UP*.043
	if in_pan: toast_at=SET.skillet+Vector3.UP*(.054+sin((1.0-flip/.38)*PI)*.28)
	assets.ToastSandwich.rotation.x=flip/.38*TAU
	_place("ToastSandwich",toast_at,active and (serving_toast or state==RECIPE.PLATED or state==RECIPE.SIDE_TWO or (state==RECIPE.SIDE_ONE and not raw_pan)))
	_place("OverdoneSandwich",SET.skillet+Vector3.UP*.055,active and state==RECIPE.BURNT)
	_place("Plate",tray_at if serving_toast else SET.plate,true)
	var soup_bowl_at: Vector3=tray_at if serving_soup else SET.soup_bowl
	_place("TomatoBowl",SET.tomatoes,active and model.can_start_soup())
	_place("Ladle",SET.ladle,true)
	var simmering: bool=model.soup_started>=0.0
	var pot_level:=.09+float(model.soup_portions)*.043
	var simmer_motion:=sin(model.time*11.0)*.009 if simmering else 0.0
	_place("PotSoup",SET.pot+Vector3.UP*((.16 if simmering else pot_level)+simmer_motion),active and (simmering or model.soup_ready()))
	_place("SoupBowl",soup_bowl_at,true)
	_place("BowlSoup",soup_bowl_at+Vector3.UP*.13,active and (model.soup_bowled or serving_soup))
	var glass_at: Vector3=tray_at if serving_lemonade else SET.glass
	_place("LemonPitcher",SET.pitcher,true)
	_place("LemonGlass",glass_at,true)
	_place("GlassLemonade",glass_at,active and (model.glass_full or serving_lemonade))
	var hot:bool=active and in_pan and state!=RECIPE.BURNT
	var overdone: bool=state==RECIPE.BURNT
	var warning:=_update_pan_smoke(overdone)
	cook_hint.text=("Flip now!" if state==RECIPE.SIDE_ONE else "Plate now!") if warning else (("Golden! Flip." if state==RECIPE.SIDE_ONE else "Golden! Plate.") if model.golden() else ("Cooking..." if hot else ("Burnt! Scrap it." if overdone else "")))
	cook_hint.modulate=Color("#ff9b77") if warning or overdone else Color("#fff3ce")
	cook_hint.visible=focused and not cook_hint.text.is_empty()
	glow.visible=false
	var show_guides: bool=focused and handoff<=0 and not learned_recipes.has(_recipe_id(station))
	station_glow.visible=show_guides
	station_glow.position=_work_target()+Vector3.UP*.12
	if show_guides and not model.finished:
		var e:Array=model.soup_expected() if at_soup else model.expected()
		if station==RECIPE.LEMONADE: e=["lemon_meal","serve"] if model.glass_full else ["pitcher","glass"]
		if not e.is_empty():
			var ready:bool=station!=RECIPE.TOAST or state not in [RECIPE.SIDE_ONE,RECIPE.SIDE_TWO] or model.golden()
			if e[1]=="serve": ready=_can_serve_order()
			glow.visible=(held.is_empty() and ready) or held==e[0]
			glow.position=marker(e[0] if held.is_empty() else e[1])+Vector3.DOWN*.047

func marker(id: String) -> Vector3:
	if id=="sandwich": return assets[_asset_id(id)].position+Vector3.UP*.082
	if id=="plated": return SET.plate+Vector3.UP*.097
	if id=="soup_meal": return SET.soup_bowl+Vector3.UP*.16
	if id=="lemon_meal": return SET.glass+Vector3.UP*.18
	if id=="pitcher": return SET.pitcher+Vector3.UP*.20
	return SET.get(id,SET.board)+Vector3.UP*.078

func point_for(id: String) -> Vector2:
	return camera.unproject_position(to_global(marker(id)))

func _asset_id(id: String) -> String:
	match id:
		"butter": return "Butter"
		"cheese": return "Cheese"
		"lid": return "Bread"
		"spatula": return "Spatula"
		"tomatoes": return "TomatoBowl"
		"ladle": return "Ladle"
		"pitcher": return "LemonPitcher"
		"sandwich":
			if model.stage==RECIPE.BURNT: return "OverdoneSandwich"
			if model.stage==RECIPE.RAW or (model.stage==RECIPE.SIDE_ONE and not model.golden()): return "RawSandwich"
			return "ToastSandwich"
	return ""

func _can_hold(id: String) -> bool:
	if station==RECIPE.LEMONADE: return id=="pitcher" and not model.glass_full
	if at_soup:
		return (id=="tomatoes" and model.can_start_soup()) or (id=="ladle" and model.soup_ready() and not model.soup_bowled)
	match id:
		"butter": return model.stage==RECIPE.PREP and not model.buttered
		"cheese": return model.stage==RECIPE.PREP and not model.cheese
		"lid": return model.stage==RECIPE.PREP
		"spatula": return model.stage==RECIPE.SIDE_ONE
		"sandwich": return model.stage in [RECIPE.RAW,RECIPE.SIDE_TWO,RECIPE.BURNT]
	return false

func _nearest(ids: Array, radius: float, sources := false) -> String:
	var choice:=""
	var best:=radius
	for id: String in ids:
		if sources and not _can_hold(id): continue
		var d:=point_for(id).distance_to(point)
		if d<best:
			best=d
			choice=id
	return choice

func _begin() -> void:
	if save_failed or not pending_serve.is_empty() or not online_problem.is_empty() or model.finished or handoff>0 or lost_focus: return
	if _can_serve_order() and _over_plate():
		plate_pressed=true
		plate_press_at=point
		return
	var tap_target:=_station_at_cursor()
	if not tap_target.is_empty() and _dish_for_station(tap_target)!=station:
		station_pressed=tap_target
		plate_press_at=point
		return
	held=_nearest(SOURCE,clampf(get_viewport().get_visible_rect().size.x*.048,29,59),true)
	if held.is_empty(): return
	carried=assets[_asset_id(held)]
	model.notice=""
	_carry()

func _carry() -> void:
	if not is_instance_valid(carried): return
	var hit:Variant=Plane(Vector3.UP,1.49).intersects_ray(camera.project_ray_origin(point),camera.project_ray_normal(point))
	if hit==null: return
	carried.global_position=hit

func _station_at_cursor() -> String:
	return _nearest(["pot","skillet","pitcher"],clampf(get_viewport().get_visible_rect().size.x*.049,28,59))

func _dish_for_station(target: String) -> int:
	if target=="pitcher": return RECIPE.LEMONADE
	return RECIPE.SOUP if target=="pot" else RECIPE.TOAST

func _can_serve_order() -> bool:
	return walking==Walk.ORDERING and (account==null or online_order_ready) and model.patience()>0.0 and model.ready_to_serve(station)

func _over_plate() -> bool:
	return point.distance_to(point_for("lemon_meal" if station==RECIPE.LEMONADE else ("soup_meal" if at_soup else "plated")))<=clampf(get_viewport().get_visible_rect().size.x*.046,28,55)

func _drop() -> void:
	if not station_pressed.is_empty() and _station_at_cursor()==station_pressed and point.distance_to(plate_press_at)<20.0:
		station=_dish_for_station(station_pressed)
		model.notice=""
	if plate_pressed and focused and not save_failed and handoff==0 and _can_serve_order() and _over_plate() and point.distance_to(plate_press_at)<20.0:
		handoff_dish=station
		tray_at=_meal_home()
		handoff=.001
		back.disabled=true
	if not held.is_empty() and handoff<=0:
		var target:=_nearest(TARGET,clampf(get_viewport().get_visible_rect().size.x*.060,37,72))
		var placed:=false
		if station==RECIPE.LEMONADE: placed=model.pour_lemonade(held,target)
		elif at_soup: placed=model.soup_drop(held,target)
		else:
			placed=model.drop(held,target)
			if placed and held=="spatula": flip=.38
		if placed and account!=null and not account.cafe_command("prep",online_shift,{"source":held,"target":target}):
			online_problem="Cafe account connection was lost. Start a fresh shift."
	_cancel()
	_props()

func _cancel() -> void:
	plate_pressed=false
	station_pressed=""
	held=""
	carried=null
	mouse=false
	finger=-1

func handle(event: InputEvent) -> bool:
	if not focused: return false
	if event is InputEventScreenTouch:
		if event.pressed and finger<0 and not mouse:
			if back.get_global_rect().has_point(event.position): return false
			finger=event.index
			point=event.position
			cursor.hide()
			_begin()
		elif event.index==finger and not event.pressed:
			point=event.position
			if event.canceled: _cancel()
			else: _drop()
		return true
	if event is InputEventScreenDrag:
		if event.index==finger:
			point=event.position
			_carry()
		return true
	if event is InputEventMouse:
		if event.device==-1 or finger>=0:
			return mouse or finger>=0 or not back.get_global_rect().has_point(event.position)
		if not mouse and held.is_empty() and back.get_global_rect().has_point(event.position): return false
		cursor.hide()
		point=event.position
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse=true
				_begin()
			elif mouse: _drop()
		elif event is InputEventMouseMotion: _carry()
		return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if pad<0: pad=event.device
		if event.device==pad:
			if event.axis==JOY_AXIS_LEFT_X: stick.x=event.axis_value
			else: stick.y=event.axis_value
		return true
	if event is InputEventJoypadButton:
		if pad<0: pad=event.device
		if event.device!=pad: return true
		if event.button_index==JOY_BUTTON_A and event.pressed!=a_down:
			a_down=event.pressed
			if a_down: _begin()
			else: _drop()
		elif event.button_index==JOY_BUTTON_B and event.pressed: leave_station()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ESCAPE,KEY_E]: leave_station()
		return true
	return false

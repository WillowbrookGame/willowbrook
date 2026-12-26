extends Node3D
## One little world at a time. Physics stays local, family snapshots only
## show nearby players, their rides, the garden visitor and village plots.
const World := preload("world.gd")
const PLAN := World.PLAN
const Rail := World.Express
var pulse := 0.
var spark := 0.
var grace := 0.
var run_time := 0.
var running := false
var finished := false
var faults := 0
var records := {}
var medal := ""
const PAR := [40.,19.,35.,29.,32.]
const Craft := World.Craft
const P := World.P
const Ray := World.RAY
const Player := preload("res://game/player.gd")
const Looks := preload("res://game/avatars/catalog.gd")
const Pad := preload("res://game/gamepad_state.gd")
const Fit := preload("res://game/hud_fit.gd")
const Travel := preload("res://game/travel/transition.gd")
const MATERIALS := [6,5,7,8]
const STEPS := ["Matchstick walls","Leaf roof","Bottle-cap turret","Button clock"]
const START := Vector3(0,.1,9)
const FIXED := 4096
var area := 0
var world: World
var player := Player.new()
var camera := Camera3D.new()
var air := Environment.new()
var avatar: Node3D
var anim: AnimationPlayer
var session: Node
var profile: RefCounted
var hud := preload("hud.gd").new()
var fx := preload("res://game/balloon_climb/effects.gd").new()
var pad := Pad.new()
var touch := preload("res://game/touch_router.gd").new()
var lite := false
var original_scale := 1.
var arrival := {}
var facing := 0.
var ride := 0
var model: Node3D
var giant: Node3D
var giant_goal := Vector3.ZERO
var giant_alias := ""
var giant_clock := 0.
var invited := ""
var bell_until := 0
var inactive := false
var modal := false
var exiting := false
var held := false
var wait_save := .0
var bits := 0
var home := 0
var paint := 0
var clock := 0.
var anchor := START
var silk := -1.
var sugar := 0
var sugar_order: Array[int]=[]
var lap := 0.
var wind := 0.
var lights := 0
var swarm := preload("glowbugs.gd").new()
var boost := 0.
var launched := 0.
var damp := 0.
var storm := false
var pancakes := false
var surf := 0
var chase := false
var escaped := false
var gates := 0
var landed := false
var lift := 0.
var aim := Vector3.ZERO
var action := {}
var save_failed := false
var _guide := Vector3.ZERO
var _slots := {}
var _loaded := false

func _ready() -> void:
	var tree := get_tree()
	arrival=tree.get_meta("tiny_arrival",{})
	if tree.has_meta("tiny_arrival"): tree.remove_meta("tiny_arrival")
	lite=OS.has_feature("web") and JavaScriptBridge.eval("window.willowbrookLite===true",true)
	session=get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	original_scale=get_viewport().scaling_3d_scale
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if not OS.has_feature("web"):
		if not tree.has_meta("willowbrook_profile"):
			tree.set_meta("willowbrook_profile",preload("res://game/progression/profile.gd").new(tree.get_meta("willowbrook_save_override","user://willowbrook_profile.cfg")))
		profile=tree.get_meta("willowbrook_profile")
		var saved: Dictionary=profile.snapshot().get("tiny",{})
		bits=clampi(int(saved.get("bits",0)),0,8191)
		home=clampi(int(saved.get("home",0)),0,4)
		paint=clampi(int(saved.get("paint",0)),0,5)
		_loaded=true
	var sky := WorldEnvironment.new()
	air.background_mode=Environment.BG_COLOR
	air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color=P.SNOW
	air.ambient_light_energy=.82
	sky.environment=air
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-43,-28,0)
	sun.light_energy=.58
	sun.shadow_enabled=false
	add_child(sun)
	add_child(camera)
	camera.current=true
	camera.near=.13
	camera.far=82.
	add_child(fx)
	add_child(swarm)
	player.world_bounds=Vector2(16,102)
	player.world_walk_scale=6.4/Player.WORLD_WALK_SPEED
	player.jump_enabled=true
	player.floor_snap_length=.18
	player.process_physics_priority=-10
	player.flight_horizontal=_steer
	player.flight_step=_vertical
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height=1.54
	shape.radius=.315
	collider.shape=shape
	collider.position.y=.78
	player.add_child(collider)
	add_child(player)
	avatar=Looks.instantiate_player(arrival.get("character",Looks.DEFAULT),Looks.Activity.LAND,arrival.get("style","-----"))
	avatar.name="ArenaAvatar"
	player.add_child(avatar)
	avatar.scale=Vector3.ONE*2.5
	avatar.rotation.y=PI
	anim=Looks.animator(avatar)
	anim.play("idle")
	var shadow := preload("res://game/skyhill/ground_shadow.gd").new()
	shadow.subject=Marker3D.new()
	shadow.subject.position.y=.16
	player.add_child(shadow.subject)
	add_child(shadow)
	(shadow.mesh as PlaneMesh).size=Vector2.ONE*.98
	add_child(hud)
	hud.setup(self)
	touch.configure(hud,player,hud.jump,jump,hud.stick)
	get_viewport().size_changed.connect(_fit)
	get_window().focus_exited.connect(_focus.bind(false))
	get_window().focus_entered.connect(_focus.bind(true))
	Input.joy_connection_changed.connect(_connect_pad)
	pad.follow_connected()
	visit(0)
	if session: session.bind_zone("tiny",self,player,hud)
	_fit()
	if not arrival.get("portable",false) and bits==0: hud.open("intro")
	_lock()

func _fit() -> void:
	var size := get_window().size
	var limit := sqrt((1050000. if lite else 1850000.)/maxf(1.,size.x*size.y))
	get_viewport().scaling_3d_scale=minf(original_scale,maxf(.5,limit))
	camera.fov=57. if size.x>=size.y else 75.
	hud.fit()

func visit(id: int) -> void:
	if world:
		remove_child(world)
		world.queue_free()
	if giant: giant.queue_free()
	giant=null
	giant_alias=""
	area=id
	air.background_color=World.AIR[id]
	world=World.new()
	add_child(world)
	world.build(id,lite)
	_slots.clear()
	if area==5 and not OS.has_feature("web"): _local_lot()
	run_time=0.
	running=false
	finished=false
	medal=""
	faults=0
	pulse=0.
	spark=0.
	grace=0.
	sugar=0
	sugar_order.clear()
	lap=0.
	wind=0.
	lights=0
	pancakes=false
	surf=0
	gates=0
	landed=false
	chase=false
	escaped=false
	anchor=START
	hud.page=""
	_reset()
	hud.flash(PLAN.data.areas[area],1.25)
	_lock()

func _local_lot() -> void:
	world.rebuild([{"name":"Home","self":true,"home":home,"paint":paint}])

func _reset() -> void:
	_clear()
	_mount(0)
	silk=-1
	avatar.rotation.z=0.
	if world.express: world.express.park()
	world.hazards.restart()
	if area==3 and anchor.z> -28.:
		lap=0.
		gates=0
	if area==2 and anchor.z> -51.:
		surf=0
	if area==3: wind=0.
	launched=0
	lift=0
	damp=0
	boost=0
	held=false
	facing=0
	chase=false
	if world.cleaner: world.cleaner.position=Vector3(7,0,-54)
	player.velocity=Vector3.ZERO
	player.position=anchor
	player.reset_physics_interpolation()
	aim=anchor
	action={}
	_follow(1.)
	_lock()

func retry(msg:="Back to the trail") -> void:
	if _blocked(): return
	if not finished: faults+=1
	pulse=.47
	_reset()
	fx.play("reset",player.position,P.MINT)
	hud.flash(msg)

func _connect_pad(id: int,on: bool) -> void:
	if not on: pad.detach_device(id)
	pad.follow_connected()
	_clear()

func _clear() -> void:
	held=false
	touch.reset()
	pad.suspend()
	player.gamepad_motion=Vector2.ZERO
	player.held.clear()
	player.jump_buffer=0

func _focus(on: bool) -> void:
	inactive=not on
	_clear()
	_lock()

func set_zone_modal(active: bool) -> void:
	modal=active
	_clear()
	_lock()

func can_open_network_menu() -> bool:
	return not _blocked()

func _blocked() -> bool:
	return modal or inactive or exiting or hud.page!=""

func _lock() -> void:
	player.set_physics_process(not _blocked() and silk<0)
	player.movement_locked=_blocked() or silk>=0
	hud.locked(_blocked())
	if session: session.set_zone_book_open(self,hud.page!="")

func _input(event: InputEvent) -> void:
	if not is_node_ready(): return
	if touch.route(event,modal or inactive or exiting):
		get_viewport().set_input_as_handled()
		return
	var key := 0
	var joy := -1
	if event is InputEventKey and not event.echo:
		if event.physical_keycode==KEY_SPACE and not event.pressed: held=false
		if event.pressed: key=event.physical_keycode
	if event is InputEventJoypadButton and event.pressed: joy=event.button_index
	var press := pad.update(event,_blocked()) if Pad.accepts(event) else ""
	if modal or inactive or exiting: return
	if hud.page!="":
		if hud.navigate(key,joy): get_viewport().set_input_as_handled()
		return
	if key==KEY_SPACE or press=="jump":
		held=key==KEY_SPACE
		jump()
	elif key==KEY_E or press=="interact": interact()
	elif key==KEY_R or joy==JOY_BUTTON_Y: retry()
	elif key==KEY_TAB or key==KEY_ESCAPE or joy==JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		hud.open("map")

func _mount(kind: int) -> void:
	if model: model.queue_free()
	model=null
	ride=kind
	world.mount_changed(kind)
	if ride: model=Craft.mount(player,ride,world.studio)
	avatar.position.y=Craft.LEVEL[ride]
	avatar.rotation.z=0.
	boost=0.

func jump() -> void:
	if _blocked() or silk>=0: return
	if ride in [1,4,5] and boost<=0.:
		boost=.75
		fx.play("spring",player.position,P.GOLD)
	if ride==3: lift=.41
	if ride not in [1,4,5]: player.request_jump()

func _vertical(dt: float,v: float) -> float:
	if launched>0.:
		var pending := launched
		launched=0
		return pending
	if ride==3:
		var climb := held or touch.jump_held or pad.jump_held() or lift>0
		return move_toward(player.velocity.y,5.7 if climb and player.position.y<9. else -2.8,24.*dt)
	if ride==6:
		var remain:=maxf(.1,-71.-player.position.z)
		return maxf(v,-clampf(player.position.y*6.23/remain,1.25,3.1))
	if ride==2 and is_equal_approx(v,Player.JUMP_SPEED): return 15.8
	if ride==4: return -.4
	return v

func _steer(motion: Vector2,horizontal: Vector3) -> Vector3:
	var speed: float=[1.,1.53,1.17,1.47,1.18,1.84,1.17][ride]
	if boost>0.: speed*=1.48
	if damp>0.: speed*=.68
	var v := horizontal*speed
	if ride==1 and boost>.12 and motion.length()<.18:
		v=Vector3.FORWARD.rotated(Vector3.UP,facing)*11.
	if ride in [4,5]:
		var old := Vector3(player.velocity.x,0,player.velocity.z)
		v=old.lerp(v,.123 if ride==4 else .154)
		if ride==4 and player.position.z< -26: v+=Vector3(.18*sin(clock*2),0,-.17)
	if ride==6:
		v.z=-6.23+motion.y*1.6
		v.x+=wind
	return v

func _physics_process(dt: float) -> void:
	if _blocked(): return
	clock+=dt
	pulse=maxf(0.,pulse-dt)
	grace=maxf(0.,grace-dt)
	spark=maxf(0.,spark-dt)
	if player.active or ride!=0 or silk>=0: running=true
	if running and not finished and area<5: run_time+=dt
	boost=maxf(0.,boost-dt)
	lift=maxf(0.,lift-dt)
	damp=maxf(0.,damp-dt)
	wait_save=maxf(0.,wait_save-dt)
	if not _loaded and OS.has_feature("web") and session.admitted and clock>4.:
		hud.flash("Waiting for the tiny world server",1.)
	player.gamepad_motion=pad.walking_motion()
	if silk>=0: _slide(dt)
	else:
		var border := 8.36 if area==3 else 11.35
		player.position.x=clampf(player.position.x,-border,border)
		player.position.z=clampf(player.position.z,world.end,11.)
		if player.position.y< -2.5:
			retry("Caught by a dust bunny!")
			return
		_challenge(dt)
		if player.is_on_floor() and ride==0 and (held or touch.jump_held or pad.jump_held()): player.request_jump()
		_find_items()
		action=_prompt()
	var v := player.velocity
	if Vector2(v.x,v.z).length_squared()>.17: facing=lerp_angle(facing,atan2(-v.x,-v.z),minf(1.,dt*13.))
	avatar.rotation.y=PI+facing
	if model:
		model.rotation.y=facing
		Craft.animate(model,ride,clock,player.active,v.y,boost)
		if ride in [1,2,3]:
			var bank := clampf(-v.x*.016,-.22,.22) if ride==3 else 0.
			model.rotation.z+=bank
			avatar.rotation.z=-bank*.69
			avatar.position.y=Craft.LEVEL[ride]+.043*sin(clock*3.53)+(.077*absf(sin(clock*(12. if ride==2 else 18.))) if player.active else 0.)
			if ride==3: avatar.position.y+=.14+.093*sin(clock*5.)
			if ride==2: avatar.position.y+=clampf(v.y/46.,-.125,.19)
	var clip := "walk" if player.active else "idle"
	if not player.is_on_floor(): clip="jump" if v.y>0 else "fall"
	if ride: clip="idle" if ride in [4,6] or not anim.has_animation("sit") else "sit"
	if silk>=0: clip="idle"
	clip=Looks.GROUND_MOTION.prepare(avatar,anim,clip,v,dt)
	if anim.current_animation!=clip and anim.has_animation(clip): anim.play(clip,.11)
	_follow(dt)
	if giant: _giant_step(dt)
	swarm.follow(player.position+Vector3.UP*avatar.position.y,clock,dt,area==5 or (finished and not player.active))

func _process(dt: float) -> void:
	if _blocked(): return
	world.animated(clock,dt,player.position,bits,ride,storm,finished)
	hud.update_play(dt,objective(),action.get("words",""),_guide)

func _follow(dt: float) -> void:
	var p := player.position
	world.level_mat.set_shader_parameter("subject",p)
	if world.studio.halo: world.studio.halo.set_shader_parameter("subject",p)
	world.studio.glaze.set_shader_parameter("subject",p)
	world.studio.breeze.set_shader_parameter("subject",p)
	aim=aim.lerp(p,1.-exp(-dt*12.))
	var rush := ride in [4,5,6] or chase or silk>=0
	var h := 6.8 if rush else 5.24
	if area==3 and p.z> -26: h=4.25 if not rush else 5.2
	if area==0 and not rush and ride==0: h=4.36
	var offset := Vector3(0,h,10. if rush else 8.23)
	if ride==6: offset=Vector3(0,4.44,10.)
	if chase: offset=Vector3(0,10,12.3)
	if silk>=0:
		offset=Vector3(-.36,3.02,8.62)
		aim.x=lerpf(aim.x,Rail.cable(world.express.along).x,.68)
	if ride==3: offset=Vector3(0,4.5,9.2)
	if area==4 and lights<3 and p.z<1.: offset=Vector3(0,7.24,10.22)
	var target_fov:=57. if get_window().size.x>=get_window().size.y else 75.
	if boost>.08 or silk>=0: target_fov+=5.
	camera.fov=lerpf(camera.fov,target_fov,1.-exp(-dt*7.))
	if dt>=1.: camera.position=aim+offset
	else: camera.position=camera.position.lerp(aim+offset,1.-exp(-dt*16.))
	if silk>=0:
		camera.look_at(aim+Vector3(0,1.17,-4.24))
		camera.rotate_object_local(Vector3.BACK,world.express.swing*.048)
		return
	if area==4 and lights<3 and p.z<1.:
		camera.look_at(aim+Vector3(0,1.22,-4.54))
		return
	camera.look_at(aim+Vector3(0,1.33 if area in [0,3] and h<5. else .96,-2.88 if not chase else -.2))

func _slide(dt: float) -> void:
	var line:=world.express
	var axis:=player.analog_motion().x
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): axis=-1.
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): axis=1.
	silk+=dt
	player.position=line.target(silk,dt,axis)
	avatar.rotation.z=-line.swing*.174
	facing=-.056
	if line.next<5:
		var i:=line.next
		var bug:=line.lanterns[i]
		var gap:=player.position.z-bug.position.z
		if absf(gap)<1.12 and absf(player.position.x-bug.position.x)<1.22:
			line.caught+=1
			line.sides|=1<<(i%2)
			spark=.22
			line.next+=1
			bug.hide()
			fx.play("pin",bug.position,P.GOLD)
		elif gap< -1.12:
			line.next+=1
			bug.hide()
			pulse=.24
	if silk>=Rail.BOARD+Rail.RUN:
		avatar.rotation.z=0.
		silk=-1
		if line.caught<3 or line.sides!=3:
			retry("Catch 3 fireflies using both sides!")
			return
		line.cleared=true
		anchor=Rail.END+Vector3.UP*.19
		line.park()
		player.velocity=Vector3.ZERO
		_clear()
		_lock()
		fx.play("arrival",player.position,P.GOLD)

func _garden(p: Vector3) -> void:
	var line:=world.express
	if not line.cleared and p.z < -42.:
		retry("Catch the silk lift to cross the pond")
		return
	if line.done>=5: return
	var i:=line.done
	var target: Vector3=Rail.LESSON[i]
	var near:=Vector2(p.x-target.x,p.z-target.z).length()
	var success:=false
	if i<2:
		success=ride==1 and boost>0. and near<1.88 and p.y<1.3
	elif i==2:
		success=ride==2 and near<1.73 and absf(p.y+1.-target.y)<1.58
	else:
		success=ride==3 and near<1.93 and absf(p.y+1.-target.y)<1.68
	if not success: return
	line.done+=1
	line.park()
	spark=.36
	fx.play("pin",target,P.GOLD)
	if i==1:
		anchor=Vector3(4,.14,-10.7)
		hud.flash("Wax smashed!  Find Pip")
	elif i==2:
		anchor=Vector3(-4,.1,-23.8)
		hud.flash("Sky seal!  Find Skipper")
	elif i==4:
		anchor=Rail.BASE+Vector3(0,.12,1.31)
		hud.flash("Silk lift powered!  Board the leaf")

func _garden_goal() -> String:
	var line:=world.express
	if silk>=0:
		if line.next<5:
			var i:=line.next
			var side: String="LEFT" if Rail.SIDE[i]<0 else "RIGHT"
			return _goal(line.lanterns[i].position,"Swing %s   •   %d caught"%[side,line.caught])
		return _goal(Rail.END,"Fireflies   %d / 5"%line.caught)
	if line.done==5: return _goal(Rail.BASE,"Board the silk lift")
	var i:=line.done
	var want: int=[1,1,2,3,3][i]
	if ride!=want:
		return _goal(world.mounts[want].position,["","Ride Dot to smash the wax","Ride Pip for the high hoop","Fly with Skipper"][want])
	return _goal(Rail.LESSON[i],["Dash into both wax seals","Dash into the last seal","Leap through the high hoop","Fly through the low hoop","Climb to the high hoop"][i])

func _challenge(dt: float) -> void:
	var p := player.position
	storm=false
	match area:
		0:
			_garden(p)
			storm=p.z< -6. and p.z> -30. and fmod(clock,15.)<9.
			if storm:
				for shroom in world.pads:
					if p.distance_to(shroom)<3.14:
						storm=false
						damp=0.
						break
				if storm and ride==0: damp=.13
		1:
			world.hazards.colony(self,p)
			for i in 3:
				if grace<=0. and not (sugar&(1<<i)) and p.distance_to(world.pads[i])<1.94:
					sugar|=1<<i
					sugar_order.append(i)
					world.gems[i].hide()
					fx.play("pin",p,P.GOLD)
					hud.flash("Sugar for the queen   %d / 3"%count(sugar))
		2:
			world.hazards.runner(self,p,dt)
			_kitchen(dt,player.position)
		3:
			world.hazards.runner(self,p,dt)
			_bedroom(player.position,dt)
		4: world.hazards.duel(self,p,dt)

func _kitchen(dt: float,p: Vector3) -> void:
	if not pancakes:
		if p.y>6.44 and p.z< -12. and p.z> -16.4 and absf(p.x)<2.6:
			pancakes=true
			anchor=Vector3(0,7.26,-13.8)
			hud.flash("Jump onto the pink jelly!")
		elif p.z< -16.:
			player.position.z=-16.
			hud.flash("Climb the pancake stack first",.75)
	if player.is_on_floor():
		for i in range(5,7):
			if p.distance_to(world.pads[i])<2.13:
				launched=12.85
				fx.play("spring",p,P.BERRY)
	if p.z< -26 and p.z> -51. and ride!=4:
		if p.y<.34:
			anchor=Vector3(-4.62,.14,-24)
			retry("Hop in the bottle cap")
		return
	if ride==4:
		for i in 5:
			if not (surf&(1<<i)) and p.distance_to(world.pads[7+i])<2.35:
				surf|=1<<i
				hud.flash("Splash!   %d / 5"%count(surf),.8)
				fx.play("pin",p,P.ICE)
		if p.z< -51.:
			if count(surf)<4:
				retry("Catch four gold hoops to beat the current")
				return
			_mount(0)
			anchor=Vector3(0,.1,-52)
			hud.flash("Run!  The vacuum woke up!")
	if p.z< -54 and not escaped and not chase:
		chase=true
		world.cleaner.position=Vector3(p.x,0,p.z+6.6)
		fx.play("reset",world.cleaner.position,P.CORAL)
	if chase:
		var robot := world.cleaner
		robot.position.x=move_toward(robot.position.x,p.x,3.65*dt)
		robot.position.z-=dt*(5.87+.54*sin(clock*4.))
		if p.z<= -87.:
			chase=false
			escaped=true
			anchor=Vector3(0,.1,-88)
			hud.flash("You escaped the crumb chaser!")
		elif p.distance_to(robot.position)<3. or robot.position.z<p.z-4.:
			retry("Jump the cookies and keep running!")

func _bedroom(p: Vector3,dt: float) -> void:
	if lap>0. and anchor.z> -28.:
		lap=maxf(0.,lap-dt)
		if lap<=0.:
			retry("Out of wind!  Use Turbo on the straights")
			return
	if ride==5:
		for i in 5:
			if not (gates&(1<<i)) and p.distance_to(world.pads[i])<2.13:
				gates|=1<<i
				fx.play("pin",p,P.MINT)
				spark=.25
	if p.z< -29. and anchor.z> -28.:
		if ride!=5 or count(gates)<4:
			retry("Hit four hoops with the wind-up car")
			return
		_mount(0)
		lap=0.
		anchor=Vector3(0,.16,-29)
		hud.flash("Watch for swinging yarn!")
	if p.z< -48 and p.z> -52.3 and p.y>=8.36:
		anchor=Vector3(0,8.53,-50)
	if p.z< -52. and p.z> -67. and ride==0 and p.y>=6.:
		_mount(6)
		fx.play("spring",p,P.CREAM)
		hud.flash("Crosswind!  Land in the gold circle",1.58)
	if ride==6:
		wind=3.45 if p.z> -65. else -1.57
		if player.is_on_floor() and p.z< -66.5:
			if Vector2(p.x,p.z+71.).length()>2.82:
				retry("Missed the rug!  Steer against the wind")
				return
			_mount(0)
			wind=0.
			landed=true
			anchor=Vector3(0,.1,-71)

func stumble(msg: String,seconds: float) -> void:
	grace=seconds
	faults+=1
	pulse=.45
	damp=.47
	fx.play("reset",player.position,P.CORAL)
	hud.flash(msg,1.3)

func _find_items() -> void:
	if not _loaded or wait_save>0.: return
	for i: int in world.items:
		if bits&(1<<i) and (i>=5 or finished): continue
		var at := World.point(PLAN.data.items[i])
		if player.position.distance_to(at+Vector3.UP*.24)>1.72: continue
		if i==0 and not world.express.cleared or i==1 and sugar!=7 or i==2 and not escaped or i==3 and not landed or i==4 and lights<3: continue
		if i==area and not finished:
			finished=true
			var score:=run_time+faults*3.
			medal="Gold" if score<=PAR[i] else ("Silver" if score<=PAR[i]*1.6 else "Bronze")
			if score<float(records.get(i,INF)): records[i]=score
			spark=1.1
			fx.play("arrival",player.position,P.GOLD)
			if _flawless() and swarm.hatch(area,player.position):
				hud.flash("%s  •  %.1f s  •  %s hatched!"%[medal,score,swarm.NAMES[area]],3.6)
			else:
				hud.flash("%s   •   %.1f s   •   Map to replay"%[medal,score],3.)
		if not bits&(1<<i): _take("take",i)
		return

func _flawless() -> bool:
	if faults!=0: return false
	match area:
		0: return world.express.caught==5
		2: return surf==31
		3: return gates==31
		_: return true

func _prompt() -> Dictionary:
	var best := 2.61
	var found := {}
	for spot in world.stops:
		var distance := player.position.distance_to(spot.at)
		if spot.key=="silk":
			if world.express.done!=5 or world.express.cleared: continue
			distance=Vector2(player.position.x-spot.at.x,player.position.z-spot.at.z).length()
		if distance>=best or (spot.key=="ride" and ride==spot.id): continue
		if spot.key=="ride" and spot.id==4 and not pancakes: continue
		if spot.key=="ride" and spot.id==5 and anchor.z<= -28.: continue
		best=distance
		found=spot.duplicate()
	match found.get("key",""):
		"ride":
			if found.id<=3:
				found.words=("Ride " if bits&(1<<(found.id+8)) else "Befriend ")+str(PLAN.data.items[found.id+8][4])
			else: found.words="Set sail" if found.id==4 else "Drive car"
		"work": found.words="Repaint" if home==4 else "Build home"
		"repair": found.words="Grow big" if bits&FIXED else "Fix machine"
		"go": found.words="Next area" if area!=5 else "Garden"
	if found.is_empty() and ride in [1,2,3,5]: return {"key":"off","words":"Hop off"}
	return found

func interact() -> void:
	if _blocked() or silk>=0: return
	var info := _prompt()
	match info.get("key",""):
		"go": visit(info.id)
		"off": _mount(0)
		"ride":
			var id: int=info.id
			if id<=3 and not bits&(1<<(id+8)): _take("take",id+8)
			_mount(id)
			if id==4:
				anchor=Vector3(-4.62,.15,-24)
			if id==5 and lap<=0.: lap=8.75
			fx.play("spring",player.position,P.LIME)
			hud.flash(["","Dot  •  Dash through the honeycomb!","Pip  •  Leap through the sky seal!","Skipper  •  Hold to climb, release to dive","Four hoops!  Burst across the whirlpool","Four hoops before the spring unwinds!"][id])
		"silk":
			_mount(0)
			silk=0
			anchor=Rail.BASE+Vector3(0,.12,1.31)
			player.velocity=Vector3.ZERO
			world.express.board(player.position)
			hud.flash("Catch 3 fireflies • Use both sides",1.92)
			action={}
			_clear()
			_lock()
			fx.play("spring",player.position,P.SNOW)
		"repair":
			if bits&FIXED: leave()
			elif (bits&31)==31: _take("repair")
			else: hud.open("map")
		"work":
			if home<4 and not bits&(1<<MATERIALS[home]):
				var item: Array=PLAN.data.items[MATERIALS[home]]
				hud.flash("Find "+item[4]+" in "+PLAN.data.areas[item[0]],3.)
			else: _take("work")
		"invite":
			if OS.has_feature("web"): session.tiny_action("invite")
			else: bell_until=Time.get_ticks_msec()+20000
			hud.flash("Village bell rung!  Friends can join from Map.")
			fx.play("arrival",player.position,P.MINT)

func _take(op: String,index:=-1) -> void:
	if wait_save>0.: return
	if OS.has_feature("web"):
		if _loaded and session.tiny_action(op,index): wait_save=.44
		else: hud.flash("Waiting for the family server")
		return
	var saved: Dictionary=profile.snapshot()
	var next := {"bits":bits,"home":home,"paint":paint}
	match op:
		"take": next.bits|=1<<index
		"repair": next.bits|=FIXED
		"work":
			if home==4: next.paint=(paint+1)%6
			else: next.home+=1
	saved.tiny=next
	if not profile.commit(saved):
		hud.flash("Save failed. Try again.")
		wait_save=1.5
		return
	_progress(next)
	if area==5 and not session.admitted: _local_lot()

func _progress(data: Dictionary) -> void:
	var old := bits
	var built := home!=int(data.home) or paint!=int(data.paint)
	bits=int(data.bits)
	home=int(data.home)
	paint=int(data.paint)
	if not _loaded:
		_loaded=true
		if bits and hud.page=="intro": hud.close()
		return
	if old==bits and not built: return
	wait_save=0.
	if built:
		fx.play("arrival",player.position,P.GOLD)
		hud.flash("Home painted!" if home==4 else STEPS[home-1]+" built!",2.)
	elif bits&FIXED and not old&FIXED:
		fx.play("arrival",player.position,P.MINT)
		hud.open("won")
	else:
		for i in 12:
			if bits&(1<<i) and not old&(1<<i):
				fx.play("arrival" if i<5 else "pin",player.position,P.GOLD)
				if i<9 and i!=area: hud.flash(PLAN.data.items[i][4]+(" found!" if i>=5 else "   •   %d / 5"%count(bits&31)),2.5)

func sync_tiny(data: Dictionary) -> void:
	_progress(data)
	if data.failed and not save_failed: hud.flash("Could not save. Try again.")
	save_failed=data.failed
	if area==5: world.rebuild(data.get("plots",[]))
	var name_in_bell: String=data.get("invite","")
	if invited!=name_in_bell and name_in_bell!="" and area!=5: hud.flash(name_in_bell.left(13)+" rang the village bell!  Open Map.",3.5)
	invited=name_in_bell
	if area==0: _visitor(data.get("giant",{}))

func _visitor(row: Dictionary) -> void:
	if row.get("name","")!=giant_alias:
		if giant: giant.queue_free()
		giant=null
		giant_alias=row.get("name","")
		if giant_alias!="":
			giant=Looks.instantiate_player(row.get("character",Looks.DEFAULT),Looks.Activity.LAND,row.get("style","-----"))
			world.add_child(giant)
			giant.scale=Vector3.ONE*24.
			giant.position=Vector3((row.x-20.)*2.,0,-22.+(row.z-47.)*3.)
			hud.flash("Giant footsteps!  It's "+giant_alias.left(16)+"!",3.)
	if not giant: return
	giant_goal=Vector3((row.x-20.)*2.,0,-22.+(row.z-47.)*3.)
	giant.rotation.y=PI+row.yaw
	var motion := Looks.animator(giant)
	var clip := "walk" if row.moving else "idle"
	if motion.current_animation!=clip: motion.play(clip,.22)
	motion.speed_scale=.68

func _giant_step(dt: float) -> void:
	giant.position=giant.position.lerp(giant_goal,1.-exp(-9.*dt))
	# A giant's shoes can fill the whole view when passing overhead.
	var delta := giant.position-player.position
	giant.visible=absf(delta.x)>5.3 or delta.z< -3.7 or delta.z>13.
	giant_clock-=dt
	if giant_clock<=0 and giant.position.distance_to(giant_goal)>.15:
		fx.play("step",giant.position,P.HONEY)
		giant_clock=.58

func tiny_pose() -> Dictionary:
	var p := player.position
	return {"position":p,"yaw":facing,"moving":player.active,"grounded":player.is_on_floor(),"area":area,"ride":7 if silk>=0. else ride,"home":home,"paint":paint,"bell":Time.get_ticks_msec()<bell_until}

func native_family(rows: Array,id: int) -> void:
	var plots := [{"id":id,"self":true,"home":home,"paint":paint,"name":"Home"}]
	var visitor := {}
	var bell := ""
	for row: Dictionary in rows:
		if row.has("giant"):
			visitor=row
		elif row.get("zone")=="tiny":
			if row.get("bell",false): bell=row.alias
			plots.append({"id":row.id,"self":false,"name":row.alias,"home":row.get("home",0),"paint":row.get("paint",0)})
	plots.sort_custom(func(a,b): return a.id<b.id)
	if area==5: world.rebuild(plots.slice(0,16))
	if area==0: _visitor(visitor)
	if invited!=bell and bell!="" and area!=5: hud.flash(bell+" rang the village bell! Open Map.",3.)
	invited=bell

func tiny_friends(rows: Dictionary) -> Dictionary:
	var list := []
	for id: int in rows:
		var row: Dictionary=rows[id]
		if row.get("area",area)!=area: continue
		var d := player.position.distance_to(row.position)
		if d<35.: list.append([d-(2. if _slots.has(id) else 0.),id,row])
	list.sort_custom(func(a,b): return a[0]<b[0])
	_slots.clear()
	for i in mini(list.size(),3 if lite else 5): _slots[list[i][1]]=list[i][2]
	return _slots

func dress_friend(remote: Dictionary,row: Dictionary) -> bool:
	var kind: int=row.get("ride",0)
	var delta: Vector3=remote.node.position-player.position
	remote.node.visible=absf(delta.x)>1.12 or absf(delta.y)>2.5 or delta.z< -.69 or delta.z>8.
	remote.node.get_node("VisitorName").position.y=4.06 if kind==6 else 2.12+float(Craft.LEVEL[kind])
	if kind!=remote.get("tiny_kind",0):
		if remote.has("bug"): remote.bug.queue_free()
		remote.erase("bug")
		remote.tiny_kind=kind
		remote.model.position.y=Craft.LEVEL[kind]
		if kind==7:
			remote.bug=Rail.new()
			remote.node.add_child(remote.bug)
			remote.bug.carriage()
		elif kind: remote.bug=Craft.mount(remote.node,kind,world.studio)
	if not kind: return false
	if kind==7:
		var pct := clampf((float(remote.node.position.z)-Rail.BASE.z)/(Rail.END.z-Rail.BASE.z),0.,1.)
		remote.bug.attach(remote.node.to_local(Rail.cable(pct)),Vector3.ZERO)
	else:
		Craft.animate(remote.bug,kind,clock,row.moving)
	var clip := "sit" if kind not in [4,6,7] and remote.animation.has_animation("sit") else "idle"
	if remote.animation.current_animation!=clip: remote.animation.play(clip,.14)
	return true

static func count(n: int) -> int:
	var total := 0
	while n>0:
		total+=n&1
		n>>=1
	return total

func _goal(at: Vector3,words: String) -> String:
	_guide=at
	return words

func objective() -> String:
	var p := player.position
	if area==0 and not world.express.cleared: return _garden_goal()
	if area==5:
		if (bits&31)==31 and not bits&FIXED: return _goal(Vector3(4,0,1),"Fit all five parts at the machine")
		if home<4:
			var id: int=MATERIALS[home]
			if not bits&(1<<id):
				var item: Array=PLAN.data.items[id]
				return _goal(world.finish,item[4]+" in "+PLAN.data.areas[item[0]])
			return _goal(Vector3(-4,0,1),"Build your "+STEPS[home].to_lower())
		return _goal(Vector3(0,0,-8),"Ring the bell to invite family")
	if finished:
		if (bits&31)==31: return _goal(world.finish,"Map  •  Repair in the village")
		if area<4 and not bits&(1<<(area+5)):
			var supply: Array=PLAN.data.items[area+5]
			if p.z>float(supply[3])-6: return _goal(World.point(supply),"Collect "+str(supply[4])+" for home")
		return _goal(world.finish,"Through the arch to "+str(PLAN.data.areas[area+1]))
	match area:
		0:
			return _goal(Rail.END,"Grab the sun lens")
		1:
			for i in 3:
				if not sugar&(1<<i): return _goal(world.pads[i],"Fetch sugar for the queen  %d / 3"%count(sugar))
		2:
			if not pancakes: return _goal(Vector3(0,6.55,-13.8),"Jump up the pancakes")
			if p.z> -26. and ride!=4: return _goal(Vector3(-3,0,-24),"Bounce to the bottle cap")
			if ride==4:
				for i in 5:
					if not surf&(1<<i) and (count(surf)<4 or p.z>world.pads[7+i].z):
						return _goal(world.pads[7+i],"Surf the hoops  %d / 4"%count(surf))
				return _goal(Vector3(0,0,-53),"Sail to the far counter")
			if not escaped: return _goal(Vector3(0,0,-89),"Run!  Jump the cookies!")
		3:
			if ride==0 and count(gates)<4: return _goal(Vector3(0,0,4),"Drive the wind-up racer")
			if ride==5:
				for i in 5:
					if not gates&(1<<i) and (count(gates)<4 or p.z>world.pads[i].z):
						return _goal(world.pads[i],"Race!   %d / 4 hoops"%count(gates))
			if ride==6: return _goal(Vector3(0,0,-71),"Steer onto the rug!")
			if landed: return _goal(Vector3(0,0,-71),"Grab the bed spring")
			if anchor.y>8.: return _goal(Vector3(0,0,-71),"Run off the bed to glide")
			return _goal(Vector3(0,8.4,-50),"Climb past the yarn")
		4:
			if lights<3: return world.hazards.goal(self,p)
	return _goal(World.point(PLAN.data.items[area]),"Find the "+str(PLAN.data.items[area][4]).to_lower())

func leave() -> void:
	if exiting: return
	exiting=true
	_clear()
	_lock()
	var tree := get_tree()
	var town: bool=arrival.get("portable",false)
	if town: tree.set_meta("town_room_return",arrival.back)
	if await Travel.change(tree,"res://game/town.tscn" if town else "res://game/firefly/bugs/lobby.tscn")!=OK:
		if town: tree.remove_meta("town_room_return")
		exiting=false
		_lock()

func _exit_tree() -> void:
	get_viewport().scaling_3d_scale=original_scale
	if is_instance_valid(session): session.suspend_zone_for(self)

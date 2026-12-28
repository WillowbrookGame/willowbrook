extends Node
const NET=preload("net.gd")
const BUG=preload("insect.gd")
const RULES=preload("rules.gd")
const SOLO=preload("solo.gd")
const ROOM=preload("museum.gd")
const BOOK=RULES.BOOK
const TRAIL=preload("res://game/firefly/trail.gd")
var host: Node
var in_museum := false
var visitors := false
var pack := preload("pack.gd").new()
var native: SOLO
var net: NET
var gallery: ROOM
var stand: Node3D
var rack: Node3D
var stand_at := RULES.point(BOOK.data.stand)
var door_at := RULES.point(BOOK.data.door)
var online := false
var owned := false
var out := false
var slow := false
var guest := false
var items := []
var counts := RULES.counts()
var doors := []
var garden_rank := 0
var me := 1
var room := 0
var hunters := {}
var wild := {}
var clock := 0.
var seen := {}
var pending := {}
var wait := 0.
var revision := -1
var roster_rev := -1
var garden_delta := 0.
var angle := 0.
var last_yaw := 0.
var swish: AudioStreamPlayer


func setup_lobby(world: Node, hud: CanvasLayer) -> void:
	host=world
	in_museum=true
	pack.setup(self,hud)
	if not OS.has_feature("web"):
		native=SOLO.new()
		native.setup(host,true)
		sync(native.state,1)


func setup(world: Node, hud: CanvasLayer) -> void:
	host=world
	if world.town_host!=null:
		stand_at=RULES.point(preload("res://game/network/browser/woods_route.json").data.valley.stand)
		door_at=stand_at+Vector3(-3.7,0,-1.6)
	stand=preload("net_stand.glb").instantiate()
	host.add_child(stand)
	stand.position=stand_at
	rack=NET.NET.instantiate()
	stand.add_child(rack)
	rack.position=Vector3(0,.737,.04)
	rack.rotation.z=-.15
	NET.dress(rack)
	TRAIL.sign_at(stand,Vector3(0,2.37,0),"Bug Net",.005)
	stand.hide()
	# A trail sign leads to the real Town entrance.
	var geo=ROOM.GEO
	geo.box(host,"MuseumPost",door_at+Vector3.UP*.85,Vector3(.17,1.76,.17),ROOM.WOOD)
	geo.box(host,"MuseumSign",door_at+Vector3.UP*1.61,Vector3(2.43,.64,.16),ROOM.BLUE)
	geo.box(host,"MuseumTrim",door_at+Vector3.UP*1.96,Vector3(2.58,.09,.23),ROOM.GOLD)
	TRAIL.sign_at(host,door_at+Vector3(0,1.61,.091),"Town museum",.0051)
	TRAIL.sign_at(host,door_at+Vector3(0,1.61,-.091),"Town museum",.0051).rotation.y=PI
	pack.setup(self,hud)
	swish=AudioStreamPlayer.new()
	add_child(swish)
	var sample := AudioStreamWAV.new()
	sample.format=AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate=16000
	var pcm := PackedByteArray()
	pcm.resize(11200)
	var rng := RandomNumberGenerator.new()
	rng.seed=72
	var air := 0.
	for i in 5600:
		var t := i/5600.
		air=lerpf(air,rng.randf_range(-1.,1.),.07+.21*sin(PI*t))
		pcm.encode_s16(2*i,int(air*8600*pow(sin(PI*t),3.)))
	sample.data=pcm
	swish.stream=sample
	if not OS.has_feature("web"):
		native=SOLO.new()
		native.setup(host)
		sync(native.state,1)


func prompt() -> String:
	if not online: return ""
	if room:
		if host._close(ROOM.CENTRE+ROOM.EXIT,2.4): return "Back to lobby"
		if not gallery.visits.local.is_empty() and gallery.visits.local.op!="cheer":
			return "Wave goodbye" if can_wave() else ""
		if host._close(ROOM.CENTRE+gallery.bell,2.48) and gallery.finish<=0.: return "Flight of Colors"
		if gallery.finish>0.: return "Cheer!" if gallery.visits.local.is_empty() else ""
		if room==me: return "Bug Case"
		return "Find a resident" if gallery.residents.size() else ""
	if not owned and host._close(stand_at,2.1): return "Take bug net"
	if host._close(door_at,2.3): return "Bug Museum"
	return ""


func interact(label: String) -> bool:
	match label:
		"Take bug net": request("pickup")
		"Bug Museum":
			host.get_tree().set_meta("town_room_return",{"at":preload("glasshouse.gd").RETURN_AT,"yaw":PI})
			host._change_zone(host.TOWN)
		"Back to lobby": request("exit")
		"Bug Case": pack.guide()
		"Find a resident": pack.finder()
		"Flight of Colors": request("bell")
		"Wave goodbye","Cheer!": greet()
		_: return false
	return true


func can_wave() -> bool:
	if not room: return false
	var v := gallery.visits.local
	return v.get("op")=="hand" and v.age>=2.5 and v.age<BOOK.data.museum.goodbyeMs*.001


func greeting() -> String:
	if not room: return ""
	if can_wave(): return "Goodbye"
	if not gallery.visits.local.is_empty(): return ""
	if gallery.finish>0.: return "Cheer!"
	return "Invite bug" if not gallery.residents.is_empty() else ""


func greet() -> void:
	if pack.layer.visible: pack.close()
	match greeting():
		"Goodbye": request("bye",{"visit":gallery.visits.local.key})
		"Cheer!": request("cheer")
		"Invite bug": pack.finder(0,true)


func can_swing() -> bool:
	return online and out and not room and is_instance_valid(net) and net.ready_to_swing() and host.player.is_on_floor() and not host._world_input_blocked() and host.camp.pose()=="" and pending.is_empty()


func tiptoe() -> void:
	if not out or not pending.is_empty(): return
	slow=not slow
	if not native: request("sneak",{"on":slow})


func target(at: Vector3, yaw: float) -> Dictionary:
	var best := 99.
	var choice := {}
	for bug in wild.values():
		var p := RULES.position(bug.data)
		if not RULES.crosses(at,yaw,p): continue
		var score := (p-at).distance_to(Vector3.FORWARD.rotated(Vector3.UP,yaw)*1.46)
		if score<best:
			best=score
			choice=bug.data
	return choice


func sweep() -> bool:
	if not can_swing(): return false
	var aim := target(host.to_local(host.player.global_position),angle)
	var message := _message("sweep")
	message.target=aim.get("id","")
	net.start("sweep",message.key,0.,aim.get("y",.47))
	swish.play()
	_send(message)
	return true


func _message(op: String) -> Dictionary:
	return {"type":"bugs","action":op,"key":Crypto.new().generate_random_bytes(12).hex_encode()}


func request(op: String, fields := {}) -> void:
	if not online or not pending.is_empty(): return
	var message := _message(op)
	message.merge(fields)
	_send(message)


func _send(m: Dictionary) -> void:
	pending=m
	wait=0.
	if native: native.request(m)
	else: host._session.bug_action(m)


func _use_net(model: Node3D) -> NET:
	var rig := model.get_node("TrailWalker/Skeleton3D")
	if rig.has_node("BugNet"): return rig.get_node("BugNet")
	var next := NET.new()
	next.name="BugNet"
	next.mount(model,host._pack_depth(model))
	next.reach=host.to_global(stand_at+Vector3.UP*.737)
	return next


func _answer(r: Dictionary) -> void:
	if r.key!=pending.get("key"): return
	var op: String=pending.action
	pending={}
	if not in_museum and not is_instance_valid(net): return
	if op=="sweep":
		net.outcome(r.key,r.verdict,r.get("item",{}) if r.verdict=="caught" else {})
	match r.verdict:
		"pickup","draw","stow":
			net.start(r.verdict,r.key)
			slow=false
			if r.verdict=="pickup":
				host.badge.say("Freeze when the leaves shake. Tiptoe behind!",4.)
				host.sound.play([7,14])
		"late": host.badge.say("Another camper got there first.")
		"save": host.badge.say("Couldn't save. Nothing changed. Try again.")
		"full": host.badge.say("Make space in your Bug Case. The bug is safe.")
		"place": host.badge.say("Welcome to the garden!",1.45)
		"busy": host.badge.say("Already visiting! Try another friend.")
		"release": host.badge.say("Back to the Woods!")
		"return": host.badge.say("Back in your Bug Case.")
		"limit": host.badge.say("Four already live here. Choose a swap.")
		"portrait": host.badge.say("Look above your door in the lobby!")
		"visitors": host.badge.say("Your garden is open to visitors." if visitors else "Your garden is private.")
		"cancel": host.badge.say("That garden action is unavailable." if in_museum else "Stand on the trail and try again.")


func _visit(data: Dictionary) -> void:
	# Wait for a complete list on entry, scene reload or recovery. The
	# owner's room revision and this visitor's personal case are independent.
	var incoming := int(data.get("gardenRev",-1))
	if data.room and not data.has("residents") and (room!=int(data.room) or roster_rev!=incoming):
		host._session.bug_action(_message("state"))
		return
	if room!=int(data.room):
		roster_rev=-1
		garden_delta=0.
		if pack.layer.visible: pack.close()
		pack.dismiss()
		room=int(data.room)
		if room: host.leave_lobby()
		host.player.velocity=Vector3.ZERO
		host.look_yaw=0.
		host.look_pitch=-.13
		host.player.rotation.y=0.
		if room:
			gallery=ROOM.new()
			host.add_child(gallery)
			gallery.build()
			host.player.world_bounds=Vector2(193,19)
			var offset := Vector3(-.86,0,0) if room==me else Vector3(.86+float(me%3)*.83,0,float(me%4)*.68)
			host.player.position=ROOM.CENTRE+ROOM.ENTRANCE+offset
			host.look_pitch=-.045
			host.badge.say("Open your Bug Case to add a resident." if room==me and data.residents.is_empty() else ("Invite a bug or ring the golden flower." if data.residents.size() else "Ring the golden flower to start Flight of Colors."),4.)
		else:
			host.player.world_walk_scale=1.
			if gallery: gallery.queue_free()
			gallery=null
			host.badge.garden=""
			host.badge.queue_redraw()
			host.return_to_lobby()
	if gallery:
		gallery.update(data)
		gallery.visits.sync(data.get("visits",[]),me)
		if incoming>=0 and data.has("residents") and not native:
			roster_rev=incoming
			var ack := _message("roster")
			ack.owner=room
			ack.rev=incoming
			host._session.bug_action(ack)


func sync(data: Dictionary, id: int) -> void:
	if not online or me!=id:
		revision=-1
		items=[]
		counts=RULES.counts()
		seen.clear()
		slow=false
	me=id
	online=true
	owned=data.owned
	out=data.out and not in_museum
	guest=data.guest
	visitors=data.get("visitors",false)
	clock=data.clock*.001
	doors=data.doors
	garden_rank=int(data.get("gardenRank",0))
	if data.has("items"):
		items=data.items
		counts=data.counts if data.counts.size()>=RULES.BOOK.data.species.size() else RULES.counts(data.counts)
		revision=int(data.rev)
	elif revision!=int(data.rev) and pending.is_empty():
		host._session.bug_action(_message("state"))
	if in_museum:
		_visit(data)
		if data.get("reply") is Dictionary: _answer(data.reply)
		return
	hunters.clear()
	for h in data.hunters: hunters[int(h.id)]=h
	if not is_instance_valid(net):
		net=_use_net(host.arena_avatar)
		net.discovered.connect(pack.reveal)
	if data.get("reply") is Dictionary: _answer(data.reply)
	var keep := {}
	for o in data.wild:
		keep[o.id]=true
		if not wild.has(o.id):
			var bug := BUG.new()
			host.add_child(bug)
			bug.form(o)
			bug.position=RULES.position(o)
			bug.scale=Vector3.ONE*(1.22 if not RULES.BOOK.data.species[int(o.kind)].flyer else 1.16)
			bug.rotation.y=o.yaw
			wild[o.id]=bug
		var bug: Node3D=wild[o.id]
		bug.data=o
		var prior: Array=seen.get(o.id,[int(o.scares),false])
		if host._close(bug.position,7.):
			if o.alert and not prior[1]: host.sound.play([15,19] if o.scares==2 else [14])
			if int(o.scares)>prior[0] and out:
				host.sound.play([14,10])
				_shed(net,prior[0])
		seen[o.id]=[int(o.scares),o.alert]
	for key in wild.keys():
		if keep.has(key): continue
		var leaving: Node3D=wild[key]
		var caught := false
		for h in hunters.values():
			if h.get("action") is Dictionary and h.action.get("verdict")=="caught" and h.action.item.id==key: caught=true
		if native and data.get("reply") is Dictionary and data.reply.get("verdict")=="caught": caught=true
		if not room and not caught and leaving.data.scares==2:
			var tween := leaving.create_tween()
			tween.tween_property(leaving,"position",leaving.position+Vector3(.58,3.4,-.69) if RULES.BOOK.data.species[leaving.kind].flyer else leaving.position+Vector3(-.5,-.4,-.4),.58)
			tween.parallel().tween_property(leaving,"scale",Vector3.ONE*.01,.6)
			tween.tween_callback(leaving.queue_free)
		else: leaving.queue_free()
		wild.erase(key)
		seen.erase(key)


func _shed(view: NET, before: int) -> void:
	if not view.prop.visible: return
	var original: Node3D=view.prop.get_node("Bud"+str(2-before))
	var leaf: Node3D=original.duplicate()
	host.add_child(leaf)
	leaf.global_transform=original.global_transform
	var drift := leaf.create_tween()
	drift.tween_property(leaf,"position",leaf.position+Vector3(.34,-.52,.13),.74)
	drift.parallel().tween_property(leaf,"rotation:y",4.,.74)
	drift.parallel().tween_property(leaf,"scale",Vector3.ONE*.01,.36).set_delay(.38)
	drift.tween_callback(leaf.queue_free)


func _leaves(view: NET, at: Vector3, yaw: float) -> void:
	var nearest := 7.
	view.leaves=3
	view.focus=false
	view.warning=false
	for bug in wild.values():
		var p := RULES.position(bug.data)
		var dist := p.distance_to(at)
		var in_arc := RULES.crosses(at,yaw,p) if dist<3. else false
		if in_arc: dist-=3.
		if dist>=nearest: continue
		nearest=dist
		view.leaves=3-int(bug.data.scares)
		view.focus=in_arc
		view.warning=bug.data.alert


func peer(id: int, other: Dictionary, resting: bool, dt: float) -> void:
	var h: Dictionary=hunters.get(id,{})
	if h.is_empty() and not other.has("bug_net"): return
	var view: NET=other.get("bug_net")
	if not is_instance_valid(view):
		view=_use_net(other.model)
		other.bug_net=view
	var act: Variant=h.get("action")
	if act is Dictionary and view.token!=act.key and act.age<.72:
		view.start(act.op,act.key,act.age,act.level)
	if act is Dictionary and act.has("verdict"):
		view.outcome(act.key,act.verdict,act.item if act.verdict=="caught" else {})
	var velocity: Vector3=other.model.get_meta("ground_velocity",Vector3.ZERO)
	if view.action=="sweep" and view.result=="" and act==null: view.outcome(view.token,"cancel",{})
	view.step(dt,h.get("out",false),resting or other.node.has_node("Trolley") or room>0,velocity.length(),h.get("slow",false),other.animation)
	if view.active: _leaves(view,host.to_local(other.node.global_position),other.node.global_rotation.y-host.global_rotation.y)


# A slow display can run several physics steps before a single draw.
# Advance the garden through the whole interval once, at most 60 times/s.
func _process(delta: float) -> void:
	if not gallery: return
	gallery.frame_budget(delta)
	if garden_delta<=0.: return
	var dt := garden_delta
	garden_delta=0.
	var eye: Vector3=host.player.position-ROOM.CENTRE
	gallery.visits.tick(host,dt)
	gallery.wander(dt,eye)
	if gallery.chime:
		gallery.chime=false
		host.sound.play([4,7,12,16,19,24,19,16,14,12],.165)
		host.badge.say("Cheer to toss leaves into the lights!",2.6)
	var goal: Vector3=ROOM.EXIT
	var label := "Exit"
	if gallery.points.has(gallery.tracking):
		goal=gallery.points[gallery.tracking]
		label=ROOM.GARDENS[gallery.residents[gallery.tracking].bed]
	var heading := (goal-eye).rotated(Vector3.UP,-host.look_yaw)
	host.badge.garden=label
	host.badge.point(gallery.residents.size(),true,Vector2(heading.x,heading.z).normalized())


func tick(dt: float) -> void:
	if native:
		native.tick(dt)
		sync(native.state,1)
	elif not host._session.admitted:
		online=false
		pending={}
		out=false
		if pack.layer.visible: pack.close()
		if room: _visit({"room":0})
	if not pending.is_empty():
		wait+=dt
		if wait>1.45 and not native:
			wait=0.
			host._session.bug_action(pending)
	if in_museum:
		if room:
			garden_delta+=dt
			host.player.world_walk_scale=0. if gallery.visits.local.get("op") in ["place","hand"] else 1.
		pack.tick(dt)
		return
	if not is_instance_valid(net) or net.rig.get_parent().get_parent()!=host.arena_avatar:
		net=_use_net(host.arena_avatar)
		net.discovered.connect(pack.reveal)
	var p: CharacterBody3D=host.player
	var paused: bool=not online or host._riding or host.camp.pose()!="" or room>0 or host.camp.concert.visible or host.camp.echo.visible or host.camp.wild.visible
	var vel: Vector3 = host.global_basis.inverse()*p.get_real_velocity()
	var local_yaw: float = p.global_rotation.y-host.global_rotation.y
	var speed := Vector2(vel.x,vel.z).length()
	var planting := net.action=="sweep" and net.age<.43
	if out and not paused:
		if not planting:
			angle=rotate_toward(angle,atan2(-vel.x,-vel.z),dt*16.) if speed>.25 else wrapf(angle+angle_difference(last_yaw,local_yaw),-PI,PI)
		host.arena_avatar.get_node("TrailWalker").rotation.y=angle_difference(local_yaw,angle)
	else: angle=local_yaw
	last_yaw=local_yaw
	net.step(dt,out,paused,speed,slow,host.arena_animation)
	p.world_walk_scale=1.
	if out and not paused:
		p.world_walk_scale=.14 if slow else .56
		if planting or net.action=="pickup" and net.age<.42: p.world_walk_scale=0.
		elif net.action=="sweep" and net.age<.74: p.world_walk_scale*=smoothstep(.43,.74,net.age)
		_leaves(net,host.to_local(p.global_position),angle)
	stand.visible=online and not room and (not owned or net.action=="pickup" and net.age<.52)
	if stand.visible:
		var lift := smoothstep(.12,.35,net.age) if owned else 0.
		var rest := stand_at+Vector3(0,.737,.04)
		rack.visible=not owned or net.age<.30
		rack.global_position=host.to_global(rest).lerp(net.rig.to_global(net.palm),lift)
		rack.rotation.z=-.15+.23*lift
		stand.get_child(0).scale=Vector3.ONE*maxf(.001,1.-smoothstep(.3,.52,net.age)) if owned else Vector3.ONE
		stand.get_child(2).visible=not owned
	for bug in wild.values():
		var o: Dictionary=bug.data
		bug.position=bug.position.lerp(RULES.position(o),1.-exp(-21.*dt))
		bug.rotation.y=lerp_angle(bug.rotation.y,o.yaw,1.-exp(-6.*dt))
		bug.wild_clock=clock
		bug.animate(dt,1. if o.alert else 0.,o.flight)
		# No labels or badges on wild insects. Telegraph danger in the pose.
		var double := pow(maxf(0.,cos(clock*19.)),5.) if int(o.scares)==2 and fmod(clock,1.32)<.56 else 0.
		bug.rotation.z=.14*sin(clock*31.) if o.alert else double*.21
		bug.rotation.x=-.33*double
	pack.tick(dt)

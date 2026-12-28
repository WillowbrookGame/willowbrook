extends Node3D
const TRAVEL := preload("res://game/travel/transition.gd")
const Route := preload("res://game/mail_dash/route.gd")
const Street := preload("res://game/mail_dash/street.gd")
const Display := preload("res://game/mail_dash/panel.gd")
const Looks := preload("res://game/avatars/catalog.gd")
const Pets := preload("res://game/pets/catalog.gd")
const Modes := ["solo","race","ghost","team"]
const COSTS := [0,75,250,600]
var run := Route.new()
var street := Street.new()
var player := CharacterBody3D.new()
var hud := CanvasLayer.new()
var panel := Display.new()
var camera := Camera3D.new()
var avatar: Node3D
var anim: AnimationPlayer
var shadow: Node3D
var pet: Node3D
var rider:=preload("res://game/skatepark/skate_rider.gd").new()
var board: MeshInstance3D
var parcel: MeshInstance3D
var halo: MeshInstance3D
var pack: Node3D
var redraw:=.0
var peers := []
var session: Node
var web := OS.has_feature("web")
var state := "ready"
var mode := 0
var style := 0
var last_scale := 1.0
var keys := []
var sent := 0
var ticket := 0
var info := {"best":0,"letters":0,"total":0,"day":0,"daily":0,"once":0,"score":0,"weekly":0}
var others := []
var ghost := ""
var rival := ""
var leaders := []
var winner := ""
var tied := false
var place := 1
var racers := 1
var team := 0
var waiting_race := false
var message := ""
var notice := 0.0
var earned := 0
var previous := 0
var wait_left := .0
var lane_buffer := ""
var axis_x := 0
var axis_y := 0
var touches := {}
var last_tap := -1000
var elapsed := .0
var old_row := 0
var previous_lane := 1.0
var lift := .0
var bounce := .0
var fx := {}
var sounds := []
var bursts := []
var muted := false
var account_id := 0
var network_issue := false
var celebration := 0.0
var close_call := 0.0
var lifted:MeshInstance3D
var prize := false
var learned := 0

func _ready() -> void:
	TRAVEL.prepare("plane" if get_tree().has_meta("airfield_dash") else "town")
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	session=get_node_or_null("/root/WillowbrookBrowserSession" if web else "/root/WillowbrookSession")
	street.lite = web and JavaScriptBridge.eval("window.willowbrookLite===true",true)
	last_scale=get_viewport().scaling_3d_scale
	add_child(street)
	add_child(camera)
	camera.current=true
	camera.far=150
	add_child(player)
	shadow=street.shadow(self,Vector3(0,.032,0),Vector3(1.2,.035,.81))
	var look: Dictionary=get_tree().get_meta("mail_runner",{})
	get_tree().remove_meta("mail_runner")
	var id: String=look.get("character","male-c")
	var outfit: String=look.get("style","-----")
	var species := ""
	if web and session!=null and session.admitted:
		id=session.player_avatar_id()
		outfit=session.wardrobe.get("style","-----")
		species=Pets.active_species(session.pet_state())
		account_id=session.skate_profile_id()
	elif get_tree().has_meta("willowbrook_profile"):
		species=Pets.active_species(Pets.state(get_tree().get_meta("willowbrook_profile").snapshot()))
	avatar=Looks.instantiate_player(id,Looks.Activity.LAND,outfit)
	player.add_child(avatar)
	avatar.name="ArenaAvatar"
	avatar.scale=Vector3.ONE*2.5
	anim=Looks.animator(avatar)
	anim.play("idle")
	pack=preload("res://game/jetpack/academy_art.gd").worn_pack(avatar)
	pack.hide()
	for jet in ["ExhaustL","ExhaustR"]: pack.get_node(jet).show()
	if species!="":
		pet=Pets.make(species)
		if pet: add_child(pet)
	# Use the skatepark's two-foot IK and keep the four postal decks.
	rider.avatar_id=id
	rider.style=outfit
	player.add_child(rider)
	rider.get_node("StarterSkateboard").hide()
	board=street.model(rider,"Board0")
	board.scale=Vector3(.74,.57,.74)
	board.position.y=.11
	rider.rotation.y=-2.04
	parcel=street.model(player,"Package",Vector3(0,.97,.32))
	parcel.scale=Vector3.ONE*.57
	lifted=street.model(player,"Balloon3",Vector3(0,2.94,0))
	lifted.scale=Vector3.ONE*.37
	lifted.hide()
	halo=street.model(player,"Balloon0",Vector3(0,2.9,0))
	halo.scale=Vector3.ONE*.235
	halo.position=Vector3(.88,2.28,.16)
	for i in 4:
		var buddy:=street.model(self,"Cart")
		buddy.visible=false
		buddy.scale=Vector3.ONE*.41
		buddy.transparency=.42
		var tag:=Label3D.new()
		tag.name="NameTag"
		tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y=3.7
		tag.pixel_size=.023
		tag.font_size=44
		tag.outline_size=9
		buddy.add_child(tag)
		peers.append(buddy)
	for i in 22:
		var dot:=street.model(self,"Letter") if i%4==0 else street.slab(self,Vector3.ZERO,Vector3(.11,.15,.05),street.paint(["fff093","fa5c63","42dfec"][i%3]))
		dot.visible=false
		bursts.append(dot)
	_audio()
	add_child(hud)
	panel.game=self
	hud.add_child(panel)
	if session:
		session.bind_zone("mail_dash",self,player,hud)
		if web:
			session.dash_reply.connect(_reply)
			if not session.send_dash({"action":"card"}): network_issue=true
	if not web: info=get_tree().get_meta("mail_practice",info)
	get_window().focus_exited.connect(_pause)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_render(.016)
	if web: _warmup()
	camera.position=Vector3(1.79,1.89,3.62)
	camera.look_at(Vector3(-2.07,1.16,-.91))

func _warmup() -> void:
	# First-use WebGL variants can block a frame on mobile. Draw them at
	# the depot before a scored run. No gameplay or pickups occur here.
	var hidden:=Node3D.new()
	add_child(hidden)
	hidden.position=Vector3(-2,.72,0)
	hidden.scale=Vector3.ONE*.01
	var gear:=preload("res://game/jetpack/academy_art.gd").pack(hidden)
	for jet in ["ExhaustL","ExhaustR"]: gear.get_node(jet).show()
	var mailplane:=preload("res://game/airfield/courier_0.glb").instantiate()
	hidden.add_child(mailplane)
	hidden.add_child(preload("res://game/airfield/propeller.glb").instantiate())
	await RenderingServer.frame_post_draw
	if is_instance_valid(hidden): hidden.queue_free()

func _fit() -> void:
	var win:=get_window().size
	var pixels:=maxf(1,win.x*win.y)
	get_viewport().scaling_3d_scale=minf(last_scale,clampf(sqrt((1120000 if street.lite else 1550000)/pixels),.5,1))
	camera.fov=53 if win.x>win.y else 72
	panel.queue_redraw()

func _audio() -> void:
	# Short non-musical arcade cues. Allocate and synthesize only on entry.
	for name: String in ["letter","jump","slide","hit","delivery","board","wind","gold"]:
		var values: Array={"letter":[.094,1220,1890],"jump":[.18,245,746],"slide":[.21,315,60],"hit":[.23,140,32],"delivery":[.32,568,1480],"board":[.24,428,140],"wind":[.25,120,56],"gold":[.48,484,2060]}[name]
		var data:=PackedByteArray()
		var length:=int(values[0]*22050)
		data.resize(length*2)
		var phase:=.0
		for i in length:
			var t:=float(i)/length
			phase+=TAU*lerpf(values[1],values[2],t)/22050
			var sample:=sin(phase)+.2*sin(phase*2)
			if name=="wind": sample=randf_range(-.53,.53)*sin(PI*t)
			elif name=="slide" or name=="hit": sample=sample*.45+randf_range(-.45,.45)
			data.encode_s16(i*2,int(9100*sample*minf(1,t*13)*(1-t)*(1-t)))
		var wave:=AudioStreamWAV.new()
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate=22050
		wave.data=data
		fx[name]=wave
	for j in 5:
		var voice:=AudioStreamPlayer.new()
		add_child(voice)
		sounds.append(voice)

func _sound(key: String) -> void:
	if muted: return
	var voice: AudioStreamPlayer=sounds.pop_front()
	sounds.append(voice)
	voice.stream=fx[key]
	voice.pitch_scale=.95+randf()*.1
	voice.volume_db=-8 if key=="letter" else -3
	voice.play()

func _reply(m: Dictionary) -> void:
	if not m.ok:
		network_issue=true
		ticket=0
		if state=="wait": state="ready"
		_flash("Route could not sync. Try again.",3)
		return
	if m.has("leaders"): leaders=m.leaders
	if m.has("course"):
		if state!="wait": return
		ticket=int(m.id)
		ghost=m.ghost
		rival=m.name
		_start(int(m.course))
		if mode==1:
			wait_left=float(m.delay)/1000
			waiting_race=true
	elif m.has("id") and int(m.id)!=ticket: return
	if m.has("others"): others=m.others
	if m.has("team"): team=int(m.team)
	if m.has("winner"):
		winner=m.winner
		tied=m.get("tied",false)
		place=int(m.get("rank",1))
		racers=int(m.get("racers",1))
	for k in info.keys(): info[k]=int(m[k])
	if int(m.get("earned",0))>0:
		earned+=int(m.earned)
		_flash("+%d Stars saved!"%int(m.earned),1.6)
	panel.queue_redraw()

func _start(course: int) -> void:
	run=Route.new(course)
	sent=0
	keys.clear()
	others.clear()
	winner=""
	tied=false
	place=1
	racers=1
	team=0
	waiting_race=false
	last_tap=-1000
	lane_buffer=""
	touches.clear()
	earned=0
	previous=info.best
	old_row=0
	close_call=0
	celebration=0
	previous_lane=1.0
	lift=0
	notice=0
	network_issue=false
	state="count"
	wait_left=1.65 if mode==1 else 1.1
	street.reset()
	board.mesh=street.shapes["Board"+str(style)]
	player.position=Vector3.ZERO

func _flush(end:=false) -> void:
	if run.tick==sent:
		if end and web and ticket>0: session.send_dash({"action":"quit","id":ticket})
		return
	# Input edges at the current tick belong to the next simulated range.
	var pending:=[]
	while not keys.is_empty() and keys.back()[0]>=run.tick:
		pending.push_front(keys.pop_back())
	if web and ticket>0:
		if not session.send_dash({"action":"step","id":ticket,"from":sent,"to":run.tick,"keys":keys,"end":end}):
			network_issue=true
			ticket=0
	keys=pending
	sent=run.tick

func _pause() -> void:
	touches.clear()
	lane_buffer=""
	if state in ["playing","count"]:
		if waiting_race:
			_flush(true)
			state="ready"
			wait_left=0
			waiting_race=false
			return
		_flush()
		state="paused"

func _finish() -> void:
	_flush(true)
	waiting_race=false
	if not web:
		info.best=maxi(info.best,int(run.distance()))
		if run.active: info.letters+=run.letters
		info.total+=run.drops
		info.score=maxi(info.score,run.score())
		get_tree().set_meta("mail_practice",info)
	state="over"
	wait_left=.36

func press(action: String) -> void:
	if action.length()==1 and action in Route.INPUTS:
		if state=="playing":
			if action in ["l","r"] and run.shift>0: lane_buffer=action
			else: _move(action)
		return
	match action:
		"go":
			if state=="paused":
				state="count"
				wait_left=.86
			elif state in ["ready","over"] and wait_left<=0:
				if web:
					state="wait"
					wait_left=5
					if not session.send_dash({"action":"begin","mode":Modes[mode]}):
						state="ready"
						wait_left=0
						network_issue=true
				else: _start(randi_range(1,999999))
		"pause": _pause()
		"menu":
			if state=="paused": _finish()
			state="ready"
			run=Route.new()
			street.reset()
			player.position=Vector3.ZERO
			notice=0
			if web: session.send_dash({"action":"card"})
			wait_left=0
		"card":
			if state=="ready":
				state="card"
				if web: session.send_dash({"action":"card"})
		"mode":
			if state=="ready" and web: mode=(mode+1)%4
			elif not web: _flash("Family routes need an online account",1.6)
		"ride":
			var next: int=(style+1)%4
			if COSTS[next]>info.letters:
				_flash("%d more letters for the next board"%(COSTS[next]-info.letters),2)
				style=0
			else: style=next
			board.mesh=street.shapes["Board"+str(style)]
		"mute": muted=not muted
		"exit":
			if state=="paused": _finish()
			var tree := get_tree()
			tree.set_meta("dash_return",true)
			if await TRAVEL.change(tree,"res://game/town.tscn")!=OK:
				tree.remove_meta("dash_return")
				_flash("Could not return. Try again.",2)
	panel.queue_redraw()

func _move(code: String) -> void:
	if keys.size()>=60: return
	keys.append([run.tick,code])
	if code=="u" and run.jump==0: _sound("jump")
	if code=="d": _sound("slide")
	if code=="b" and run.charges>0 and run.board==0: _sound("board")
	run.move(code)

func _input(e: InputEvent) -> void:
	if not is_node_ready() or (web and not session.admitted): return
	if session and is_instance_valid(session._panel) and session._panel.visible: return
	var key := ""
	if e is InputEventKey and e.pressed and not e.echo:
		key={KEY_A:"l",KEY_D:"r",KEY_W:"u",KEY_S:"d",KEY_UP:"u",KEY_DOWN:"d",KEY_LEFT:"l",KEY_RIGHT:"r",KEY_SPACE:"u",KEY_B:"b",KEY_SHIFT:"b",KEY_P:"pause",KEY_ESCAPE:"pause",KEY_ENTER:"go",KEY_R:"go",KEY_TAB:"mode",KEY_C:"card",KEY_Q:"exit"}.get(e.keycode,"")
	elif e is InputEventJoypadButton and e.pressed:
		key={JOY_BUTTON_DPAD_LEFT:"l",JOY_BUTTON_DPAD_RIGHT:"r",JOY_BUTTON_DPAD_UP:"u",JOY_BUTTON_DPAD_DOWN:"d",JOY_BUTTON_A:"u",JOY_BUTTON_B:"d",JOY_BUTTON_X:"b",JOY_BUTTON_Y:"mode",JOY_BUTTON_START:"pause",JOY_BUTTON_BACK:"exit"}.get(e.button_index,"")
	elif e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var axis:=0 if absf(e.axis_value)<.53 else int(signf(e.axis_value))
		if e.axis==JOY_AXIS_LEFT_X:
			if axis!=0 and axis_x==0: key="l" if axis<0 else "r"
			axis_x=axis
		else:
			if axis!=0 and axis_y==0: key="u" if axis<0 else "d"
			axis_y=axis
	elif e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=-1):
		var id: int=e.index if e is InputEventScreenTouch else -1
		if e.pressed:
			key=panel.hit(e.position)
			if key=="": touches[id]=e.position
		elif touches.has(id):
			if Time.get_ticks_msec()-last_tap<290: key="b"
			last_tap=Time.get_ticks_msec()
			touches.erase(id)
	elif e is InputEventScreenDrag or e is InputEventMouseMotion:
		var id: int=e.index if e is InputEventScreenDrag else -1
		if touches.has(id):
			var delta: Vector2=e.position-touches[id]
			if delta.length()>maxf(18,panel.factor*31):
				key=("l" if delta.x<0 else "r") if absf(delta.x)>absf(delta.y) else ("u" if delta.y<0 else "d")
				touches.erase(id)
	if key.is_empty(): return
	if state=="playing" and key not in ["l","r","u","d","b","pause","mute"]: return
	if state in ["ready","over","paused","card"]:
		if key=="u": key="go"
		if key in ["pause","d"]: key="go" if state=="paused" else ("exit" if state=="ready" else "menu")
		if key=="b" and state=="ready": key="ride"
		if state=="card" and key=="go": key="menu"
	if state in ["count","wait"] and key!="pause": return
	get_viewport().set_input_as_handled()
	press(key)

func _physics_process(dt: float) -> void:
	if web and session and session.admitted and session.skate_profile_id()!=account_id:
		press("exit")
		return
	if state in ["playing","count"] and session and is_instance_valid(session._panel) and session._panel.visible: _pause()
	wait_left=maxf(0,wait_left-dt)
	if state=="wait" and wait_left<=0:
		network_issue=true
		state="ready"
	if state=="count" and wait_left<=0:
		waiting_race=false
		state="playing"
	if state!="playing": return
	if lane_buffer!="" and run.shift==0:
		_move(lane_buffer)
		lane_buffer=""
	var letters:=run.letters
	var hits:=run.hits
	var drops:=run.drops
	var golden:=run.gold_deliveries
	var misses:=run.near_misses
	previous_lane=run.visual_lane()
	run.advance()
	if run.letters>letters: _sound("letter")
	if run.hits>hits:
		_sound("hit")
		bounce=.35
	if run.near_misses>misses and run.hits==hits:
		close_call=.34
		_sound("wind")
	if run.drops>drops:
		prize=run.gold_deliveries>golden
		_sound("gold" if prize else "delivery")
		celebration=1.0
	if run.sub==0 and run.hits==hits and run.row in [2,4,5]:
		learned|=1<<run.row
	if run.event!="":
		_flash(run.event,1.1)
		run.event=""
	if run.crashed: _finish()
	elif run.tick-sent>=30 or run.drops!=drops or run.row!=old_row and run.row%16==0: _flush()
	old_row=run.row

func _flash(text: String,duration: float) -> void:
	message=text
	notice=duration

func _process(dt: float) -> void:
	elapsed+=dt
	notice=maxf(0,notice-dt)
	if state!="paused":
		bounce=maxf(0,bounce-dt)
		close_call=maxf(0,close_call-dt)
		celebration=maxf(0,celebration-dt)
	if state!="paused": _render(minf(.1,dt))
	redraw-=dt
	if redraw<=0:
		redraw=.033
		panel.queue_redraw()

func _render(dt: float) -> void:
	var moving:=state=="playing"
	# Interpolate completed ticks. Predicting the next tick can draw the
	# bumper through the player before physics gets to resolve contact.
	var alpha:=Engine.get_physics_interpolation_fraction() if moving else 1.0
	var dist:=maxf(0.0,run.distance()-(1.0-alpha)*12.0/run.period)
	if run.stop_distance>=0: dist=run.stop_distance
	street.step(run,dt,dist)
	var ready:=state in ["ready","card","wait"]
	var x: float=0.0 if ready else (run.lane-1)*Street.LANE
	player.position.x=0.0 if ready else (lerpf(previous_lane,run.visual_lane(),alpha)-1.0)*Street.LANE
	var target_y:=0.0
	var frac:=float(run.sub)/run.period
	if run.roof==run.occupied_lane(): target_y=2.0
	elif run.upcoming.blocks[run.occupied_lane()]=="ramp": target_y=clampf((frac-.60)*5,0,2)
	if run.passed_roof and frac<.14 and not run.crashed: target_y=2*(1-frac/.14)
	if run.flying(): target_y=3.28
	lift=move_toward(lift,target_y,dt*8.5)
	var jump:=sin(PI*run.jump/run.arc)*(2.92 if run.boost and run.power==1 else (2.16 if run.arc==48 else 1.64))
	# A successful hop is judged at the crossing. Keep the feet or deck
	# clear of the whole obstacle as the leading and trailing edges pass.
	var past:=dist-run.row*12.0
	if run.jump and run.upcoming.blocks[run.occupied_lane()]=="hop":
		jump=maxf(jump,1.16*smoothstep(9.1,10.84,past))
	if run.passed_jump:
		jump=maxf(jump,1.16*(1.0-smoothstep(1.16,2.9,past)))
	if run.flying(): jump=0.0
	var riding:=run.board>0 or run.express>0 or (run.boost>0 and run.power==4)
	var duck:=run.slide>0 and moving
	var on_deck:=ready or (riding and not run.flying())
	rider.visible=on_deck
	avatar.visible=not on_deck
	if on_deck:
		var steer:=clampf((x-player.position.x)*.37,-1.0,1.0)
		var heading:=-2.04 if ready else -steer*.28
		var travel:=Vector3(2,0,3.6) if ready else Vector3(steer*.35,0,-1.0)
		var ground:=Vector3.UP.rotated(Vector3.FORWARD,steer*.09)
		if not ready and target_y>0 and target_y<2: ground=Vector3(0,1,.33).normalized()
		rider.present(dt,heading,ground,0.0,0.0 if ready else 12.0,steer,false,jump>0,Basis.IDENTITY,false,false,Basis.IDENTITY,0.0,0,travel,duck)
		if duck: rider.scale.y=.69
	player.position.y=lift+jump
	if run.above & (1<<run.occupied_lane()): player.position.y=maxf(player.position.y,2.42)
	avatar.position.y=0.0
	avatar.rotation.y=lerp_angle(avatar.rotation.y,0.0 if ready else PI+clampf((x-player.position.x)*.17,-.34,.34),minf(1,dt*13))
	avatar.rotation.x=lerp(avatar.rotation.x,-.91 if duck else 0.0,minf(1.0,dt*20))
	avatar.rotation.z=0.0 if run.crashed else clampf((x-player.position.x)*.11,-.25,.25)
	if duck: avatar.position.y+=.19
	var clip:="idle"
	if moving:
		clip="walk"
		if run.jump>0 or run.flying(): clip="jump" if run.jump>20 else "fall"
		elif riding or duck: clip="idle"
	clip=Looks.GROUND_MOTION.prepare(avatar,anim,clip,Vector3(0,0,-5.4),dt)
	if anim.current_animation!=clip and anim.has_animation(clip): anim.play(clip,.075)
	shadow.position.x=player.position.x
	shadow.position.y=.032+(lift if not run.flying() else 0.0)
	pack.visible=run.flying() and not run.balloon
	lifted.visible=run.balloon>0
	lifted.rotation.z=.08*sin(elapsed*5)
	parcel.visible=run.parcel
	parcel.position.z=.65 if pack.visible else .32
	halo.visible=run.shield>0 and not run.crashed
	if pet:
		pet.position=player.position+Vector3(.92,0,.44)
		pet.rotation.y=avatar.rotation.y
		Pets.animate(pet,3.5 if moving else 0.0)
	var focus:=Vector3(player.position.x*.63,.78+lift*.65,-7)
	var target:=Vector3(player.position.x*.7,3.67+lift*.75+jump*.18,6.29)
	if ready:
		target=Vector3(1.79,1.89,3.62)
		focus=Vector3(-2.07,1.16,-.91)
	camera.position=camera.position.lerp(target,1-exp(-dt*8))
	camera.look_at(focus)
	camera.rotation.z=bounce*.055*sin(elapsed*51)+sin(close_call*PI/.34)*.014*(run.lane-run.from_lane)
	for i in bursts.size():
		var piece: Node3D=bursts[i]
		piece.visible=celebration>0 and (prize or i<10+mini(12,run.chain*3))
		if not piece.visible: continue
		var t:=1.0-celebration
		var radius:=(2.4 if prize else 1.8)*sqrt(t)*(1.0+.24*(i%4))
		piece.position=Vector3(sin(i*2.4)*radius,1.4+(5.3+i%6)*t-11*t*t,cos(i*2.4)*radius)
		piece.rotation=Vector3(t*8+i,t*5,i+t*9)
		piece.scale=Vector3.ONE*(.48 if i%4==0 else 1.0)*minf(1.0,celebration*3.0)
	for i in peers.size():
		var buddy: Node3D=peers[i]
		buddy.visible=false
		if not moving: continue
		if mode==2 and i==0 and run.row<ghost.length():
			buddy.visible=true
			buddy.get_node("NameTag").text=rival
			buddy.position=buddy.position.lerp(Vector3((int(ghost[run.row])-1)*Street.LANE,0,-4),minf(1,dt*10))
		elif i<others.size():
			buddy.get_node("NameTag").text=others[i][0]
			var lead:=float(others[i][1])-dist/12.0
			buddy.visible=lead>=-.4 and lead<6
			buddy.position=buddy.position.lerp(Vector3((int(others[i][2])-1)*Street.LANE,0,-4-lead*12),minf(1,dt*7))
		buddy.rotation.y=PI

func _exit_tree() -> void:
	get_viewport().scaling_3d_scale=last_scale
	if is_instance_valid(session): session.suspend_zone_for(self)

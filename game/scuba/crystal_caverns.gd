extends Node3D
## Personal mirror circuits in a continuous, shared swimming space.
const ART:=preload("res://game/scuba/cavern_art.gd")
const PATH:=preload("res://game/scuba/prism_path.gd")
const HALL:=preload("res://game/scuba/prism_hall.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const EXIT:=Vector3(-29,-23,-152)
var reef: Node3D
var account: Node
var halls: Array[HALL]=[]
var panel:=preload("res://game/scuba/prism_panel.gd").new()
var left:=Button.new()
var right:=Button.new()
var record:=0
var stage:=0
var current:=-1
var selected:=-1
var pending:=false
var _wait:=0.0
var _cool:=0.0
var _touch:=false
var _prepared:=false
var _was_near:=false
var _clock:=0.0
var _lamp: Node3D
var _halo: MeshInstance3D
var _light: OmniLight3D
var _turn_sound:=AudioStreamPlayer.new()
var framing:=0.0

func setup(scene: Node3D,session: Node) -> void:
	name="CrystalCaverns"
	reef=scene
	account=session
	reef.add_child(self)
	if account!=null and account.has_signal("mirror_reply"): account.mirror_reply.connect(_reply)
	var stream: RefCounted=reef.art.stream
	halls.resize(3)
	stream.add("CavernShell",Rect2(-52,-150,44,75),_build_shell)
	for i in 3:
		var center:=PATH.flat(PATH.RULES.data.rooms[i].center)
		stream.add("Hall"+str(i),Rect2(center-Vector2(16,13),Vector2(32,26)),_build_hall.bind(i),
			"res://game/scuba/reef_kit/hall-%d.res"%i,stream.LIFE,_release_hall.bind(i))
	stream.add("CavernLift",Rect2(-32,-154,6,5),_build_lift,"",stream.GARDEN)
	HALL.piece(self,ART.new().sand())
	_lamp=HALL.piece(self,ART.new().lamp())
	_lamp.scale=Vector3.ONE*.48
	_lamp.hide()
	_light=OmniLight3D.new()
	_light.light_color=ART.ICE
	_light.omni_range=6
	_light.light_energy=2.25
	_lamp.add_child(_light)
	var shine:=ShaderMaterial.new()
	shine.shader=HALL.LIGHT
	shine.set_shader_parameter("tint",PATH.COLORS[1])
	shine.set_shader_parameter("glow",true)
	_halo=HALL.piece(_lamp,QuadMesh.new())
	_halo.material_override=shine
	add_child(_turn_sound)
	if DisplayServer.get_name()!="headless":
		_turn_sound.stream=_click()
		_turn_sound.volume_db=-12
	reef.hud.add_child(panel)
	for b in [left,right]:
		b.focus_mode=Control.FOCUS_NONE
		reef.hud.add_child(b)
		b.hide()
	left.pressed.connect(turn.bind(-1))
	right.pressed.connect(turn.bind(1))

func _build_shell(_asset: Resource) -> Node3D:
	var rock:=HALL.piece(self,ART.new().shell())
	rock.create_trimesh_collision()
	rock.get_child(0).get_child(0).shape.backface_collision=true
	var arch:=HALL.piece(rock,ART.new().portal(ART.ICE),PATH.HOME)
	var welcome:=Label3D.new()
	welcome.text="CRYSTAL CAVERNS"
	welcome.modulate=ART.ICE
	welcome.position=Vector3(0,2.8,.83)
	welcome.pixel_size=.006
	welcome.outline_size=14
	welcome.font_size=52
	welcome.visibility_range_end=23
	welcome.visibility_range_begin=4.6
	arch.add_child(welcome)
	return rock

func _build_hall(kit: Resource,i: int) -> Node3D:
	var hall:=HALL.new()
	add_child(hall)
	hall.setup(i,kit)
	halls[i]=hall
	hall.show_path(record,false)
	return hall

func _release_hall(i: int) -> void:
	if panel.hall==halls[i]: panel.hall=null
	halls[i]=null

func _build_lift(_asset: Resource) -> Node3D:
	var vent:=Node3D.new()
	add_child(vent)
	var spire:=HALL.piece(vent,ART.new().prism(ART.ICE),EXIT+Vector3.DOWN*4.8)
	spire.scale=Vector3.ONE*2.0
	var spray:=CPUParticles3D.new()
	spray.position=EXIT-Vector3.UP*3
	spray.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents=Vector3(1.46,.2,1.46)
	spray.amount=118
	spray.gravity=Vector3.ZERO
	spray.direction=Vector3.UP
	spray.spread=2
	spray.lifetime=6.2
	spray.preprocess=6.2
	spray.initial_velocity_min=4
	spray.initial_velocity_max=4.2
	var mesh:=SphereMesh.new()
	mesh.radial_segments=6
	mesh.rings=3
	mesh.radius=.088
	mesh.height=.176
	var film:=StandardMaterial3D.new()
	film.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	film.albedo_color=Color(.69,1,1,.55)
	mesh.material=film
	spray.mesh=mesh
	vent.add_child(spray)
	return vent

func lift(p: Vector3) -> float:
	if p.z> -150: return 0
	var distance:=Vector2(p.x-EXIT.x,p.z-EXIT.z).length()
	return 6.8*(1.0-smoothstep(1.25,2.3,distance))

func _click() -> AudioStreamWAV:
	# A short glass tap, with the higher partial fading first.
	var sound:=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=22050
	var bytes:=PackedByteArray()
	bytes.resize(2*9261)
	for i in 9261:
		var t:=float(i)/sound.mix_rate
		var v:=sin(TAU*705*t)*exp(-13*t)+.38*sin(TAU*1907*t)*exp(-32*t)
		bytes.encode_s16(2*i,roundi(v*16400*smoothstep(0,.004,t)))
	sound.data=bytes
	return sound

func layout(s: float,area: Vector2,touch: bool,row: float) -> void:
	_touch=touch
	panel.layout(s,area)
	for i in 2:
		var b:=right if i else left
		UI.button(b,s,i==1)
		b.size=Vector2(111,44)*s
		b.position=Vector2(12+117*i,row+(100 if touch else 50))*s

func _read() -> int:
	if account!=null: return int(account.prism_log) if account.get("admitted") and account.get("prism_log")!=null else 0
	return reef._profile.snapshot().get("prism_log",0) if reef._profile!=null else 0

func _sync(animate: bool) -> void:
	var previous:=stage
	record=_read()
	stage=record>>9
	for i in 3:
		if halls[i]!=null and (not _prepared or i==previous or i==stage or not animate):
			halls[i].show_path(record,animate and i==previous)
	_prepared=true
	if animate:
		if _turn_sound.stream!=null:
			_turn_sound.pitch_scale=1.42 if stage>previous else .94
			_turn_sound.play()
		if stage>previous:
			var room: Dictionary=PATH.RULES.data.rooms[previous]
			var prize:=int(room.stars)
			_banner(("Prism Lantern unlocked" if stage==3 else room.title+" lit")+"   ·   +%d Stars"%prize)

func _banner(title: String) -> void:
	reef.treasure_banner.text=title
	reef.treasure_banner.add_theme_color_override("font_color",UI.GOLD)
	reef._banner_time=3.4
	reef.treasure_banner.show()

func _reply(ok: bool) -> void:
	if not pending: return
	pending=false
	_sync(ok)
	if not ok: _banner("Turn missed. Move closer and retry.")

func can_turn() -> bool:
	return current>=0 and current==stage and selected>=0 and not reef.valley.riding and not reef.canyon.ride.riding and not reef.nursery.riding and not reef.cargo.towing

func turn(direction: int) -> void:
	if not reef.swim_controls_active() or not can_turn() or pending or _cool>0: return
	if reef.diver.position.distance_to(halls[current].mirrors[selected].position)>PATH.RULES.data.reach: return
	_cool=.21
	pending=true
	_wait=5
	if account!=null:
		if not account.turn_mirror(record,selected,direction): _reply(false)
	else: _reply(PATH.turn(reef._profile,record,selected,direction)>=0)

func _chamber(p: Vector3) -> int:
	if p.z> -75 or p.z< -150 or p.x>0: return -1
	for i in range(1,ART.RIBS.size()):
		var a: Array=ART.RIBS[i-1]
		var b: Array=ART.RIBS[i]
		if p.z<b[1]: continue
		var t:=inverse_lerp(a[1],b[1],p.z)
		if absf(p.x-lerpf(a[0],b[0],t))>lerpf(a[2],b[2],t)+.4: return -1
		if p.y> -29.5+lerpf(a[3],b[3],t): return -1
		return 0 if p.z>=-104 else 1 if p.z>=-128 else 2
	return -1

func _nearest(hall: HALL,p: Vector3) -> int:
	var dist:=float(PATH.RULES.data.reach)
	var index:=-1
	for i in hall.mirrors.size():
		var d:=p.distance_to(hall.mirrors[i].position)
		if d<dist:
			dist=d
			index=i
	return index

func _next(hall: HALL) -> int:
	for i in hall.path.missed:
		if i>=0: return i
	for i in hall.mirrors.size():
		if hall.path.used.has(i) and hall.angles[i]!=hall.room.lit[i]: return i
	return 0

func home(_p: Vector3) -> Vector3:
	if current<0: return PATH.HOME
	if current==0: return PATH.HOME+Vector3.BACK*3
	return PATH.door(PATH.RULES.data.rooms[current-1])+Vector3.BACK*.65

func entrance(p: Vector3) -> Vector3:
	if p.x< -15 and p.x> -38 and p.z< -24 and p.z> -64 and p.y<reef.art.floor_at(p)+10:
		for i in range(reef.cargo.TRAIL.size()-2,0,-1):
			var pos: Vector3=reef.cargo.TRAIL[i]
			if pos.z<p.z-1.3: return pos
	if p.z> -62:
		if p.z> -24: return Vector3(-21.65,-15,-26)
		return Vector3(-9,-20,-69)
	if p.z< -78 and p.y> -18: return Vector3(-21,-10,-69)
	if p.z> -74 and p.distance_to(Vector3(-21,-25,-70))>6: return Vector3(-21,-25,-70)
	return PATH.HOME

func bearing() -> Dictionary:
	if current<0 or reef.cargo.towing: return {}
	if current>stage: return {"label":"Surface","point":EXIT}
	if current<stage:
		var dest:=PATH.door(halls[current].room)
		if current==2 and reef.diver.position.z< -148: dest=EXIT
		return {"label":"Open arch","point":dest+Vector3.FORWARD*.7}
	var index:=_next(halls[current])
	if selected==index: return {}
	return {"label":"Mirror "+str(index+1),"point":halls[current].mirrors[index].position}

func _lantern(p: Vector3,dt: float) -> void:
	_lamp.visible=stage==3 and p.y< -1.1 and not reef.valley.riding and not reef.canyon.ride.riding and not reef.nursery.riding
	if not _lamp.visible: return
	var dest:=p+Vector3(1.02,.58+.091*sin(_clock*2.7),.31).rotated(Vector3.UP,reef._yaw)
	if _lamp.position.distance_to(dest)>4: _lamp.position=dest
	else: _lamp.position=_lamp.position.lerp(dest,1-exp(-dt*9))
	_lamp.rotation.y=_clock
	_light.light_color=Color.from_hsv(fposmod(_clock*.074,1),.49,1)
	_halo.scale=Vector3.ONE*(5.6+.4*sin(_clock*2))

func update(dt: float,blocked: bool) -> void:
	_clock+=dt
	_cool=maxf(0,_cool-dt)
	if pending:
		_wait-=dt
		if _wait<=0: _reply(false)
	if not _prepared or (account!=null and not pending and record!=_read()): _sync(false)
	var p: Vector3=reef.diver.position
	_lantern(p,dt)
	var was:=current
	current=_chamber(p)
	framing=lerpf(framing,1.0 if current>=0 else 0.0,1-exp(-dt*5.6))
	selected=-1
	# The closed stone doors hide the halls behind them. Keep their state
	# and collision ready so the next room appears as soon as the gate opens.
	for i in halls.size():
		if halls[i]!=null: halls[i].visible=i<=stage or i==current or (i==2 and p.z< -146)
	if was>=0 and was!=current and halls[was]!=null: halls[was].mark(-1)
	if current>=0:
		var h:=halls[current]
		if current==stage:
			selected=_nearest(h,p)
			h.mark(selected if selected>=0 else _next(h))
		else: h.mark(-1)
	if _was_near!=can_turn():
		_was_near=can_turn()
		reef._layout()
	var active:=can_turn() and not blocked
	left.visible=active
	right.visible=active
	panel.visible=not blocked and current>=0 and current==stage and not reef.cargo.towing and not reef.valley.riding and not reef.canyon.ride.riding and not reef.nursery.riding
	if active:
		reef.cargo.button.hide()
		reef.cargo.signal_button.hide()
		left.text="Left" if _touch else "B   Left" if reef._pad_hint else "Q   Left"
		right.text="Right" if _touch else "X   Right" if reef._pad_hint else "E   Right"
		left.disabled=pending
		right.disabled=pending
	if not panel.visible: return
	var h:=halls[current]
	var tip: String=["Light the star","Link both mirrors","Light both stars together"][current]
	if pending: tip="Turning mirror…"
	elif selected>=0 and not h.path.used.has(selected): tip="Bring light to this mirror"
	elif selected>=0 and _next(h)!=selected: tip="Follow the beam"
	panel.track(h,selected,record,tip,p,reef._yaw)

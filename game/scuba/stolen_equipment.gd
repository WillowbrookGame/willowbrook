extends Node3D
## Shared otter chase. A crew can split the call and intercept the bubble.
const GAME:=preload("res://game/scuba/otter_game.gd")
const MODEL:=preload("res://game/scuba/pockets.gd")
const METER:=preload("res://game/scuba/paw_meter.gd")
var reef: Node3D
var session: Node
var meter:=METER.new()
var pockets: MODEL
var pieces: Array[MeshInstance3D]=[]
var bubble: MeshInstance3D
var event: Dictionary={}
var state: Dictionary={}
var cycle:=-1
var found:=-1
var miss:=-1
var pulse:=-1
var cooldown:=0.
var announced:=false
var active:=false
var flip_at:=-10.
var distance:=INF
var previous_cue:=-1
var collection:=0
var recovered_gear:=false
var framing:=0.
var shoulder:=1.
var _frame_target:=0.

func setup(room: Node3D) -> void:
	reef=room
	name="StolenEquipment"
	reef.add_child(self)
	meter.hide()
	reef.hud.add_child(meter)
	for i in 2: meter.buttons[i].pressed.connect(act.bind(i))

func bind(peer: Node) -> void:
	session=peer
	if is_instance_valid(session) and session.has_signal("gear_reward"):
		session.gear_reward.connect(_reward)

func _build() -> void:
	pockets=MODEL.new()
	add_child(pockets)
	pockets.build()
	bubble=MODEL.part(self,MODEL.ART.new().capsule())
	for id in event.gear.items:
		pieces.append(MODEL.part(self,MODEL.ART.new().gear(int(id))))

func _release() -> void:
	if pockets==null: return
	pockets.queue_free()
	pockets=null
	bubble.queue_free()
	bubble=null
	for part in pieces: part.queue_free()
	pieces.clear()

func _chime(pitch: float) -> void:
	reef.nursery._chime(pitch)

func _banner(text: String) -> void:
	reef.city._banner(text)

func _reward(stars: int,prize: int) -> void:
	if stars==0:
		_banner("Couldn’t save gear   ·   Try again")
		return
	recovered_gear=true
	var mask:=_mask()
	var title: String=("Rare! " if GAME.rare(prize) else "")+GAME.TITLES[prize]
	var detail:="%d / %d collected"%[GAME.count(mask),GAME.TOTAL]
	if collection&(1<<prize): detail="Already in your case"
	elif mask==GAME.FULL: detail="All 15 collected!"
	elif (mask^collection)&(1<<GAME.TROPHY): detail="Pockets trophy unlocked"
	collection=mask
	_banner(title+"   ·   +%d Stars\n"%stars+detail)
	_chime(1.82 if GAME.rare(prize) else 1.42)

func _mask() -> int:
	if is_instance_valid(reef._photo_account): return int(reef._photo_account.get("gear_log"))
	return reef._profile.snapshot().get("gear_log",0) if reef._profile!=null else 0

func _free() -> bool:
	return reef.sub._free() and not reef.cargo.tracking and not reef.boarding.in_reach() and not reef.rescue.can_act() and not reef.kingdom.can_act()

func target() -> Dictionary:
	if state.is_empty() or reef.cargo.tracking or reef.cargo.towing or reef.valley.race.active(): return {}
	if active and distance<2.6 and state.flying: return {}
	if active and not state.flying and reef.camera.is_position_in_frustum(state.point): return {}
	return {"point":state.point,"label":GAME.TITLES[GAME.item(event.gear)] if state.flying else "Pockets"}

func status() -> String:
	if state.is_empty(): return ""
	if reef.valley.riding and distance<10: return "Dismount to play with Pockets"
	if not (active or reef.sonar.enabled and _free()): return ""
	return "Gear %d/3   ·   %ds"%[found,event.remaining]

func _can_play() -> bool:
	return _free() and reef.swim_controls_active()

func act(side: int) -> void:
	if not active or cooldown>0 or not _can_play(): return
	var move:=side
	if state.flying:
		if side!=1 or not _catchable(): return
		move=2
	else:
		if not _answerable(): return
		if int(state.pattern[state.step])!=side:
			miss=state.turn
			_chime(.64)
	cooldown=.25
	_play(move)

func _play(move: int) -> void:
	if is_instance_valid(session) and session.admitted:
		session.gear_play(cycle,found,state.turn,state.step,move)
	elif not OS.has_feature("web") and reef._photo_account==null:
		var reward: Dictionary=reef.encounters.otter.play(1,reef.diver.position,event,cycle,found,state.turn,state.step,move)
		if not reward.is_empty():
			var ok:=GAME.award(reef._profile,reward.stars,reward.prize)
			_reward(reward.stars if ok else 0,reward.prize)

func _catchable() -> bool:
	var cfg: Dictionary=GAME.TABLE.data.gear
	return state.age>=cfg.catchDelay and distance<cfg.catchRange-.3

func _answerable() -> bool:
	return not state.listen and not state.waiting and state.turn!=miss and distance<GAME.TABLE.data.gear.reach-.48

func _show_meter(pad: bool) -> void:
	var cfg: Dictionary=GAME.TABLE.data.gear
	var mode:="watch"
	var label:=""
	var bar: float=1.-state.part/cfg.turn
	var cues:=""
	var n: int=state.pattern.length()
	var id:=GAME.item(event.gear)
	var item: String=GAME.TITLES[id]
	if state.flying:
		mode="chase"
		bar=1.-state.age/cfg.flight
		label="Chase the "+item.to_lower()+"   ·   %ds"%ceili(cfg.flight-state.age)
		if _catchable():
			label=item+" in reach!"
			mode="catch"
	elif state.waiting:
		mode="wait"
		label="Pockets has the "+item.to_lower()
	elif state.listen:
		label=("Rare!   ·   " if GAME.rare(id) else "Watch the paws   ·   ")+item
		cues=state.pattern.left(pulse+1) if pulse>=0 else state.pattern
		cues+="?".repeat(n-cues.length())
	elif state.turn==miss:
		mode="miss"
		label="Oops! Watch the next call"
	else:
		cues=state.pattern.left(state.step)+"?".repeat(n-state.step)
		if _answerable():
			mode="repeat"
			label="Repeat the pattern"
		else:
			mode="closer"
			label="Swim closer to answer"
	meter.display(label,cues,pulse,bar,mode,pad,GAME.rare(id))
	if pulse>=0 and previous_cue!=pulse: _chime(.87+.28*int(state.pattern[pulse]))
	previous_cue=pulse

func _pose(t: float,p: Vector3,at: Vector3,eye: Vector3) -> void:
	var g: Dictionary=event.gear
	var dir:=at.direction_to(GAME.position_at(g.seed,t+.04))
	pockets.position=at
	var side:=-1
	if pulse>=0: side=int(state.pattern[pulse])
	pockets.swim(t,p-at,dir,side,clampf((t-flip_at)*.78,0,1))
	for piece in pieces: piece.hide()
	bubble.hide()
	if found==3: return
	var gear:=pieces[found]
	gear.show()
	if state.flying:
		bubble.show()
		bubble.position=state.point
		var view:=bubble.global_position.direction_to(eye)
		var up:=Vector3.UP if absf(view.y)<.99 else Vector3.RIGHT
		if view.is_zero_approx(): return
		bubble.look_at(eye,up)
		bubble.rotate_object_local(Vector3.FORWARD,t*.8)
		gear.position=state.point
		gear.look_at(eye,up,true)
		gear.rotate_object_local(Vector3.UP,sin(t*3)*.46)
		gear.scale=Vector3.ONE*1.14
	else:
		gear.transform=pockets.transform*pockets.pose_root.transform*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.78),Vector3(0,-.30,.624))

func update(dt: float,blocked: bool) -> void:
	_advance(dt,blocked,reef.reef_event,reef.diver.position,reef.camera.global_position,reef._pad_hint,reef.sonar.enabled)

func _announce() -> void:
	if not reef.treasure_banner.visible:
		announced=true
		_banner("Pockets took our gear!   ·   Check Sonar")

func _focus(p: Vector3) -> void:
	if active: reef.cargo.button.hide()
	# Move to one shoulder when looking toward Pockets. Keep the yaw
	# and swim heading under player control throughout the chase.
	var local: Vector3=(state.point-p).rotated(Vector3.UP,-reef._yaw)
	if framing<.01: shoulder=-1. if local.x<0 else 1.
	_frame_target=(1.-smoothstep(6.,10.,distance))*smoothstep(-1.5,1.6,-local.z)

# All movement and interaction tests use Reef metres. Only the billboard
# orientation needs the camera's absolute position in the enclosing world.
func _advance(dt: float,blocked: bool,slot: Dictionary,p: Vector3,eye: Vector3,pad: bool,sonar: bool) -> void:
	event=slot
	var show_meter:=false
	framing=move_toward(framing,_frame_target,dt*2.15)
	_frame_target=0.
	active=false
	pulse=-1
	var before:=state
	state={}
	if event.id!="gear":
		meter.hide()
		_release()
		cycle=-1
		return
	var g: Dictionary=event.gear
	var t: float=event.time
	var cfg: Dictionary=GAME.TABLE.data.gear
	var at:=GAME.position_at(g.seed,t)
	if cycle!=event.cycle:
		cycle=event.cycle
		announced=false
		miss=-1
		cooldown=0
		found=int(g.found)
		collection=_mask()
		_release()
		flip_at=-10.
	if found!=int(g.found):
		found=int(g.found)
		flip_at=t
	var range_to_otter:=at.distance_to(p)
	if range_to_otter<52 and pockets==null: _build()
	if range_to_otter>65: _release()
	cooldown=maxf(cooldown-dt,0.)
	if found<3:
		state=GAME.state(g,t)
		distance=p.distance_to(state.point)
		if not state.flying and not state.waiting and state.part<state.pattern.length()*cfg.beat:
			pulse=floori(state.part/cfg.beat)
		var free:=not blocked and _free()
		if free and not announced and t>2 and range_to_otter<58: _announce()
		var near: bool=distance<(22 if state.flying else (11.5 if sonar else 8.6))
		if free and near:
			show_meter=true
			active=distance<8.6
			_focus(p)
			_show_meter(pad)
			if not before.is_empty() and not before.flying and state.flying: _chime(1.5)
			elif not state.flying and state.step>before.get("step",0): _chime(1.+.1*state.step)
	meter.visible=show_meter
	if pockets!=null: _pose(t,p,at,eye)

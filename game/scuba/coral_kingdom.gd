extends Node3D
## Two optional rescues share a stretch of reef and the normal swim controls.
const SCHOOL := preload("res://game/scuba/coral_school.gd")
const HOLLOW := preload("res://game/scuba/hermit_hollow.gd")
const REWARD := preload("res://game/scuba/coral_rewards.gd")
const SHOWCASE := preload("res://game/scuba/reef_prizes.gd")
var prizes: Dictionary = REWARD.EMPTY.duplicate(true)
var award := SHOWCASE.new()
var pearls := preload("res://game/scuba/pearl_trail.gd").new()
var _pickup := false
var _round_id := 0
const HINT := preload("res://game/scuba/turtle_hint.gd")
const UI := preload("res://game/scuba/dive_style.gd")
var school := SCHOOL.new()
var hollow := HOLLOW.new()
var button := Button.new()
var meter := HINT.new()
var reef: Node3D
var flags := 0
var wide := 0.0
var view_offset := Vector3.ZERO
var view_yaw := 0.0
var _shoulder := 0.0
var _account: Node
var _touch := false
var _cool := 0.0
var _pending := -1
var _timeout := 0.0
var _retry := -1
var _friends: Array[Vector3] = []
var _celebrate := 0.0
var _message := ""
var _show_hollow := false
var _show_school := false

func begin(scene: Node3D) -> void:
	name = "CoralKingdom"
	reef = scene
	reef.add_child(self)
	add_child(pearls)
	add_child(school)
	school.setup(reef)
	add_child(hollow)
	reef.hud.add_child(meter)
	reef.hud.add_child(award)
	award.hide()
	button.name = "KingdomAction"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(interact)
	button.hide()
	reef.hud.add_child(button)

# Bind once, after every crab and shell exists. Until then the inactive
# viewport owns all of the pieces and can discard them without a reply.
func add_hermit(account: Node) -> bool:
	if not hollow.add_next(): return false
	_account = account
	if _account!=null:
		_account.coral_reply.connect(_reply)
		_restore(_account.coral_rescues)
	else: _restore(reef._profile.snapshot().get("coral_rescues",0) if reef._profile!=null else 0)
	return true

func _restore(saved: int) -> void:
	flags = saved
	_pending = -1
	_retry = -1
	_celebrate = 0
	school.reset((flags&1)!=0)
	prizes = _prizes()
	hollow.restore(flags,prizes)

func _prizes() -> Dictionary:
	if _account!=null:
		return _account.coral_prizes.duplicate(true) if not _account.coral_prizes.is_empty() else REWARD.EMPTY.duplicate(true)
	return reef._profile.snapshot().coral_prizes if reef._profile!=null else REWARD.EMPTY.duplicate(true)

func layout(s: float, area: Vector2, touch: bool) -> void:
	_touch = touch
	UI.button(button,s,true)
	button.size = Vector2(222,46)*s
	var y := area.y-114
	if touch: y = 263 if area.x<440 else area.y-72
	button.position = Vector2((area.x-222)*.5,minf(y,area.y-48))*s
	meter.layout(s,area)
	award.fit(s,area)

func _available() -> bool:
	return reef.swim_controls_active() and not reef.nursery.riding and not reef.valley.riding and not reef.cargo.towing and not reef.rescue.near_rescue() and (reef._profile!=null if _account==null else _account.admitted)

func busy() -> bool:
	return school.active or _pending>=0 or _retry>=0

func nearby() -> bool:
	var at: Vector3 = reef.diver.position
	return busy() or _show_school or _show_hollow or _cool>0

func _in_hollow(at: Vector3) -> bool:
	return at.x< -25.5 and at.z>=24 and at.z<=42.4

func _action() -> String:
	if not _available() or _pending>=0: return ""
	var at: Vector3 = reef.diver.position
	if _retry>=0:
		if _retry==0 and at.distance_to(school.path.back())<=8.6: return "Retry save"
		if _retry>0 and hollow.near_crab(at)==_retry-1: return "Retry save"
		return ""
	if school.active: return "Pause herding"
	if _in_hollow(at): return hollow.action(at)
	if at.distance_to(school.center)<6.4 or (school.split and at.distance_to(school.strays)<6.4):
		if school.housed: return "Herd again" if _celebrate<=0 else ""
		return "Herd sunfins" if school.leg==0 else "Resume herding"
	return ""

func can_act() -> bool:
	return _cool<=0 and not _action().is_empty()

func interact() -> void:
	if not can_act(): return
	_cool = .35
	_celebrate = 0
	reef.cargo.tracking = false
	var at: Vector3 = reef.diver.position
	if _retry>=0:
		_save(_retry)
	elif school.active:
		school.active = false
	elif _in_hollow(at):
		var who := hollow.interact(at)
		if who>=0: _save(who+1)
	elif school.housed:
		school.reset(false)
		_tell("Find the sunfins by the peach arch")
	else:
		hollow.asked = -1
		school.active = true
		school.motion = Vector3.ZERO

func _tell(text: String) -> void:
	_message = text
	_celebrate = 3.0

func _save(site: int, pickup := false) -> void:
	_retry = -1
	_pending = site
	_pickup = pickup
	_round_id = int(prizes.wins[site])+1
	_timeout = 5
	if _account!=null:
		if not _account.save_coral_rescue(site,_round_id,pickup): _reply(false)
	else:
		_reply(reef._profile!=null and REWARD.save(reef._profile,site,_round_id,pickup))

func _reply(ok: bool) -> void:
	if _pending<0: return
	var site := _pending
	_pending = -1
	var saved := _prizes()
	var valid: bool = (int(saved.bag)&(1<<(site-1)))!=0 if _pickup else saved.wins[site]==_round_id
	if not valid or not ok:
		if _pickup:
			hollow.retry_later()
			_tell("Shell not saved • swim back to retry")
		else: _retry = site
		return
	var earned := REWARD.amount(prizes.wins,site)
	var full_set := not REWARD.complete(prizes.wins) and REWARD.complete(saved.wins)
	prizes = saved
	if not _pickup: flags |= 1<<site
	hollow.restore(flags,prizes)
	if _pickup:
		_tell("Found a "+HOLLOW.KINDS[site-1]+"!   Saved")
		return
	if site==0: school.reset(true)
	else: hollow.crabs[site-1].joy = 2.6
	var balance: int = _account.saved_stars() if _account!=null else reef._profile.get_stars()
	award.reveal(site,prizes.wins,earned,balance,full_set)
	_tell("Royal pearl trail unlocked!" if full_set else "The school is home!" if site==0 else HOLLOW.NAMES[site-1]+" loves the shell!")

func target(at: Vector3) -> Dictionary:
	if _retry==0: return {"label":"Crown Garden","point":school.path.back()}
	if _retry>0: return {"label":"Crab","point":hollow.crabs[_retry-1].position}
	if school.active: return school.target()
	if _in_hollow(at) or hollow.bag!=0 or school.housed:
		var crab := hollow.target(at)
		if not crab.is_empty(): return crab
	if not school.housed: return school.target()
	return {"label":"Crown","point":school.center}

func bearing() -> Dictionary:
	var at: Vector3 = reef.diver.position
	if not _available() or reef.sonar.enabled or _pending>=0 or _celebrate>0: return {}
	if not busy() and (at.x> -9 or at.z<16 or at.z>64 or at.y< -10): return {}
	if school.housed and hollow.bag==0 and (flags&14)==14: return {}
	if button.visible and not busy(): return {}
	var goal := target(at)
	if goal.is_empty() or at.distance_to(goal.point)<(1.1 if school.active else 2.6): return {}
	return goal

func _hints(at: Vector3) -> void:
	var text := _action()
	button.visible = not text.is_empty()
	if button.visible:
		button.text = ("" if _touch else ("X   " if reef._pad_hint else "E   "))+text
	if _pending>=0: meter.display("Coral Kingdom","Saving rescue…",1,false)
	elif _retry>=0: meter.display("Save interrupted","Return to the marker and retry",0,true)
	elif _celebrate>0: meter.display("Coral Kingdom",_message,1,false)
	elif school.active:
		var origin := school.start if school.leg==0 else school.path[school.leg-1]
		var goal := school.path[school.leg]
		var portion := 1.0-clampf(school.center.distance_to(goal)/origin.distance_to(goal),0,1)
		var label := "Sunfins   "+str(school.leg+1)+" / 4"
		if school.split: label = "6 / 8   •   Two fish broke away!"
		if school.settling: label = "8 / 8   •   Crown Garden"
		meter.display(label,school.hint,school.calm if school.settling else (school.leg+portion)*.25,school.startled or school._repel>0)
	elif _show_hollow:
		var total := int(prizes.wins[1]>0)+int(prizes.wins[2]>0)+int(prizes.wins[3]>0)
		meter.display("Hermit Hollow   "+str(total)+" / 3",hollow.hint,total/3.0,false)
	elif _show_school and not school.housed:
		meter.display("Sunfins   +%d Stars" % REWARD.amount(prizes.wins,0),"Swim behind the yellow fish",school.leg*.25,false)

func _frame(at: Vector3, dt: float, playing: bool) -> void:
	var turn := 0.0
	var offset := Vector3.ZERO
	var focus := hollow.focus(at) if playing and _show_hollow and not school.active else Vector3.ZERO
	if focus!=Vector3.ZERO:
		var delta := focus-at
		var local := delta.rotated(Vector3.UP,-reef._yaw)
		var weight := (1-smoothstep(2.55,4.1,delta.length()))*smoothstep(.0,1.15,-local.z)
		if _shoulder==0: _shoulder = 1.0 if local.x>.45 else -1.0
		turn = _shoulder*.98*weight*(1.0-smoothstep(.4,1.6,absf(local.x)))
		offset = delta*.43*weight
	else: _shoulder = 0
	var blend := 1.0-exp(-dt*5)
	view_yaw = lerp_angle(view_yaw,turn,blend)
	view_offset = view_offset.lerp(offset,blend)
	var framing := playing and (school.active or (_show_school and not _show_hollow))
	wide = lerpf(wide,1.0 if framing else 0.0,blend)

func update(dt: float, blocked: bool) -> void:
	meter.hide()
	button.hide()
	if _account!=null:
		if not _account.admitted:
			if visible: _restore(0)
			hide()
			return
		if _pending<0 and (flags!=_account.coral_rescues or (not _account.coral_prizes.is_empty() and prizes!=_account.coral_prizes)): _restore(_account.coral_rescues)
	if _pending>=0:
		_timeout -= dt
		if _timeout<=0: _reply(false)
	_cool = maxf(0,_cool-dt)
	_celebrate = maxf(0,_celebrate-dt)
	var at: Vector3 = reef.diver.position
	var close := at.x<8 and at.z>2
	if not close: school.active = false
	show()
	school.visible = close
	pearls.swim(dt,at,REWARD.complete(prizes.wins))
	var playing := not blocked and _available()
	_show_hollow = _in_hollow(at)
	_show_school = at.distance_to(school.center)<9
	_frame(at,dt,playing)
	hollow.update(dt,at,reef.camera.position)
	if not blocked and not reef.cargo.towing and _pending<0 and _retry<0:
		var found := hollow.find_shell(at)
		if found>=0: _save(found+1,true)
	if playing and school.active and _pending<0 and _retry<0:
		_friends.clear()
		var session: Node = reef._presence
		if is_instance_valid(session) and session.admitted:
			for row: Dictionary in session.rows.values():
				if row.get("zone")=="reef": _friends.append(row.position)
		if school.steer(dt,at,_friends): _save(0)
	if close: school.animate(dt)
	if playing: _hints(at)

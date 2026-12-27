extends Node3D
## Loaners are personal. Anyone can swim or take a practice run from either end.
const ART := preload("res://game/scuba/scooter_art.gd")
const SCOOTER := preload("res://game/scuba/sea_scooter.gd")
const UI := preload("res://game/scuba/dive_style.gd")
const CRUISE := 10.8
const BOOST := 17.6
const REACH := 2.65
const APERTURE := 2.34
var race:=preload("res://game/scuba/scooter_race.gd").new()
var reef: Node3D
var gates: Array[MeshInstance3D] = []
var docks: Array[Node3D] = []
var _idle: Mesh
var _lit: Mesh
var _passed: Mesh
var _clock := 0.0
var riding := false
var boosting := false
var held := false
var charge := 1.0
var _cool := 0.0
var turn := 0.0
var throttle := 0.0
var direction := 0
var goal := 0
var elapsed := 0.0
var best := 0.0
var _finish := 0.0
var action := Button.new()
var boost := Button.new()
var battery := ProgressBar.new()
var _touch := false

func setup(scene: Node3D, layout: Node3D) -> void:
	reef=scene
	name="CurrentValley"
	reef.add_child(self)
	_idle=ART.new().gate(Color("#26ccc9"))
	_lit=ART.new().gate(Color("#ffb820"))
	_passed=ART.new().gate(Color("#69ff88"))
	for marker in layout.get_node("CurrentValley").get_children():
		var hoop := _piece(self,_idle)
		hoop.position=to_local(marker.global_position)
		gates.append(hoop)
	for i in gates.size():
		var tangent := gates[mini(i+1,gates.size()-1)].position-gates[maxi(i-1,0)].position
		gates[i].rotation.y=atan2(tangent.x,tangent.z)
		if i>0: _stream(gates[i-1].position,gates[i].position)
	_color_course()
	var platform := ART.new().dock()
	for marker in layout.get_node("ScooterDocks").get_children():
		var base := _piece(self,platform)
		base.position=to_local(marker.global_position)
		base.rotation.y=-.8
		var post := _piece(base,CylinderMesh.new())
		var height: float=base.position.y-reef.art.floor_at(base.position)-.5
		post.scale=Vector3(.14,height*.5,.14)
		post.position.y=-.65-height*.5
		var unit := SCOOTER.new()
		base.add_child(unit)
		var signpost := Label3D.new()
		signpost.name="RentalSign"
		signpost.text="SCOOTERS"
		signpost.font_size=52
		signpost.outline_size=14
		signpost.pixel_size=.005
		signpost.modulate=Color("#ffdf71")
		signpost.outline_modulate=UI.INK
		signpost.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		signpost.position.y=1.04
		signpost.visibility_range_end=23
		base.add_child(signpost)
		docks.append(unit)
	for button in [action,boost]:
		button.focus_mode=Control.FOCUS_NONE
		reef.hud.add_child(button)
		button.hide()
	action.pressed.connect(interact)
	boost.button_down.connect(func(): held=true)
	boost.button_up.connect(func(): held=false)
	battery.mouse_filter=Control.MOUSE_FILTER_IGNORE
	battery.show_percentage=false
	reef.hud.add_child(battery)
	battery.hide()
	race.setup(self)

func _piece(parent: Node3D,shape: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh=shape
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

func _stream(a: Vector3,b: Vector3) -> void:
	# Drifting flecks mark the moving core. The inner garden has still water.
	var flecks := CPUParticles3D.new()
	add_child(flecks)
	flecks.position=a
	flecks.look_at(to_global(b))
	flecks.local_coords=true
	flecks.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	flecks.emission_box_extents=Vector3(1.85,1.85,.05)
	flecks.direction=Vector3.FORWARD
	flecks.spread=0
	flecks.gravity=Vector3.ZERO
	flecks.amount=22
	flecks.lifetime=a.distance_to(b)/2.4
	flecks.preprocess=flecks.lifetime
	flecks.initial_velocity_min=2.4
	flecks.initial_velocity_max=2.4
	var glint := BoxMesh.new()
	glint.size=Vector3(.022,.018,.32)
	var tint := StandardMaterial3D.new()
	tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.albedo_color=Color("#8ce1e5")
	glint.material=tint
	flecks.mesh=glint
	flecks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func nearest_dock() -> Node3D:
	var nearest := docks[0]
	for dock in docks:
		if dock.global_position.distance_squared_to(reef.diver.position)<nearest.global_position.distance_squared_to(reef.diver.position):
			nearest=dock
	return nearest

func can_act() -> bool:
	if riding: return true
	if reef.nursery.riding or reef.canyon.ride.riding or reef.cargo.towing or reef.rescue.working or reef.rescue.can_act() or reef.kingdom.busy(): return false
	if reef.rescue._escorting() and reef.rescue.near_rescue(): return false
	return nearest_dock().global_position.distance_to(reef.diver.position)<=REACH

func interact() -> void:
	if not reef.swim_controls_active() or not can_act(): return
	if riding: race.dismount()
	riding=not riding
	held=false
	boosting=false
	turn=0
	throttle=0
	direction=0
	_finish=0
	reef.diver.velocity=Vector3.ZERO
	for unit in docks: unit.show()
	for finger in reef._vertical_touches.keys():
		if reef._vertical_touches[finger]==2: reef._vertical_touches.erase(finger)
	if riding:
		# Seat the rider just above the cradle, clear of the rescue line.
		var unit := nearest_dock()
		unit.hide()
		reef.diver.position=unit.get_parent_node_3d().global_position+Vector3.UP*.22
		goal=_entrance(reef.diver.position)
		var offset: Vector3=gates[goal].position-reef.diver.position
		reef._yaw=atan2(-offset.x,-offset.z)
		reef._pitch=.42
		reef.avatar.rotation.y=reef._yaw+PI
		reef.cargo.tracking=false
	_color_course()
	reef._layout()
	reef._update_camera(0)
	update(0,false)

func state() -> String:
	return ("boost" if boosting else "ride") if riding else ""

func _entrance(at: Vector3) -> int:
	return 0 if at.distance_squared_to(gates[0].position)<at.distance_squared_to(gates.back().position) else gates.size()-1

func layout(scale_ui: float,row: float,touch: bool,base: float,area: Vector2) -> void:
	_touch=touch
	race.board.layout(scale_ui,area,touch)
	UI.button(action,scale_ui,true)
	UI.button(boost,scale_ui)
	action.position=Vector2(135 if touch else 12,row+50)*scale_ui
	action.size=Vector2(135,44)*scale_ui
	boost.position=Vector2(area.x-105,base-153)*scale_ui
	boost.size=Vector2(93,47)*scale_ui
	battery.position=boost.position+Vector2(9,36)*scale_ui
	battery.size=Vector2(75,6)*scale_ui
	battery.add_theme_stylebox_override("background",UI.box(UI.INK,4))
	battery.add_theme_stylebox_override("fill",UI.box(UI.GOLD,4))

func update(dt: float,blocked: bool) -> void:
	_clock+=dt
	for dock in docks:
		dock.get_parent().get_node("RentalSign").visible=not riding
		dock.position.y=.08+.055*sin(_clock*2)
		dock.rotation.z=.035*sin(_clock*1.8)
	action.visible=not blocked and can_act()
	if action.visible:
		action.text=("" if _touch else ("X  " if reef._pad_hint else "E  "))+("Dismount" if riding else "Ride scooter")
		reef.cargo.button.hide()
	boost.visible=riding and not blocked
	battery.visible=boost.visible
	if blocked:
		throttle=0
		turn=0
		held=false
		boosting=false
		return
	if riding and reef.cargo.towing:
		# A shared tow can be confirmed just after a rider asked to borrow.
		interact()
		return
	if not boosting:
		_cool=maxf(0,_cool-dt)
		if _cool<=.95: charge=minf(1,charge+dt*.23)
	if not riding: return
	boost.text=("" if _touch else ("B  " if reef._pad_hint else "Q  "))+("Wait" if _cool>0 else "Boost")
	battery.value=charge*100
	_finish=maxf(0,_finish-dt)
	if direction!=0 and not race.active(): elapsed+=dt

func steer(axis: Vector2,vertical: float,dt: float) -> Vector3:
	if race.pivot(dt): return Vector3.ZERO
	var at: Vector3=reef.diver.position
	turn=move_toward(turn,axis.x,dt*7.5)
	reef._yaw=wrapf(reef._yaw-turn*dt*2.12,-PI,PI)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,reef._yaw)
	var power := -axis.y
	boosting=(held or 2 in reef._vertical_touches.values()) and power>.1 and charge>0 and _cool<=0
	if boosting:
		charge=maxf(0,charge-dt*.37)
		if charge==0: _cool=1.52
	var speed := BOOST if boosting else CRUISE
	throttle=move_toward(throttle,power*(speed if power>=0 else 4.5),dt*(28 if power>0 else 24))
	var velocity := forward*throttle
	velocity.y=vertical*6.7
	# Trim depth only on a reasonably aligned approach. The rider still steers.
	var delta: Vector3=gates[goal].position-at
	var horizontal := Vector3(delta.x,0,delta.z)
	if is_zero_approx(vertical) and throttle>0 and horizontal.length()<17 and horizontal.normalized().dot(forward)>.78:
		velocity.y=clampf(delta.y*throttle/maxf(1.25,horizontal.length()),-6.7,6.7)
	return velocity

func flow(at: Vector3) -> Vector3:
	if at.x<53: return Vector3.ZERO
	var closest := 4.2
	var force := Vector3.ZERO
	for i in range(1,gates.size()):
		var a := gates[i-1].position
		var b := gates[i].position
		var distance := at.distance_to(Geometry3D.get_closest_point_to_segment(at,a,b))
		if distance<closest:
			closest=distance
			force=a.direction_to(b)*1.25*(1.0-smoothstep(1.25,4.2,distance))
	return force

func _color_course() -> void:
	for i in gates.size():
		gates[i].mesh=_idle
		if direction==0:
			if i==0 or i==gates.size()-1: gates[i].mesh=_lit
		elif i==goal: gates[i].mesh=_lit
		elif (i-goal)*direction<0: gates[i].mesh=_passed

func advance(a: Vector3,b: Vector3) -> void:
	if not riding: return
	if race.active():
		race.moved(a,b)
		return
	if direction!=0 and (b.x<47 or b.distance_to(gates[goal].position)>34):
		direction=0
		_color_course()
	if direction==0: goal=_entrance(b)
	var gate := gates[goal]
	# Intersect the entire step with the opening, including a fast boost.
	var start := gate.to_local(a)
	var end := gate.to_local(b)
	if start.z*end.z>0 or is_equal_approx(start.z,end.z): return
	var hit := start.lerp(end,start.z/(start.z-end.z))
	if hit.length()>APERTURE: return
	if direction==0:
		# The current alone must not enter practice after a race finish.
		if is_zero_approx(throttle): return
		var inbound := 1 if goal==0 else -1
		if (end.z-start.z)*inbound<=0: return
		direction=inbound
		elapsed=0
		_finish=0
	goal+=direction
	if goal<0 or goal>=gates.size():
		goal-=direction
		direction=0
		_finish=4.0
		if best==0 or elapsed<best: best=elapsed
	else:
		charge=minf(1,charge+.12)
	_color_course()

func bearing() -> Dictionary:
	if race.locked() or race._turn>0 or race.near(): return {}
	var target := gates[goal].position
	if _finish>0 or reef.diver.position.distance_to(target)<2.0: return {}
	var title := "Start here" if direction==0 else "Gold gate"
	if direction==0 and goal==0 and reef.diver.position.x<40:
		return {"label":"Race buoy","point":race.local.buoy}
	if direction==0 and reef.diver.position.x>target.x+2: title="Turn around"
	return {"label":title,"point":target}

func status() -> String:
	if race.active() or race._notice>0: return race.status()
	if race.near() and direction==0: return "Race or ride on for practice"
	if _finish>0: return "Finish!  %.1f s   ·   Best %.1f s" % [elapsed,best]
	if direction==0: return "Current Valley   ·   Race buoy ahead" if goal==0 else "Current Valley   ·   Reverse practice"
	var count := goal if direction==1 else gates.size()-1-goal
	return "Gates  %d / %d    ·    %.1f s" % [count,gates.size(),elapsed]

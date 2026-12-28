extends Node3D
## Short moving trail over the walkable banks. Cross the creek on the bridge.
const WILD = preload("res://game/firefly/wildlight.gd")
var selected := -1
var spots := []
var goal := Vector3.ZERO
var _grid := AStarGrid2D.new()
var _cell := Vector2i(99,99)
var _route := []
var _markers := []
var _halos := []
var _tracks := []
var _visitors := []
var _peeks := [0.,0.,0.]
var guiding := false
var heading := 0.
var _round := 0
var _age := 0.


func _build(view: Node, body: CharacterBody3D) -> void:
	var space := body.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=body.get_child(0).shape
	query.exclude=[body.get_rid()]
	_grid.region=Rect2i(-30,-25,61,51)
	_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in range(-30,31):
		for z in range(-25,26):
			var bridge := absi(z)<=4
			query.transform=Transform3D(global_basis,to_global(Vector3(x,.93 if bridge else .82,z)))
			if (bridge and x!=-3) or not space.intersect_shape(query,1).is_empty():
				_grid.set_point_solid(Vector2i(x,z))
	for i in 3:
		var bush := Node3D.new()
		add_child(bush)
		var color: Color=WILD.COLOR[i]
		for j in range(-2,3):
			var pos := Vector3(j*.22,.38-.054*abs(j),.12*sin(j*3.7))
			view._ball(bush,pos,Vector3(.62,.91,.71),Color("126055").lerp(color,.12*(j+2)))
			view._ball(bush,pos+Vector3(0,.38,.14),Vector3.ONE*.154,color)
		var glow: Node3D=view._halo(bush,Vector3(0,1.23,0),2.34,color)
		glow.material_override.set_shader_parameter("strength",1.15)
		_markers.append(bush)
		_halos.append(glow)
		var steps := Node3D.new()
		add_child(steps)
		_tracks.append(steps)
		for j in 10:
			var step := Node3D.new()
			steps.add_child(step)
			var ink := color.lightened(.18)
			if i==0:
				for s in [-1,1]:
					view._ball(step,Vector3(s*.084,0,0),Vector3(.13,.046,.36),ink).rotation.y=s*.21
			elif i==1:
				view._ball(step,Vector3(0,0,.052),Vector3(.251,.052,.21),ink)
				for s in [-1,0,1]:
					view._ball(step,Vector3(s*.118,0,-.139+abs(s)*.044),Vector3.ONE*.088,ink)
			else:
				view._ball(step,Vector3.ZERO,Vector3(.154,.06,.44),ink).rotation.y=.52
				view._block(step,Vector3(.036,.022,.06),Vector3(.027,.024,.54),color).rotation.y=.52


func _nearest(at: Vector2i) -> Vector2i:
	var point := Vector2i(clampi(at.x,-30,30),clampi(at.y,-25,25))
	if not _grid.is_point_solid(point): return point
	for r in range(1,9):
		for x in range(-r,r+1):
			for z in range(-r,r+1):
				var p := point+Vector2i(x,z)
				if _grid.is_in_boundsv(p) and not _grid.is_point_solid(p): return p
	return point


func _retrace(at: Vector2i) -> void:
	_cell=at
	var end := Vector2i(roundi(goal.x),roundi(goal.z))
	_route.clear()
	for p in _grid.get_id_path(_nearest(at),end):
		_route.append(Vector3(p.x,.162 if abs(p.y)<=4 else .075,p.y))


func close(body: Node3D, data: Dictionary) -> int:
	if not data.get("round",0) or _round!=int(data.round): return -1
	for i in spots.size():
		if not (int(data.mask)&(1<<i)) and to_local(body.global_position).distance_to(spots[i])<=3.85: return i
	return -1


func cycle(data: Dictionary) -> void:
	for step in range(1,4):
		var i := (selected+step)%3
		if not (int(data.mask)&(1<<i)):
			selected=i
			_cell=Vector2i(99,99)
			return


func _visits(view: Node, body: CharacterBody3D, data: Dictionary, delta: float) -> void:
	# Curiosity is local. The destination and the animal are shared. A running
	# camper cannot startle a friend out of somebody else's encounter.
	var speed := body.get_real_velocity().length()
	for i in 3:
		var id := int(data.animals[i])
		var f := id>>2
		var seen := (int(data.mask)&(1<<i))!=0
		var bush: Node3D=_markers[f]
		bush.visible=not seen
		bush.position=spots[i]
		bush.rotation.y=view.host.look_yaw+.09*sin(_age*5+i)
		_halos[f].position.y=1.26+.14*sin(_age*3+i)
		_halos[f].scale=Vector3.ONE*(1.3 if int(data.team)&(1<<i) else 1.)
		var m: Node3D=_visitors[i]
		var toward: Vector3=to_local(body.global_position)-spots[i]
		var d := toward.length()
		var anim: AnimationPlayer=m.get_node("AnimationPlayer")
		if d>17. or not is_visible_in_tree():
			m.hide()
			if anim.is_playing(): anim.stop()
			continue
		var t := _age*(1.8+(id%4)*.28)+i
		var curious := .75+.25*sin(t) if speed<1.55 else .15+.15*sin(t)
		_peeks[i]=move_toward(_peeks[i],1. if seen else curious,delta*1.65)
		var peek := float(_peeks[i])
		m.visible=seen or peek>.14
		var clip := "hello" if seen and d<6. else "peek"
		if anim.current_animation!=clip: anim.play(clip,.15)
		if d>.42: m.rotation.y=rotate_toward(m.rotation.y,atan2(toward.x,toward.z),delta*4.2)
		var h: float=[1.72,1.12,1.29][f]
		m.scale=Vector3.ONE*(h if seen else .69+.63*peek)/float(WILD.HEIGHT[id])
		m.position=spots[i]
		if not seen:
			m.position.y=-.53+.46*peek
			m.position-=Vector3.BACK.rotated(Vector3.UP,m.rotation.y)*.46
		elif f==2 and id!=10: m.position.y=.3+.19*sin(t)


func tick(delta: float, view: Node, body: CharacterBody3D, data: Dictionary) -> void:
	visible=data.get("round",0)>0
	guiding=visible and data.mask!=7
	if not visible:
		for m in _visitors:
			var anim: AnimationPlayer=m.get_node("AnimationPlayer")
			if anim.is_playing(): anim.stop()
		return
	_age+=delta
	if _tracks.is_empty(): _build(view,body)
	if _round!=int(data.round):
		_round=int(data.round)
		for m in _visitors: m.queue_free()
		_visitors.clear()
		_peeks=[0.,0.,0.]
		for id in data.animals:
			var animal: Node3D=WILD.MODELS[int(id)].instantiate()
			add_child(animal)
			var anim: AnimationPlayer=animal.get_node("AnimationPlayer")
			for clip in ["peek","hello"]: anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
			_visitors.append(animal)
		spots.clear()
		selected=-1
		for idx in data.spots:
			var s: Dictionary=view.sites.spots[int(idx)]
			spots.append(Vector3(s.x,0,s.z))
	_visits(view,body,data,delta)
	if not guiding:
		for steps in _tracks: steps.hide()
		return
	if selected<0 or (int(data.mask)&(1<<selected)): cycle(data)
	goal=spots[selected]
	var at := Vector2i(roundi(to_local(body.global_position).x),roundi(to_local(body.global_position).z))
	if _cell!=at: _retrace(at)
	var family := int(data.animals[selected])>>2
	for f in 3: _tracks[f].visible=f==family
	var steps: Node3D=_tracks[family]
	for i in steps.get_child_count():
		var step := steps.get_child(i) as Node3D
		step.visible=i+1<_route.size()
		if step.visible:
			var dir: Vector3=_route[i+1]-_route[i]
			step.rotation.y=atan2(-dir.x,-dir.z)
			step.position=_route[i+1]+Vector3.RIGHT.rotated(Vector3.UP,step.rotation.y)*(.12 if i%2 else -.12)
			step.scale=Vector3.ONE*(1.16+.29*sin(_age*6.-i*.8))


func status(view: Node, data: Dictionary, menu_name := "Camp") -> String:
	if data.mask==7: return "All three found!   •   Dance again in "+menu_name
	var spot: Dictionary=view.sites.spots[int(data.spots[selected])]
	var pos: Vector3=view.host.local_walker()
	var aim: Vector3=_route[mini(3,_route.size()-1)] if _route.size()>2 else goal
	var dir := (aim-pos).rotated(Vector3.UP,-view.host.look_yaw)
	heading=atan2(dir.x,-dir.z)
	var family := int(data.animals[selected])>>2
	var meters := roundi(pos.distance_to(goal))
	var nearby := close(view.host.player,data)
	if nearby>=0: family=int(data.animals[nearby])>>2
	var detail := "Look in the glowing bush!" if nearby>=0 else "%s   •   %d m"%[spot.area,meters]
	var team := "" if data.team==data.mask else "   •   Team %d/3"%WILD.total(int(data.team))
	return "%s   •   %d / 3%s\n%s"%[WILD.TRACKS[family],WILD.total(int(data.mask)),team,detail]

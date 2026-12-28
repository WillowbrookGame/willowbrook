extends Node3D
## Render the same server-selected poses for local and interpolated campers.
const DATA = preload("res://game/network/browser/camp_sites.json")
const COLORS := [Color("ff725a"),Color("2ccebd"),Color("a58af5"),Color("ffbc46"),Color("fae992")]
const NOTES := [Color("71ffd0"),Color("65caff"),Color("ffca4a")]
const NAMES := ["Leaf","Drop","Star"]
const FIRE := Vector3(-19,0,13)
const GLOW := preload("res://game/firefly/warmth.gdshader")
var sites: Dictionary = DATA.data
var host: Node
var props := {}
var beacons: Array[Node3D] = []
var chorus: Array[MeshInstance3D] = []
var bags: Array[MeshInstance3D] = []
var maple: Node3D
var _clock := 0.
var _bedtime := 0.
var _cocoa: Node3D
var _steam := []
var _circle := 0.
var _last_pose := ""
var _view_yaw := 0.


func point(at: Array, y := 0.) -> Vector3:
	return Vector3(at[0],y,at[1])


func _paint(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _mesh(parent: Node, shape: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh=shape
	mesh.position=at
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override=_paint(color)
	parent.add_child(mesh)
	return mesh


func _block(parent: Node, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size=size
	return _mesh(parent,shape,at,color)


func _ball(parent: Node, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments=10
	shape.rings=5
	var obj := _mesh(parent,shape,at,color)
	obj.scale=size
	return obj


func _halo(parent: Node, at: Vector3, size: float, color: Color) -> MeshInstance3D:
	var plane := QuadMesh.new()
	plane.size=Vector2.ONE*size
	var halo := _mesh(parent,plane,at,color)
	var light := ShaderMaterial.new()
	light.shader=GLOW
	light.set_shader_parameter("tint",Vector3(color.r,color.g,color.b))
	light.set_shader_parameter("strength",.85)
	halo.material_override=light
	return halo


func _bag(i: int) -> MeshInstance3D:
	var bag := _block(self,point(sites.beds[i],.135),Vector3(1.06,.19,2.44),COLORS[i%4])
	for z in [.44,.83]:
		_block(bag,Vector3(0,.004,z),Vector3(1.076,.2,.082),Color("ffdd9a"))
	if i>=2: _ball(bag,Vector3(0,.12,-.84),Vector3(.94,.28,.65),Color("fff4d4"))
	bag.visible=i<2
	return bag


func setup(world: Node) -> void:
	host=world
	maple=host.forest.foxes[0]
	var shadow := MeshInstance3D.new()
	shadow.mesh=host._shadow.mesh
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y=.014
	shadow.scale=Vector3(.59,1.,.92)
	maple.add_child(shadow)
	for i in 2: bags.append(_bag(i))
	_cocoa = Node3D.new()
	add_child(_cocoa)
	_cocoa.hide()
	var mug := CylinderMesh.new()
	mug.height=.275
	mug.top_radius=.16
	mug.bottom_radius=.14
	mug.radial_segments=12
	_mesh(_cocoa,mug,Vector3.ZERO,Color("288f97"))
	_ball(_cocoa,Vector3(0,.14,0),Vector3(.29,.025,.29),Color("774639"))
	for j in 3:
		_ball(_cocoa,Vector3(.056*cos(2*j),.167,.055*sin(2*j)),Vector3(.067,.064,.067),Color("fff4d7"))
		_steam.append(_ball(_cocoa,Vector3.ZERO,Vector3.ONE*.04,Color("ffe5bd")))
	var ring := TorusMesh.new()
	ring.inner_radius=.06
	ring.outer_radius=.097
	ring.rings=12
	ring.ring_segments=6
	_mesh(_cocoa,ring,Vector3(.157,0,0),Color("326972")).rotation.x=PI*.5
	for j in 10:
		var t := (2*j+.5)/20.
		var at := FIRE+Vector3(t*12-6,4.12-3.52*t*(1.-t),0)
		_halo(self,at,1.12,Color("ffa036")).name="Fairy%d"%j
	for i in 3:
		var pos := FIRE+Vector3((i-1)*.78,2.7+.12*absf(i-1),-.85)
		var globe := _ball(self,pos,Vector3(.38,.48,.38),Color("7a5560"))
		_block(self,pos+Vector3.UP*.39,Vector3(.024,.49,.024),Color("764148"))
		_block(self,pos+Vector3.UP*.235,Vector3(.24,.06,.24),Color("653544"))
		_halo(globe,Vector3.ZERO,5.2,NOTES[i])
		for sign_y in [-.19,.19]:
			_block(self,pos+Vector3.UP*sign_y,Vector3(.29,.045,.25),Color("704441"))
		chorus.append(globe)
		var mark := Node3D.new()
		add_child(mark)
		beacons.append(mark)
		mark.hide()
		var icon := Label3D.new()
		icon.text=NAMES[i]
		icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		icon.font_size=47
		icon.pixel_size=.006
		icon.outline_size=9
		icon.modulate=NOTES[i]
		icon.position.y=.75
		mark.add_child(icon)
		_halo(mark,Vector3.ZERO,3.4,NOTES[i])
		for j in 10:
			_ball(mark,Vector3.ZERO,Vector3.ONE*(.085 if j%2 else .125),NOTES[i].lightened(.32))


func _fly(f: Array, delta: float) -> void:
	var destination := Vector3(f[0],0,f[1])
	var speed := maple.position.distance_to(destination)
	maple.position=maple.position.lerp(destination,1.-exp(-delta*11))
	var animator: AnimationPlayer = maple.get_node("AnimationPlayer")
	var clip: String=f[3]
	if clip=="sleep" and animator.current_animation!="sleep" and _circle<=0: _circle=1.45
	if clip!="sleep": _circle=0.
	var yaw: float=1.02 if clip=="sleep" else f[2]
	if _circle>0:
		_circle=maxf(0,_circle-delta)
		yaw+=TAU*(1.-_circle/1.45)
		if _circle>0: clip="walk"
	maple.rotation.y=rotate_toward(maple.rotation.y,yaw,delta*6.5)
	if clip!=animator.current_animation:
		animator.play(clip,.44 if clip=="sleep" else .16)
	animator.speed_scale=1.
	if clip=="walk": animator.speed_scale=1.06 if speed>.03 else .72
	elif clip=="run": animator.speed_scale=.89


func _kit(id: int) -> Dictionary:
	if props.has(id): return props[id]
	var root := Node3D.new()
	root.name="Camper%d"%id
	add_child(root)
	var lamp := host.forest.piece("Wish",Vector3.ZERO,root) as MeshInstance3D
	lamp.scale=Vector3.ONE*.42
	var halo := _halo(lamp,Vector3.UP*.35,4.,Color("ffb531"))
	var pole := _block(root,Vector3.ZERO,Vector3(.038,.038,1),Color("a1683f"))
	var marsh := CylinderMesh.new()
	marsh.top_radius=.116
	marsh.bottom_radius=.12
	marsh.height=.245
	marsh.radial_segments=12
	var sweet := _mesh(root,marsh,Vector3.ZERO,Color.WHITE)
	var flag := _block(root,Vector3.ZERO,Vector3(.28,.38,.046),Color.WHITE)
	var stripe := _block(flag,Vector3(0,-.08,0),Vector3(.284,.052,.052),Color("fff6cc"))
	stripe.rotation.z=.23
	var quilt := _block(root,Vector3.ZERO,Vector3(1.04,.33,1.58),Color.WHITE)
	for j in 6:
		var fold := _ball(quilt,Vector3(0,.126,.655-j*.262),Vector3(1.05,.22,.316),Color.WHITE)
		fold.name="Fold%d"%j
	_block(quilt,Vector3(0,.17,-.712),Vector3(1.067,.14,.184),Color("ffedc4"))
	var zzz := Label3D.new()
	zzz.text="z Z z"
	zzz.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	zzz.font_size=46
	zzz.pixel_size=.005
	zzz.outline_size=7
	root.add_child(zzz)
	var kit := {"root":root,"lamp":lamp,"halo":halo,"pole":pole,"sweet":sweet,"flag":flag,"zzz":zzz,"quilt":quilt}
	props[id]=kit
	return kit


func _rest(model: Node3D, row: Array) -> Vector3:
	var nap: bool=row[1]=="sleep"
	var pos := point((sites.beds if nap else sites.seats)[int(row[2])])
	var yaw := 0. if nap else atan2(FIRE.x-pos.x,FIRE.z-pos.z)
	model.global_rotation=Vector3(-PI*.5+.145 if nap else 0.,yaw+global_rotation.y,0.)
	model.global_position=to_global(pos+(Vector3(0,.36,.725) if nap else Vector3(0,.55,.07).rotated(Vector3.UP,yaw)))
	return pos


func remote(peer: Dictionary, row: Array) -> bool:
	var model: Node3D=peer.model
	var label: Label3D=peer.node.get_child(1) as Label3D
	if row.is_empty() or row[1]=="":
		if model.has_meta("camp_rest"):
			model.remove_meta("camp_rest")
			model.rotation=Vector3(0,PI,0)
			model.position=Vector3.ZERO
			if label: label.position=Vector3.UP*2.12
		return false
	model.set_meta("camp_rest",true)
	var pos := _rest(model,row)
	if label: label.global_position=to_global(pos)+Vector3.UP*(1.12 if row[1]=="sleep" else 1.97)
	var clip := "sit" if row[1]=="sit" else "idle"
	if peer.animation.current_animation!=clip:
		peer.animation.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
		peer.animation.play(clip,.16)
	return true


func _dress(row: Array, model: Node3D, slot: int) -> void:
	# Walking through the Woods without camping should allocate no personal props.
	if row[3]<0 and row[1]=="" and not row[4] and not props.has(int(row[0])): return
	var kit := _kit(int(row[0]))
	var color := int(row[3])
	var resting: bool=row[1]!=""
	var nap: bool=row[1]=="sleep"
	kit.flag.visible=color>=0
	if color>=0:
		var t := .5+floorf((slot+1)*.5)*(-1. if slot%2 else 1.)/17.
		kit.flag.position=FIRE+Vector3(12*t-6,4.25-3.52*t*(1.-t),.05)
		kit.flag.material_override.albedo_color=COLORS[color]
	kit.zzz.visible=nap
	kit.quilt.visible=nap
	if nap:
		var index := int(row[2])
		while bags.size()<=index: bags.append(_bag(bags.size()))
		bags[index].show()
		bags[index].material_override.albedo_color=COLORS[maxi(0,color)]
		kit.quilt.position=point(sites.beds[index],.487+.01*sin(_clock*2.3))+Vector3.BACK*.31
		var fabric: Color=COLORS[maxi(0,color)]
		kit.quilt.material_override.albedo_color=fabric.darkened(.23)
		for j in 6:
			kit.quilt.get_child(j).material_override.albedo_color=fabric.darkened(.06 if j%2 else 0.)
		kit.zzz.visible=model==host.arena_avatar
		kit.zzz.position=point(sites.beds[index],1.12+.08*sin(_clock*2))+Vector3(0,0,-.78)
	var toast := int(row[5])
	kit.lamp.visible=is_instance_valid(model) and row[4] and not resting
	kit.pole.visible=is_instance_valid(model) and toast>0 and row[1]=="sit"
	kit.sweet.visible=kit.pole.visible
	if not kit.pole.visible and not kit.lamp.visible: return
	var rig := model.get_node("TrailWalker/Skeleton3D") as Skeleton3D
	var bone := rig.find_bone("wrist-right")
	var wrist := to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))
	if kit.lamp.visible:
		kit.lamp.visible=not model.get_parent().has_node("Trolley")
		kit.lamp.position=wrist-Vector3.UP*.31
		kit.halo.global_rotation=host.camera.global_rotation
	if kit.pole.visible:
		var tip := FIRE.lerp(wrist,.27)+Vector3.UP*(.94+.035*sin(_clock*3.))
		kit.pole.position=wrist.lerp(tip,.5)
		kit.pole.look_at(to_global(tip))
		kit.pole.scale.z=wrist.distance_to(tip)
		kit.sweet.position=tip+Vector3.UP*(.09 if row[6] else 0.)
		kit.sweet.rotation=kit.pole.rotation
		kit.sweet.rotate_object_local(Vector3.RIGHT,PI*.5)
		kit.sweet.material_override.albedo_color=[Color.WHITE,Color("fff4e1"),Color("ffc854"),Color("ae542a"),Color("412c39")][toast].darkened(.1*row[6])


func tick(delta: float, state: Dictionary, rows: Dictionary, me: int, peers: Dictionary) -> void:
	_clock+=delta
	var mine: Array=rows.get(me,[])
	var pose: String=mine[1] if not mine.is_empty() else ""
	if _last_pose!=pose:
		if _last_pose!="":
			host.arena_avatar.rotation=Vector3(0,PI,0)
			host.arena_avatar.position=Vector3.ZERO
			host.look_yaw=_view_yaw
		if pose!="":
			_view_yaw=host.look_yaw
			host.look_yaw=0.
		host.room_seated=pose=="sit"
		_last_pose=pose
		_bedtime=0
	_cocoa.hide()
	for j in 10: get_node("Fairy%d"%j).global_rotation=host.camera.global_rotation
	if pose!="":
		var pos := _rest(host.arena_avatar,mine)
		host.arena_avatar.visible=true
		host._shadow.hide()
		var nap := pose=="sleep"
		var focal := pos+Vector3(0,.78,.68) if nap else pos.lerp(FIRE,.48)+Vector3.UP*.81
		host.camera.look_at_from_position(to_global(focal+Vector3(0,1.64 if nap else 1.67,4.28 if nap else 4.55).rotated(Vector3.UP,clampf(host.look_yaw,-.32,.32) if nap else host.look_yaw)),to_global(focal))
		_bedtime+=delta
		if nap and _bedtime>6.5:
			_cocoa.show()
			_cocoa.position=pos+Vector3(.86,.22,1.59)
			for j in 3:
				var life := fmod(_clock*.61+j*.33,1.)
				_steam[j].position=Vector3(.044*sin(7*life),.22+.44*life,0)
				_steam[j].scale=Vector3.ONE*.046*sin(PI*life)
		if nap and _bedtime>7. and _bedtime-delta<=7.:
			host.sound.play([12,19,16,19],.21)
			host.badge.say("Good morning!  Cocoa is ready.",4)
	for id in props.keys():
		if not rows.has(id):
			props[id].root.queue_free()
			props.erase(id)
	for i in bags.size():
		bags[i].visible=i<2
		bags[i].material_override.albedo_color=COLORS[i%4]
	var slot := 0
	for id in rows:
		var model: Node3D=host.arena_avatar if id==me else peers[id].model if peers.has(id) else null
		_dress(rows[id],model,slot%16)
		if rows[id][3]>=0: slot+=1
	for i in 3:
		var active: bool=not state.is_empty() and state.round>0
		var lit: bool=active and (state.order.has(float(i)) or state.order.has(i))
		chorus[i].material_override.albedo_color=NOTES[i] if lit else Color("8a6062")
		chorus[i].get_child(0).visible=lit
		chorus[i].get_child(0).global_rotation=host.camera.global_rotation
		var mark := beacons[i]
		mark.visible=active and (int(state.mask)&(1<<i))==0
		if not mark.visible: continue
		var spot: Dictionary=sites.spots[int(state.spots[i])]
		mark.position=Vector3(spot.x,1.16+.14*sin(_clock*2+i),spot.z)
		mark.get_child(1).global_rotation=host.camera.global_rotation
		for j in 10:
			var a := _clock*1.7+j*2.4
			mark.get_child(j+2).position=Vector3(.49*cos(a),.41*sin(a*1.7+j),.49*sin(a))
	if state.is_empty(): return
	host.forest.evening(float(state.phase))
	_fly(state.fox,delta)
	if pose=="sleep":
		host.forest.sky.set_shader_parameter("dawn",smoothstep(4.,7.,_bedtime))

extends Node3D
## The clinic visit lives in the physical room, using the authored puppy rug.
const OWNER_SPEED := 1.7
const OWNERS := [["dog-walker","female-c"],["hiker","male-b"],["dog-lover","female-b"]]
const AV := preload("res://game/avatars/catalog.gd")
const PETS := preload("res://game/pets/catalog.gd")
const CALM := 2
const CLEAN := 7
const DONE := 11
const MIN_STROKE := .29
const ENTRANCE := Vector3(0,0,6.28)
const OWNER_WAIT := Vector3(1.78,0,1.42)
const ROUTE := [ENTRANCE,Vector3(1.25,0,4.85),Vector3(1.90,0,2.94),OWNER_WAIT]
const RUG := Vector3(3,.045,1.1)
const STOOL := Vector3(3,0,2.25)
const CARE_RADIUS := 2.2
const TOOL_REST := RUG + Vector3(.54,.102,.27)
const MARKERS := [Vector3(.035,.608,-.19),Vector3(.16,.585,-.12),Vector3(-.15,.586,-.13),
	Vector3(.018,.610,-.065),Vector3(-.10,.610,-.035),Vector3(.13,.608,.008),Vector3(.02,.609,.04),
	Vector3(-.10,.585,-.22),Vector3(.10,.670,.14),Vector3(-.09,.673,.14)]
enum Visit { OFF, ARRIVING, CARE, HANDOFF, LEAVING }
var state:=Visit.OFF
var host: Node3D
var player: CharacterBody3D
var player_mesh: Node3D
var player_mesh_was_visible:=false
var account: Node
var existing_puppy: Node3D
var camera: Camera3D
var owner_actor: Node3D
var owner_anim: AnimationPlayer
var owner_rig: Skeleton3D
var owner_arms: Array[int]=[]
var pup: Node3D
var pup_anim: AnimationPlayer
var spots: Array[MeshInstance3D]=[]
var droplets: Array[MeshInstance3D]=[]
var tool: Node3D
var cloth: MeshInstance3D
var sponge: MeshInstance3D
var label: Label
var title: Label
var tally: Label
var progress: ProgressBar
var panel: Control
var exit_button: Button
var retry_button: Button
var touch_cursor: Label
var sign: Label3D
var focused:=false
var step:=0
var visits:=0
var paid:=0
var route:=0
var cursor:=Vector2.ZERO
var stick:=Vector2.ZERO
var finger:=-1
var mouse:=false
var pad_down:=false
var stroke_origin:=Vector2.ZERO
var stroke_seeded:=false
var last_direction:=0
var anchor_time:=0.0
var pointer_offset:=Vector2.ZERO
var elapsed:=0.0
var reaction:=0.0
var handoff:=0.0
var account_request:=""
var wallet_ack:=0
var wallet_ack_at:=0
var ticket:=""
var pending: Dictionary={}
var next_retry:=0
var transient:=""
var error_message:=""

func configure(room_host: Node3D, walker: CharacterBody3D, scene_puppy: Node3D, browser: Node=null) -> void:
	host=room_host
	player=walker
	existing_puppy=scene_puppy
	account=browser
	if account!=null: account.vet_care_reply.connect(_account_reply)
	camera=Camera3D.new()
	camera.fov=43.0
	add_child(camera)
	camera.position=Vector3(5.12,2.22,2.69)
	camera.look_at(Vector3(2.66,.52,1.18))
	var glow:=OmniLight3D.new()
	glow.position=Vector3(2.75,1.8,1.98)
	glow.light_color=Color("#fff1da")
	glow.light_energy=.43
	glow.omni_range=3.4
	add_child(glow)
	var layer:=CanvasLayer.new()
	layer.layer=18
	add_child(layer)
	panel=Control.new()
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var card:=PanelContainer.new()
	card.position=Vector2(16,16)
	card.custom_minimum_size=Vector2(270,0)
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var frame:=StyleBoxFlat.new()
	frame.bg_color=Color("#193a3c")
	frame.border_color=Color("#9ad8c6")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(14)
	frame.content_margin_top=10
	frame.content_margin_bottom=10
	frame.content_margin_left=14
	frame.content_margin_right=14
	card.add_theme_stylebox_override("panel",frame)
	panel.add_child(card)
	var lines:=VBoxContainer.new()
	lines.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(lines)
	title=Label.new()
	title.add_theme_font_size_override("font_size",20)
	title.add_theme_color_override("font_color",Color("#c8f7de"))
	lines.add_child(title)
	label=Label.new()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=240
	label.add_theme_font_size_override("font_size",15)
	lines.add_child(label)
	progress=ProgressBar.new()
	progress.max_value=DONE
	progress.custom_minimum_size.y=9
	progress.show_percentage=false
	lines.add_child(progress)
	tally=Label.new()
	tally.add_theme_font_size_override("font_size",14)
	lines.add_child(tally)
	exit_button=Button.new()
	exit_button.text="Step away"
	exit_button.custom_minimum_size=Vector2(105,44)
	exit_button.pressed.connect(leave_station)
	panel.add_child(exit_button)
	exit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_button.offset_left=-123
	exit_button.offset_right=-16
	exit_button.offset_top=16
	retry_button=Button.new()
	retry_button.text="Retry saving"
	retry_button.pressed.connect(_retry)
	lines.add_child(retry_button)
	retry_button.hide()
	touch_cursor=Label.new()
	touch_cursor.text="+"
	touch_cursor.add_theme_font_size_override("font_size",29)
	touch_cursor.modulate=Color("#fff3cc")
	touch_cursor.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(touch_cursor)
	panel.hide()
	_build_tools()

func _material(color: Color) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=.83
	return mat

func _sphere(at: Vector3, radius: float, color: Color, parent: Node3D) -> MeshInstance3D:
	var mesh:=SphereMesh.new()
	mesh.radius=radius
	mesh.height=2.0*radius
	mesh.radial_segments=10
	mesh.rings=5
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=_material(color)
	parent.add_child(node)
	node.position=at
	return node

func _build_tools() -> void:
	tool=Node3D.new()
	add_child(tool)
	sponge=_sphere(Vector3.ZERO,.12,Color("#f3c95c"),tool)
	sponge.scale=Vector3(1.7,.49,.88)
	cloth=MeshInstance3D.new()
	var towel:=BoxMesh.new()
	towel.size=Vector3(.39,.055,.26)
	cloth.mesh=towel
	cloth.material_override=_material(Color("#a1e2d3"))
	tool.add_child(cloth)
	for i in range(7):
		var droplet:=_sphere(Vector3.ZERO,.038,Color("#9ddcfd"),tool)
		droplet.scale.y=1.36
		droplets.append(droplet)
	tool.hide()

func start_shift() -> void:
	if state!=Visit.OFF: return
	visits=0
	paid=0
	existing_puppy.hide()
	bring_next()

func end_shift() -> void:
	if account!=null and not ticket.is_empty(): account.vet_care_command("end",{"visit":ticket})
	if focused: _exit_view()
	state=Visit.OFF
	pending.clear()
	existing_puppy.show()
	if is_instance_valid(owner_actor): owner_actor.queue_free()
	if is_instance_valid(pup): pup.queue_free()
	owner_actor=null
	pup=null
	tool.hide()

func bring_next() -> void:
	if is_instance_valid(owner_actor): owner_actor.queue_free()
	if is_instance_valid(pup): pup.queue_free()
	var look: Array=OWNERS[visits%OWNERS.size()]
	owner_actor=AV.instantiate_neighbor(look[0],look[1])
	add_child(owner_actor)
	owner_actor.scale=Vector3.ONE*2.25
	owner_actor.position=ENTRANCE
	owner_anim=AV.animator(owner_actor)
	var rigs:=owner_actor.find_children("*","Skeleton3D",true,false)
	owner_rig=rigs.front() as Skeleton3D if not rigs.is_empty() else null
	owner_arms.clear()
	if is_instance_valid(owner_rig):
		for name_id in ["arm-left","arm-right"]:
			var index:=owner_rig.find_bone(name_id)
			if index>=0: owner_arms.append(index)
	owner_anim.play("walk",.15,OWNER_SPEED/(owner_actor.scale.x*AV.GROUND_MOTION.WALK_SPEED))
	pup=PETS.make("dog")
	add_child(pup)
	pup.scale=Vector3.ONE*1.18
	pup.position=ENTRANCE+Vector3(.52,.04,.08)
	pup_anim=AV.animator(pup)
	_play_puppy("walk",true)
	spots.clear()
	for i in MARKERS.size():
		var spot:=_sphere(MARKERS[i],.046+float(i%3)*.006,Color("#855a34") if i%2==0 else Color("#a77748"),pup)
		spot.scale=Vector3(1.0,.31,.81)
		spot.rotation_degrees.y=21.0*i
		spots.append(spot)
	sign=Label3D.new()
	sign.position=Vector3(0,.91,0)
	sign.text="Muddy puppy"
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size=38
	sign.pixel_size=.008
	sign.outline_size=10
	owner_actor.add_child(sign)
	state=Visit.ARRIVING
	route=1
	step=0
	stroke_seeded=false
	last_direction=0
	reaction=0
	handoff=0
	ticket=""
	account_request=""
	wallet_ack=0
	wallet_ack_at=0
	pending.clear()
	error_message=""
	transient=""
	_cancel_drag()

func _play_puppy(clip: String, loop:=false) -> void:
	if pup_anim==null or not pup_anim.has_animation(clip): return
	pup_anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	pup_anim.play(clip,.13)

func active() -> bool:
	return state!=Visit.OFF

func near_station() -> bool:
	if not active() or focused or absf(player.position.y-RUG.y)>.65: return false
	return Vector2(player.position.x-RUG.x,player.position.z-RUG.z).length()<=CARE_RADIUS

func try_open_pointer(event: InputEvent) -> bool:
	if state!=Visit.CARE or not near_station() or not is_instance_valid(pup): return false
	var point:=Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		point=event.position
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and event.device!=-1:
		point=event.position
	else: return false
	var walk_camera: Camera3D=host.camera
	var center:=pup.global_position+Vector3.UP*.42
	if not is_instance_valid(walk_camera) or walk_camera.is_position_behind(center): return false
	var target:=Rect2(walk_camera.unproject_position(center),Vector2.ZERO)
	for x in [-.42,.42]:
		for y in [-.34,.37]:
			for z in [-.42,.42]:
				var corner:=center+Vector3(x,y,z)
				if not walk_camera.is_position_behind(corner): target=target.expand(walk_camera.unproject_position(corner))
	if not target.grow(24.0).has_point(point): return false
	enter_station()
	if not focused: return false
	pointer_offset=_screen_center()-point
	cursor=_screen_center()
	if event is InputEventScreenTouch: finger=event.index
	else: mouse=true
	_begin()
	return true

func enter_station() -> void:
	if not near_station(): return
	focused=true
	host._release_look()
	host.set_zone_modal(true)
	camera.make_current()
	player_mesh=host.get("arena_avatar") as Node3D
	if is_instance_valid(player_mesh):
		player_mesh_was_visible=player_mesh.visible
		player_mesh.hide()
	host.get_node("WorldHUD").hide()
	panel.show()
	touch_cursor.hide()
	cursor=_screen_center()
	_refresh()

func leave_station() -> void:
	if state==Visit.HANDOFF and error_message.is_empty(): return
	_exit_view()

func _exit_view() -> void:
	focused=false
	_cancel_drag()
	stick=Vector2.ZERO
	if is_instance_valid(player_mesh): player_mesh.visible=player_mesh_was_visible
	player_mesh=null
	if is_instance_valid(host.camera): host.camera.make_current()
	host.get_node("WorldHUD").show()
	host.set_zone_modal(false)
	panel.hide()
	tool.hide()

func _screen_center() -> Vector2:
	return camera.unproject_position(to_global(RUG+Vector3.UP*.68))

func _band() -> Vector2:
	var left:=camera.unproject_position(to_global(RUG+Vector3(-.38,.68,0))).distance_to(_screen_center())
	return Vector2(clampf(left,20,78),clampf(left*.92,26,68))

func _walk(delta: float) -> void:
	var goal: Vector3=ROUTE[route]
	var gap:=goal-owner_actor.position
	if gap.length()>.015:
		owner_actor.position=owner_actor.position.move_toward(goal,delta*OWNER_SPEED)
		owner_actor.rotation.y=lerp_angle(owner_actor.rotation.y,atan2(gap.x,gap.z),1.0-exp(-delta*9.0))
	if state==Visit.ARRIVING:
		var dog_goal:=owner_actor.position+Vector3(.54,.045,.19)
		pup.position=pup.position.move_toward(dog_goal,delta*2.8)
		pup.rotation.y=owner_actor.rotation.y
	else:
		pup.position=owner_actor.position+Vector3(0,1.14,0)+owner_actor.basis.z.normalized()*.42
		pup.rotation.y=owner_actor.rotation.y+PI*.5
		_reach_for_puppy(1.0)
	if owner_actor.position.distance_to(goal)>.022: return
	if state==Visit.ARRIVING:
		route+=1
		if route==ROUTE.size():
			state=Visit.CARE
			owner_actor.rotation.y=1.27
			owner_anim.play("idle",.15)
			pup.position=RUG
			pup.rotation.y=PI*.5
			_play_puppy("idle",true)
			sign.text="Gentle strokes, please."
	else:
		route-=1
		if route<0: bring_next()

func _process(delta: float) -> void:
	if state==Visit.OFF: return
	elapsed+=delta
	reaction=maxf(0.0,reaction-delta)
	if state in [Visit.ARRIVING,Visit.LEAVING]: _walk(delta)
	if state==Visit.CARE and focused and account!=null and ticket.is_empty() and pending.is_empty() and error_message.is_empty():
		account_request=Crypto.new().generate_random_bytes(12).hex_encode()
		_enqueue("start",{"request":account_request,"caseId":_wallet_case()})
	if state==Visit.CARE and focused and account!=null and not ticket.is_empty() and pending.is_empty() and error_message.is_empty():
		if wallet_ack<_wallet_targets_complete() and Time.get_ticks_msec()>=wallet_ack_at+250:
			_enqueue("stroke",{"visit":ticket,"step":wallet_ack+1})
	if state==Visit.HANDOFF and handoff<1.0:
		var old:=handoff
		handoff=minf(1.0,handoff+delta/.98)
		var lift:=RUG.lerp(owner_actor.position+Vector3(.37,1.15,0),smoothstep(0,1,handoff))
		lift.y+=sin(handoff*PI)*.25
		pup.position=lift
		_reach_for_puppy(smoothstep(.34,.96,handoff))
		if old<1.0 and handoff>=1.0: _finish()
	if not pending.is_empty() and Time.get_ticks_msec()>=next_retry and error_message.is_empty(): _retry()
	if focused and stick.length()>.19:
		cursor=(cursor+stick.limit_length()*delta*_pad_speed()).clamp(Vector2.ZERO,get_viewport().get_visible_rect().size)
		touch_cursor.show()
		touch_cursor.position=cursor-Vector2(9,20)
		if pad_down: _motion()
	if focused:
		if is_instance_valid(player_mesh): player_mesh.hide()
		_show_tool()
	_refresh()

func _enqueue(operation: String, data: Dictionary) -> void:
	pending={"operation":operation,"data":data,"tries":0}
	_retry()

func _retry() -> void:
	if pending.is_empty(): return
	error_message=""
	if account==null:
		if pending.operation=="finish": _finish_local()
		return
	if pending.tries>=5:
		pending.tries=0
		error_message="Connection paused. Retry to finish saving."
		return
	pending.tries+=1
	account.vet_care_command(pending.operation,pending.data)
	next_retry=Time.get_ticks_msec()+1000

func _account_reply(message: Dictionary) -> void:
	if pending.is_empty() or message.operation!=pending.operation: return
	if message.operation=="start":
		if message.request!=account_request: return
	elif message.visit!=ticket: return
	if not message.ok:
		if not message.get("retry",false):
			pending.clear()
			error_message=str(message.error)
			if state==Visit.HANDOFF:
				state=Visit.CARE
				pup.position=RUG
		return
	if message.operation=="start":
		ticket=str(message.visit)
		wallet_ack=int(message.step)
		wallet_ack_at=Time.get_ticks_msec()
	elif message.operation=="stroke":
		wallet_ack=maxi(wallet_ack,int(message.step))
		wallet_ack_at=Time.get_ticks_msec()
	elif message.operation=="finish":
		_complete(int(message.earned))
	pending.clear()
	error_message=""

func _reach_for_puppy(weight: float) -> void:
	if not is_instance_valid(owner_rig) or owner_arms.size()!=2: return
	for i in 2:
		var bone:=owner_arms[i]
		var rest:=owner_rig.get_bone_rest(bone)
		var parent_pose:=owner_rig.get_bone_global_pose(owner_rig.get_bone_parent(bone))
		var side:=owner_actor.global_basis.x.normalized()*(.19 if i==0 else -.19)
		var into_parent:Transform3D=(owner_rig.global_transform*parent_pose).affine_inverse()
		var aim:Vector3=into_parent*(pup.global_position+side)-rest.origin
		if aim.length_squared()>.0001:
			owner_rig.set_bone_pose_rotation(bone,rest.basis.get_rotation_quaternion().slerp(Quaternion(Vector3.DOWN,aim.normalized()),weight))

func _finish() -> void:
	if account!=null:
		_enqueue("finish",{"visit":ticket})
	else:
		_enqueue("finish",{})

func _finish_local() -> void:
	var profile: RefCounted=host.get("profile")
	var gain:=mini(2,9007199254740991-int(profile.get_stars()))
	if not profile.change_stars(gain):
		error_message="Stars could not save. Retry the handoff."
		return
	pending.clear()
	_complete(gain)

func _complete(earned: int) -> void:
	paid+=earned
	visits+=1
	sign.text="Thank you!"
	owner_anim.play("walk",.15,OWNER_SPEED/(owner_actor.scale.x*AV.GROUND_MOTION.WALK_SPEED))
	_play_puppy("idle",true)
	route=ROUTE.size()-2
	state=Visit.LEAVING

func _advance_to(value: int) -> void:
	var prior:=step
	step=clampi(value,step,DONE)
	if prior<CALM and step>=CALM:
		transient=""
		_play_puppy("gesture-positive")
	if step==CLEAN or step==DONE:
		_play_puppy("gesture-positive")
		sign.text="Clean pup!" if step==CLEAN else "Ready to go home!"
	for i in spots.size(): spots[i].visible=i>=2*maxi(0,step-CALM)

func _wallet_case() -> String:
	return "paw"

func _wallet_targets_complete() -> int:
	return 0

func _next_stroke() -> void:
	if state!=Visit.CARE or step>=DONE or reaction>0 or not pending.is_empty() or not error_message.is_empty(): return
	if account!=null:
		if ticket.is_empty(): return
		_enqueue("stroke",{"visit":ticket,"step":step+1})
	else: _advance_to(step+1)

func _pad_speed() -> float:
	return clampf(_band().x*4.3,90.0,340.0)

func _begin() -> void:
	stroke_seeded=false
	last_direction=0
	if state!=Visit.CARE or not pending.is_empty() or not error_message.is_empty(): return
	if step==DONE:
		if account!=null and (ticket.is_empty() or wallet_ack<_wallet_targets_complete()): return
		if cursor.distance_to(_screen_center())<_band().x*1.9:
			_cancel_drag()
			state=Visit.HANDOFF
			handoff=0.0
			sign.text="That's my pup!"
		return
	_motion()
	_show_tool()

func _motion() -> void:
	if state!=Visit.CARE or step==DONE: return
	var rel:=cursor-_screen_center()
	var band:=_band()
	if absf(rel.y)>band.y*1.30 or absf(rel.x)>band.x*2.55:
		stroke_seeded=false
		last_direction=0
		return
	if not stroke_seeded:
		stroke_seeded=true
		stroke_origin=cursor
		anchor_time=elapsed
		return
	var moved:=cursor-stroke_origin
	if absf(moved.x)<maxf(12.0,band.x*.58): return
	var direction:=int(signf(moved.x))
	if direction==last_direction:
		stroke_origin=cursor
		return
	if elapsed-anchor_time<MIN_STROKE:
		# A continuous stick movement may take a few frames to reach this pace.
		if pad_down: return
		reaction=.55
		transient="A little slower. You're doing fine."
		_play_puppy("gesture-negative")
	else:
		transient=""
		_next_stroke()
	last_direction=direction
	stroke_origin=cursor
	anchor_time=elapsed

func _show_tool() -> void:
	var washing:=state==Visit.CARE and step>=CALM and step<CLEAN
	var drying:=state==Visit.CARE and step>=CLEAN and step<DONE
	tool.visible=washing or drying
	if not tool.visible: return
	sponge.visible=washing
	cloth.visible=drying
	var band:=_band()
	var at:=cursor-_screen_center()
	var dragging:=(mouse or finger>=0 or pad_down) and absf(at.x)<=band.x*2.55 and absf(at.y)<=band.y*1.30
	# Keep the next tool on the rug until the player starts a stroke. The
	# raised drag plane keeps the sponge in front of the puppy's fur.
	var hit: Variant=Plane(Vector3.UP,.96).intersects_ray(camera.project_ray_origin(cursor),camera.project_ray_normal(cursor)) if dragging else null
	tool.position=to_local(hit) if hit!=null else TOOL_REST
	tool.rotation.y=.25*sin(elapsed*8) if hit!=null else .26
	for i in droplets.size():
		var drop:=droplets[i]
		drop.visible=washing and hit!=null
		if not drop.visible: continue
		var phase:=fposmod(elapsed*2.2+i*.16,1.0)
		drop.position=Vector3(cos(i*1.9)*(.08+.14*phase),.03+.19*sin(phase*PI),sin(i*1.9)*(.08+.12*phase))

func _refresh() -> void:
	if not focused: return
	title.text="Puppy care"
	progress.value=step
	tally.text="%d helped   ·   +%d Stars" % [visits,paid]
	retry_button.visible=not error_message.is_empty() and not pending.is_empty()
	exit_button.disabled=state==Visit.HANDOFF and error_message.is_empty()
	if not error_message.is_empty(): label.text=error_message
	elif state==Visit.ARRIVING: label.text="A puppy is on the way."
	elif state==Visit.LEAVING: label.text="Happy pup! Another visit is on the way."
	elif state==Visit.HANDOFF: label.text="Returning the puppy to its owner…"
	elif reaction>0: label.text=transient
	elif account!=null and ticket.is_empty(): label.text="Getting the puppy settled…"
	elif step<CALM: label.text="Help the puppy settle. Hold and stroke slowly across its back."
	elif step<CLEAN: label.text="Wash the mud away with slow strokes."
	elif step<DONE: label.text="Dry with the towel. Slow and gentle."
	else: label.text="Tap the puppy to hand it back. On controller, aim and tap A."

func _cancel_drag() -> void:
	finger=-1
	mouse=false
	pad_down=false
	stroke_seeded=false
	last_direction=0
	pointer_offset=Vector2.ZERO

func handle(event: InputEvent) -> bool:
	if not focused: return false
	if event is InputEventScreenTouch:
		if event.pressed and finger<0 and not mouse:
			if _on_button(event.position): return false
			finger=event.index
			cursor=event.position
			touch_cursor.hide()
			_begin()
		elif event.index==finger and not event.pressed: _cancel_drag()
		return true
	if event is InputEventScreenDrag:
		if event.index==finger:
			cursor=event.position+pointer_offset
			_motion()
		return true
	if event is InputEventMouse:
		if event.device==-1 or finger>=0: return true
		if not mouse and _on_button(event.position): return false
		cursor=event.position+pointer_offset
		touch_cursor.hide()
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse=true
				_begin()
			else: _cancel_drag()
		elif event is InputEventMouseMotion and mouse: _motion()
		return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if event.axis==JOY_AXIS_LEFT_X: stick.x=event.axis_value
		else: stick.y=event.axis_value
		return true
	if event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_A:
			if event.pressed and not pad_down:
				pad_down=true
				if retry_button.visible: _retry()
				else: _begin()
			elif not event.pressed: _cancel_drag()
		elif event.button_index==JOY_BUTTON_B and event.pressed:
			leave_station()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ESCAPE,KEY_E]:
			if retry_button.visible and event.physical_keycode==KEY_E: _retry()
			else: leave_station()
		return true
	return false

func _on_button(point: Vector2) -> bool:
	return (exit_button.visible and exit_button.get_global_rect().has_point(point)) or (retry_button.visible and retry_button.get_global_rect().has_point(point))

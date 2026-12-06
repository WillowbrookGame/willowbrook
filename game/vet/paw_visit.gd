extends "res://game/vet/puppy_visit.gd"
## Local bedside-detective prototype. The signed-in wash experiment is unchanged.
enum Case { LOOK, CHOOSE, PULL, WELL }
const FOCUS_EYE:=Vector3(4.66,1.32,2.32)
const OVERVIEW_EYE:=Vector3(5.12,2.22,2.69)
const OVERVIEW_TARGET:=Vector3(2.66,.52,1.18)
var case_step:=Case.LOOK
var opening:=false
var affected: Node3D
var other: Node3D
var paw_rest:=Transform3D.IDENTITY
var prickly: Node3D
var tweezers: Node3D
var pointer_tweezers: Node3D
var tray: Node3D
var paw_hint: Label
var tugging:=false
var grab_at:=Vector2.ZERO
var carrying:=false
var extraction:=-1.0
var pulled_to:=Vector2.ZERO
var jaw_gap:=1.0
const TOOL_LENGTH:=.40
const SPONGE_REST:=Vector3(3.54,.136,1.19)
const TWEEZER_REST:=Vector3(3.68,.14,.84)
var hint:=""
var hint_until:=0.0

func configure(room_host: Node3D, walker: CharacterBody3D, scene_puppy: Node3D, browser: Node=null) -> void:
	super.configure(room_host,walker,scene_puppy,browser)
	paw_hint=Label.new()
	paw_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	paw_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paw_hint.add_theme_color_override("font_color",Color("#fff3c1"))
	paw_hint.add_theme_color_override("font_outline_color",Color("#47382c"))
	paw_hint.add_theme_constant_override("outline_size",7)
	paw_hint.add_theme_font_size_override("font_size",19)
	panel.add_child(paw_hint)
	tray=Node3D.new()
	add_child(tray)
	tray.position=Vector3(3.60,.057,1.03)
	_box(tray,Vector3.ZERO,Vector3(.41,.04,.77),_material(Color("#d5e8e3")))
	var trim:=_material(Color("#8ebbb6"))
	for side: float in [-1.0,1.0]:
		_box(tray,Vector3(side*.20,.029,0),Vector3(.024,.047,.79),trim)
		_box(tray,Vector3(0,.029,side*.385),Vector3(.41,.047,.024),trim)
	_box(tray,Vector3(0,.014,0),Vector3(.40,.03,.016),trim)
	tray.hide()
	_build_exam_sponge()
	tweezers=_make_tweezers(TWEEZER_REST)
	tweezers.rotation.y=-1.46
	pointer_tweezers=_make_tweezers(Vector3.ZERO)
	paw_hint.hide()
	tweezers.hide()
	pointer_tweezers.hide()

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=dimensions
	part.mesh=box
	part.material_override=material
	parent.add_child(part)
	part.position=at
	return part

# The paw exam uses its own prop; the washing prototype keeps its original.
func _build_exam_sponge() -> void:
	sponge.scale=Vector3.ONE
	var foam:=SurfaceTool.new()
	foam.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array]=[]
	var half_x:=.169
	var half_z:=.122
	var radius:=.026
	for profile: Vector2 in [Vector2(-.050,.010),Vector2(-.040,0),Vector2(.036,0),Vector2(.050,.009),Vector2(.054,.016)]:
		var ring:=PackedVector3Array()
		for corner in 4:
			var mid:=Vector2.from_angle(PI*.25+PI*.5*corner).sign() * Vector2(half_x-radius,half_z-radius)
			for edge in 6:
				var angle:=-PI*.015+PI*.5*corner+(PI*.53)*float(edge)/5
				var pos:=mid+Vector2.from_angle(angle)*(radius-profile.y)
				ring.append(Vector3(pos.x,profile.x,pos.y))
		rings.append(ring)
	var ring_len:=rings[0].size()
	for edge in ring_len:
		var next:=(edge+1)%ring_len
		for layer in range(rings.size()-1):
			for v: Vector3 in [rings[layer][edge],rings[layer][next],rings[layer+1][edge],rings[layer][next],rings[layer+1][next],rings[layer+1][edge]]:
				foam.add_vertex(v)
		for v: Vector3 in [Vector3(0,-.05,0),rings[0][next],rings[0][edge],Vector3(0,.054,0),rings[4][edge],rings[4][next]]:
			foam.add_vertex(v)
	foam.generate_normals()
	sponge.mesh=foam.commit()
	var yellow:=_material(Color("#f2c443"))
	yellow.cull_mode=BaseMaterial3D.CULL_DISABLED
	sponge.material_override=yellow

	# Model the soft dark centers and lighter rims together in one tiny mesh.
	var pores:=SurfaceTool.new()
	pores.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=28891
	for row in 5:
		for col in 7:
			_sponge_pore(pores,Vector3((col-3)*.039+rng.randf_range(-.010,.010),.0543,(row-2)*.038+rng.randf_range(-.008,.008)),Vector3.RIGHT,Vector3.BACK,rng)
	for side: float in [-1.0,1.0]:
		for i in 8:
			for row in 2:
				var y:=.016-float(row)*.036+rng.randf_range(-.007,.007)
				_sponge_pore(pores,Vector3((i-3.5)*.036+rng.randf_range(-.006,.006),y,side*(half_z+.0004)),Vector3.RIGHT,Vector3.UP,rng)
		for i in 5:
			for row in 2:
				var y:=.016-float(row)*.035+rng.randf_range(-.007,.007)
				_sponge_pore(pores,Vector3(side*(half_x+.0004),y,(i-2)*.033+rng.randf_range(-.008,.008)),Vector3.BACK,Vector3.UP,rng)
	pores.generate_normals()
	var detail:=MeshInstance3D.new()
	detail.name="FoamPores"
	detail.mesh=pores.commit()
	var pore_mat:=_material(Color.WHITE)
	pore_mat.vertex_color_use_as_albedo=true
	pore_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	detail.material_override=pore_mat
	sponge.add_child(detail)

func _sponge_pore(surface: SurfaceTool, center: Vector3, tangent: Vector3, bitangent: Vector3, rng: RandomNumberGenerator) -> void:
	var points:=PackedVector3Array()
	var radius:=rng.randf_range(.0035,.011)
	var angle_at:=rng.randf_range(0,TAU)
	for edge in 7:
		var angle:=float(edge)*TAU/7+angle_at
		var shape:=radius*rng.randf_range(.76,1.20)
		points.append(center+(tangent*cos(angle)+bitangent*sin(angle)*.74)*shape)
	var middle:=Color("#a96f19").lerp(Color("#ce9024"),rng.randf())
	for edge in 7:
		surface.set_color(middle)
		surface.add_vertex(center)
		surface.set_color(Color("#e1aa31"))
		surface.add_vertex(points[edge])
		surface.set_color(Color("#ffda63"))
		surface.add_vertex(points[(edge+1)%7])

func _make_tweezers(at: Vector3) -> Node3D:
	var holder:=Node3D.new()
	add_child(holder)
	holder.position=at
	var steel:=_material(Color("#b9d4df"))
	steel.metallic=.34
	steel.roughness=.36
	var highlight:=_material(Color("#e1eff4"))
	var grip:=_material(Color("#19748b"))
	for side: int in [-1,1]:
		var jaw:=Node3D.new()
		jaw.name="LeftJaw" if side<0 else "RightJaw"
		holder.add_child(jaw)
		jaw.position=Vector3(side*.012,0,TOOL_LENGTH)
		_jaw_strip(jaw,steel,side,0.0,1.0,0.0,1.0)
		_jaw_strip(jaw,grip,side,.21,.68,.009,1.03)
		for i in 4:
			var t:=.30+i*.078
			_jaw_strip(jaw,highlight,side,t,t+.019,.017,.86)
	var bridge:=_sphere(Vector3(0,0,TOOL_LENGTH),.024,Color("#196271"),holder)
	bridge.scale=Vector3(1.32,.65,1.04)
	_pose_jaws(holder,1.0)
	return holder

func _jaw_strip(jaw: Node3D, material: StandardMaterial3D, side: int, start: float, end: float, lift: float, width_scale: float) -> void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array[Vector3]=[]
	var bevel: Array[Vector2]=[Vector2(-.62,-1),Vector2(.62,-1),Vector2(1,-.54),Vector2(1,.54),Vector2(.62,1),Vector2(-.62,1),Vector2(-1,.54),Vector2(-1,-.54)]
	for i in 9:
		var t:=lerpf(start,end,float(i)/8)
		var center:=Vector3(side*(.030*sin(t*PI)+.020*t),lift,-TOOL_LENGTH*t)
		var w:=(lerpf(.013,.008,t)+.006*sin(t*PI))*width_scale
		var h:=lerpf(.010,.005,t)
		for q in bevel:
			verts.append(center+Vector3(q.x*w,q.y*h,0))
	for i in 8:
		for j in 8:
			var k:=(j+1)%8
			for idx: int in [i*8+j,(i+1)*8+j,(i+1)*8+k,i*8+j,(i+1)*8+k,i*8+k]:
				surface.add_vertex(verts[idx])
	for j in range(1,7):
		for idx: int in [0,j,j+1,64,65+j,64+j]:
			surface.add_vertex(verts[idx])
	surface.generate_normals()
	var part:=MeshInstance3D.new()
	part.mesh=surface.commit()
	part.material_override=material
	jaw.add_child(part)

func _pose_jaws(holder: Node3D, gap: float) -> void:
	# The two arms flex from the joined end, not from the tip.
	holder.get_node(^"LeftJaw").rotation.y=lerpf(-.054,.132,gap)
	holder.get_node(^"RightJaw").rotation.y=lerpf(.054,-.132,gap)

func burr_world() -> Vector3:
	return paw_world()+Vector3(.045,.015,.014)

func tool_screen(correct: bool) -> Vector2:
	var center:=tweezers.to_global(Vector3(0,0,TOOL_LENGTH*.53)) if correct else sponge.global_position
	return camera.unproject_position(center)

func _over_tweezers(point: Vector2) -> bool:
	var tip:=camera.unproject_position(tweezers.global_position)
	var back:=camera.unproject_position(tweezers.to_global(Vector3(0,0,TOOL_LENGTH)))
	var nearest:=Geometry2D.get_closest_point_to_segment(point,tip,back)
	return nearest.distance_to(point)<=clampf(get_viewport().get_visible_rect().size.x*.026,22,41)

func bring_next() -> void:
	super.bring_next()
	for blot in spots: blot.hide()
	case_step=Case.LOOK
	extraction=-1.0
	jaw_gap=1.0
	tugging=false
	hint=""
	affected=pup.find_child("leg-front-left",true,false) as Node3D
	other=pup.find_child("leg-front-right",true,false) as Node3D
	if is_instance_valid(affected): paw_rest=affected.transform
	prickly=Node3D.new()
	pup.add_child(prickly)
	_sphere(Vector3.ZERO,.045,Color("#66432b"),prickly)
	for i in 6:
		var v:=Vector3(cos(i*TAU/6),.24,sin(i*TAU/6))
		_sphere(v*.044,.018,Color("#c69355"),prickly)
	prickly.hide()
	sign.text="A limping puppy"

func _is_paw_visit() -> bool:
	return true

func _walk(delta: float) -> void:
	var before:=state
	super._walk(delta)
	if _is_paw_visit() and before==Visit.ARRIVING:
		if state==Visit.ARRIVING:
			var limp:=pow(maxf(.0,sin(elapsed*10.0)),2)
			pup.position.y+=.10*limp
			pup.rotation.z=.12*limp-.045
		elif state==Visit.CARE:
			pup.rotation.z=0
			pup_anim.stop()
			if is_instance_valid(affected):
				affected.transform=paw_rest
				affected.position+=Vector3(.03,.27,.44)
				affected.rotation.x=-.48
			sign.text="She keeps lifting that paw."

func paw_world(front: bool=true) -> Vector3:
	var leg:=affected if front else other
	if is_instance_valid(leg): return leg.to_global(Vector3(0,-.21,.075))
	return pup.global_position+Vector3(.39 if front else .15,.25,.19 if front else -.17)

func paw_screen(front: bool=true) -> Vector2:
	return camera.unproject_position(paw_world(front))

func _screen_center() -> Vector2:
	return paw_screen() if is_instance_valid(pup) and case_step!=Case.WELL else super._screen_center()

func _focus_paw() -> void:
	camera.position=FOCUS_EYE
	camera.fov=36
	camera.look_at(paw_world()+Vector3(-.16,.12,.03))

func enter_station() -> void:
	super.enter_station()
	if not focused: return
	if case_step in [Case.CHOOSE,Case.PULL]: _focus_paw()
	else: _overview()

func _overview() -> void:
	camera.position=OVERVIEW_EYE
	camera.fov=43
	camera.look_at(OVERVIEW_TARGET)

func try_open_pointer(event: InputEvent) -> bool:
	opening=true
	var handled:=super.try_open_pointer(event)
	opening=false
	return handled

func _note(text: String) -> void:
	hint=text
	hint_until=elapsed+3.0

func _pick_tool(correct: bool) -> void:
	if not focused or state!=Visit.CARE or case_step not in [Case.CHOOSE,Case.PULL]: return
	if correct:
		case_step=Case.PULL
		hint=""
	else:
		_note("A sponge cannot grab that burr. Try the tweezers.")

func _begin() -> void:
	if opening or extraction>=0.0 or state!=Visit.CARE or not pending.is_empty() or not error_message.is_empty(): return
	var near:=maxf(38.0,get_viewport().get_visible_rect().size.x*.052)
	if case_step==Case.CHOOSE and _over_tweezers(cursor):
		_pick_tool(true)
		carrying=true
		return
	if case_step in [Case.CHOOSE,Case.PULL] and cursor.distance_to(tool_screen(false))<=clampf(near*.71,28,62):
		_pick_tool(false)
		return
	if case_step==Case.WELL:
		super._begin()
		return
	var here:=paw_screen()
	var there:=paw_screen(false)
	match case_step:
		Case.LOOK:
			if cursor.distance_to(here)<=near and (pad_down or cursor.distance_to(here)<=cursor.distance_to(there)+12.0):
				case_step=Case.CHOOSE
				step=3
				_focus_paw()
				hint=""
			elif cursor.distance_to(there)<=near:
				_note("That paw looks fine. Check the one she is holding up.")
		Case.CHOOSE:
			if cursor.distance_to(here)<=near: _note("A burr! Pick a tool that can grab it.")
		Case.PULL:
			if cursor.distance_to(camera.unproject_position(burr_world()))<=near*.84:
				_grip_burr()

func _grip_burr() -> void:
	carrying=false
	tugging=true
	grab_at=cursor
	hint=""

func _motion() -> void:
	if case_step!=Case.PULL or extraction>=0.0: return
	var burr_center:=camera.unproject_position(burr_world())
	if carrying and cursor.distance_to(burr_center)<=maxf(29,get_viewport().get_visible_rect().size.x*.039):
		_grip_burr()
		return
	if not tugging: return
	var threshold:=clampf(get_viewport().get_visible_rect().size.x*.066,39,82)
	var pull:=cursor-grab_at
	if pull.length()<threshold: return
	pulled_to=burr_center+pull.limit_length(threshold)
	extraction=0.0
	_note("Got it!")

func _process(delta: float) -> void:
	if extraction>=0.0:
		extraction+=delta
		if extraction>=.52:
			extraction=-1.0
			tugging=false
			case_step=Case.WELL
			step=DONE
			hint=""
			prickly.hide()
			if is_instance_valid(affected): affected.transform=paw_rest
			_play_puppy("gesture-positive")
			sign.text="That feels better!"
			if focused: _overview()
	jaw_gap=move_toward(jaw_gap,0.0 if tugging or extraction>=0.0 else 1.0,delta*15.0)
	super._process(delta)

func _cancel_drag() -> void:
	super._cancel_drag()
	carrying=false
	tugging=false

func handle(event: InputEvent) -> bool:
	if _is_paw_visit() and focused and ((event is InputEventJoypadButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo)):
		if (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X) or (event is InputEventKey and event.physical_keycode==KEY_1):
			_pick_tool(true)
			cursor=paw_screen()
			return true
		if (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y) or (event is InputEventKey and event.physical_keycode==KEY_2):
			_pick_tool(false)
			return true
	return super.handle(event)

func _show_tool() -> void:
	var inspecting:=state==Visit.CARE and case_step in [Case.CHOOSE,Case.PULL]
	tray.visible=inspecting
	tool.visible=inspecting
	if inspecting:
		tool.position=SPONGE_REST
		tool.rotation.y=.22
		sponge.visible=true
		cloth.visible=false
		for drop in droplets: drop.hide()
	tweezers.visible=inspecting and case_step==Case.CHOOSE
	pointer_tweezers.visible=inspecting and case_step==Case.PULL
	if not is_instance_valid(prickly): return
	prickly.visible=inspecting
	if not inspecting: return
	var at:=burr_world()
	prickly.global_position=at
	if not pointer_tweezers.visible: return
	var screen_at:=camera.unproject_position(at)
	var depth:=absf(camera.to_local(at).z)-.026
	var target:=cursor
	if extraction>=0.0:
		target=pulled_to.lerp(tool_screen(true),smoothstep(.09,.47,extraction))
	elif tugging:
		target=screen_at+(cursor-grab_at).limit_length(82.0)*.60
	elif cursor.distance_to(screen_at)<=maxf(27.0,get_viewport().get_visible_rect().size.x*.047):
		target=screen_at
	var tip:=camera.project_position(target,depth)
	var width:=get_viewport().get_visible_rect().size.x
	var angle:=lerpf(.39,2.76,smoothstep(width*.77,width*.97,target.x))
	var side:=Vector2.from_angle(angle)
	var axis:=(camera.project_position(target+side*100.0,depth)-tip).normalized()
	var up:=camera.global_basis.z.normalized()
	pointer_tweezers.global_transform=Transform3D(Basis(up.cross(axis).normalized(),up,axis),tip)
	_pose_jaws(pointer_tweezers,jaw_gap)
	if tugging or extraction>=0.0:
		prickly.global_position=pointer_tweezers.global_position

func _exit_view() -> void:
	super._exit_view()
	if is_instance_valid(tray): tray.hide()
	if is_instance_valid(prickly): prickly.hide()
	if is_instance_valid(tweezers): tweezers.hide()
	if is_instance_valid(pointer_tweezers): pointer_tweezers.hide()

func _refresh() -> void:
	super._refresh()
	if not focused: return
	title.text="The sore paw"
	progress.hide()
	paw_hint.visible=state==Visit.CARE and case_step!=Case.WELL and not tugging and extraction<0.0
	if paw_hint.visible:
		paw_hint.text="Look here" if case_step==Case.LOOK else "Burr"
		paw_hint.position=paw_screen()+Vector2(-32,20)
	if not error_message.is_empty() or state!=Visit.CARE: return
	if not hint.is_empty() and elapsed<hint_until:
		label.text=hint
		return
	match case_step:
		Case.LOOK: label.text="Something is bothering this puppy. Which paw is she lifting?"
		Case.CHOOSE: label.text="A burr! Pick a tool from the tray."
		Case.PULL: label.text="Hold the tweezers on the burr, then pull away."
		Case.WELL: label.text="All better! Tap the puppy to return her to the owner."

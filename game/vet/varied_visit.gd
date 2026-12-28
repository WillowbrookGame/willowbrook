extends "res://game/vet/paw_visit.gd"
## Clinic queue deals each case once before reshuffling.
enum Patient { PAW, MUD, TANGLES, LEAVES, SAP }
enum CareTool { NONE, SPONGE, BRUSH, TWEEZERS }

const EXAM_EYE:=Vector3(4.43,2.02,2.89)
const EXAM_TARGET:=Vector3(3.15,.43,1.15)
const EXAM_SPONGE:=Vector3(3.62,.136,1.33)
const BRUSH_REST:=Vector3(3.62,.146,.99)
const EXAM_TWEEZERS:=Vector3(3.80,.133,.615)
const MUD_POSITIONS: Array[Vector3]=[
	Vector3(-.158,.345,-.154),Vector3(-.181,.29,-.035),
	Vector3(-.168,.357,.047),Vector3(-.085,.41,-.18),
	Vector3(.060,.438,-.13),Vector3(-.067,.447,-.035)
]
const TUFT_POSITIONS: Array[Vector3]=[
	Vector3(-.163,.366,.025),Vector3(-.149,.377,-.137),Vector3(.05,.446,-.106)
]

const LEAF_POSITIONS: Array[Vector3]=[
	Vector3(-.164,.335,-.15),Vector3(-.178,.32,.01),Vector3(-.068,.442,-.104)
]
const SAP_POSITIONS: Array[Vector3]=[Vector3(-.169,.35,-.099),Vector3(-.056,.435,-.16)]
const FIRST_BATCH: Array[int]=[Patient.MUD,Patient.TANGLES,Patient.LEAVES,Patient.SAP]
const SAP_SOAK:=.52

var softened: Array[float]=[]
var mark_home: Array[Vector3]=[]
var leaf_grab:=-1
var leaf_origin:=Vector2.ZERO
var leaf_drop:=-1
var drop_time:=0.0
var drop_from:=Vector3.ZERO

var patient:=Patient.PAW
var deck: Array[int]=[Patient.PAW]
var brush: Node3D
var selected:=CareTool.NONE
var applying:=false
var last_at:=Vector2.ZERO
var coat_marks: Array[Node3D]=[]
var worked: Array[float]=[]
var feedback:=0.0
var feedback_mark:=-1

func configure(room_host: Node3D, walker: CharacterBody3D, scene_puppy: Node3D, browser: Node=null) -> void:
	super.configure(room_host,walker,scene_puppy,browser)
	brush=_make_brush()
	_overview()
	for part in tray.get_children():
		tray.remove_child(part)
		part.queue_free()
	tray.position=Vector3(3.62,.057,1.00)
	_box(tray,Vector3.ZERO,Vector3(.44,.04,1.04),_material(Color("#d5e8e3")))
	var trim:=_material(Color("#8ebbb6"))
	for side: float in [-1.0,1.0]:
		_box(tray,Vector3(side*.214,.029,0),Vector3(.024,.047,1.06),trim)
		_box(tray,Vector3(0,.029,side*.523),Vector3(.44,.047,.024),trim)
		_box(tray,Vector3(0,.014,side*.171),Vector3(.42,.03,.016),trim)
	_rest_tray()

func _rest_tray() -> void:
	tray.show()
	tool.show()
	sponge.show()
	cloth.hide()
	tool.position=EXAM_SPONGE
	tool.rotation.y=.16
	tweezers.show()
	tweezers.position=EXAM_TWEEZERS
	brush.show()
	brush.position=BRUSH_REST
	brush.rotation=Vector3(.25,.67,-.39)
	for drop in droplets: drop.hide()

func end_shift() -> void:
	super.end_shift()
	_rest_tray()

func _make_brush() -> Node3D:
	var model:=Node3D.new()
	add_child(model)
	model.name="CoatBrush"
	var violet:=_material(Color("#9f5cb4"))
	var rubber:=_material(Color("#633e7c"))
	var cap:=_sphere(Vector3(0,0,-.066),.093,Color("#b373cb"),model)
	cap.scale=Vector3(.91,.31,1.11)
	var pad:=_sphere(Vector3(0,-.018,-.066),.076,Color("#683f75"),model)
	pad.scale=Vector3(.93,.23,1.17)
	var handle_part:=_sphere(Vector3(0,0,.082),.067,Color("#a45fb8"),model)
	handle_part.scale=Vector3(.57,.29,1.76)
	_box(model,Vector3(0,.018,.078),Vector3(.051,.011,.097),violet)
	var pin:=CylinderMesh.new()
	pin.top_radius=.0065
	pin.bottom_radius=.0035
	pin.height=.032
	pin.radial_segments=5
	var comb:=MultiMesh.new()
	comb.transform_format=MultiMesh.TRANSFORM_3D
	comb.mesh=pin
	comb.instance_count=25
	for i in 25:
		comb.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3((i%5-2)*.024,-.038,(floorf(i/5.0)-2)*.027-.065)))
	var tips:=MultiMeshInstance3D.new()
	tips.multimesh=comb
	tips.material_override=rubber
	model.add_child(tips)
	return model

func _deal() -> void:
	if deck.is_empty():
		deck=FIRST_BATCH.duplicate()
		deck.push_back(Patient.PAW)
		deck.shuffle()
		if deck[0]==patient:
			var last: int=deck.pop_front()
			deck.push_back(last)
	patient=deck.pop_front() as Patient
	# Make the familiar paw first, then show both new visits before repeating.
	if visits==0 and patient==Patient.PAW:
		deck=FIRST_BATCH.duplicate()
		deck.shuffle()

func start_shift() -> void:
	if state!=Visit.OFF: return
	deck=[Patient.PAW]
	super.start_shift()

func _wallet_case() -> String:
	return ["paw","mud","tangles","leaves","sap"][patient]

func _wallet_targets_complete() -> int:
	if _is_paw_visit(): return 1 if case_step==Case.WELL else 0
	var count:=0
	for amount: float in worked:
		if amount>=1.0: count+=1
	return count

func _is_paw_visit() -> bool:
	return patient==Patient.PAW

func bring_next() -> void:
	_deal()
	super.bring_next()
	selected=CareTool.NONE
	feedback=0.0
	feedback_mark=-1
	coat_marks.clear()
	worked.clear()
	softened.clear()
	mark_home.clear()
	leaf_grab=-1
	leaf_drop=-1
	if _is_paw_visit(): return
	var places:=MUD_POSITIONS
	match patient:
		Patient.TANGLES: places=TUFT_POSITIONS
		Patient.LEAVES: places=LEAF_POSITIONS
		Patient.SAP: places=SAP_POSITIONS
	for i in places.size():
		var mark:=Node3D.new()
		pup.add_child(mark)
		mark.position=places[i]
		var side:=absf(places[i].x)>.12
		if side: mark.rotation.z=PI*.5
		match patient:
			Patient.MUD: _make_mud(mark,i)
			Patient.TANGLES: _make_tuft(mark,i)
			Patient.LEAVES: _make_leaf(mark,i)
			Patient.SAP: _make_sap(mark,i)
		coat_marks.append(mark)
		mark_home.append(places[i])
		worked.append(0.0)
		softened.append(0.0)
	sign.text=_visit_title()

func _make_mud(mark: Node3D, i: int) -> void:
	var patch:=_sphere(Vector3.ZERO,.069,Color("#80502d") if i%2==0 else Color("#9a6337"),mark)
	patch.scale=Vector3(1.0,.26,.78)
	patch.rotation.y=i*.9
	for j in 4:
		var offset:=Vector3(cos(j*2.2+i),0,sin(j*2.2+i))*.050
		var fleck:=_sphere(offset,.017+float(j%2)*.009,Color("#996634"),mark)
		fleck.scale=Vector3(1,.32,.74)

func _make_tuft(mark: Node3D, i: int) -> void:
	# Curled, crossed locks protrude from the coat until brushed flat.
	var knot:=_sphere(Vector3(0,.008,0),.056,Color("#ab6239"),mark)
	knot.scale=Vector3(1.0,.44,.80)
	for curl in 2:
		var previous:=Vector3(-.034,.013,.015*(curl*2-1))
		for j in 9:
			var t:=float(j+1)/9
			var theta:=t*TAU*.69+curl*1.66+i*.33
			var next:=Vector3(cos(theta)*.059*t,.018+.019*sin(t*PI),sin(theta)*.057*t)
			var lock:=_sphere((previous+next)*.50,lerpf(.020,.007,t),Color("#c57b48") if curl==0 else Color("#e3a063"),mark)
			lock.look_at(lock.global_position+mark.global_basis*(next-previous),mark.global_basis.y.normalized())
			lock.scale.z=maxf(1.18,previous.distance_to(next)/.023)
			previous=next

func _make_leaf(mark: Node3D, index: int) -> void:
	# One folded blade with a raised center ridge, a stem and visible veins.
	var leaf:=Node3D.new()
	mark.add_child(leaf)
	leaf.rotate_y([.48,-.66,1.44][index])
	var green:=Color("#779b39") if index!=1 else Color("#b99b37")
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: Array[Vector3]=[]
	var right: Array[Vector3]=[]
	var spine: Array[Vector3]=[]
	for i in 13:
		var t:=float(i)/12.0
		var z:=lerpf(-.069,.077,t)
		var width:=.049*pow(sin(t*PI),.78)*(1.0 if i%2==0 else .85)
		var curve:=.014*sin(t*PI)
		spine.append(Vector3(curve,.035+.014*sin(t*PI),z))
		left.append(Vector3(curve-width,.020+.012*t,z))
		right.append(Vector3(curve+width,.015+.012*t,z))
	for i in 12:
		strip.set_color(green.lightened(.12))
		for v in [spine[i],left[i+1],left[i],spine[i],spine[i+1],left[i+1]]:
			strip.add_vertex(v)
		strip.set_color(green.darkened(.12))
		for v in [spine[i],right[i],right[i+1],spine[i],right[i+1],spine[i+1]]:
			strip.add_vertex(v)
	strip.generate_normals()
	var blade:=MeshInstance3D.new()
	blade.mesh=strip.commit()
	var colored:=_material(Color.WHITE)
	colored.vertex_color_use_as_albedo=true
	colored.cull_mode=BaseMaterial3D.CULL_DISABLED
	blade.material_override=colored
	leaf.add_child(blade)
	var vein:=_material(Color("#d4d17a"))
	for i in 12:
		_leaf_vein(leaf,spine[i]+Vector3.UP*.0009,spine[i+1]+Vector3.UP*.0009,.003,vein)
	for i in [3,5,7,9]:
		_leaf_vein(leaf,spine[i]+Vector3.UP*.002,left[i+2].lerp(spine[i+2],.18)+Vector3.UP*.003,.002,vein)
		_leaf_vein(leaf,spine[i]+Vector3.UP*.002,right[i+2].lerp(spine[i+2],.18)+Vector3.UP*.003,.002,vein)
	_leaf_vein(leaf,spine[0],Vector3(-.012,.020,-.110),.004,_material(Color("#785439")))

func _leaf_vein(leaf: Node3D, a: Vector3, b: Vector3, radius: float, mat: StandardMaterial3D) -> void:
	var vein:=_box(leaf,(a+b)*.5,Vector3(radius,radius,a.distance_to(b)),mat)
	vein.look_at(leaf.to_global(b),leaf.global_basis.y.normalized())

func _make_sap(mark: Node3D, i: int) -> void:
	var glaze:=_material(Color("#ba641b"))
	glaze.roughness=.24
	for j in 5:
		var offset:=Vector3(cos(j*2.3+i)*.038,0,sin(j*2.3+i)*.027)
		if j==0: offset=Vector3.ZERO
		var drop:=_sphere(offset,.065 if j==0 else .029,Color.WHITE,mark)
		drop.material_override=glaze
		drop.scale=Vector3(1.0,.35,.77)
	var highlight:=_sphere(Vector3(-.023,.022,.016),.023,Color("#f9b95a"),mark)
	highlight.scale=Vector3(1.3,.15,.32)
	var foam:=_sphere(Vector3.ZERO,.067,Color("#f8ecc3"),mark)
	foam.name="Softened"
	foam.scale=Vector3(1.0,.42,.75)
	foam.hide()
	for j in 4:
		var fleck:=_sphere(Vector3(cos(j*2.3)*.030,.024,sin(j*2.3)*.023),.014,Color("#fffae2"),foam)
		fleck.scale=Vector3(1,.56,.86)

func _visit_title() -> String:
	match patient:
		Patient.MUD: return "Muddy pup"
		Patient.TANGLES: return "Tangled fur"
		Patient.LEAVES: return "Leaves in the coat"
		Patient.SAP: return "Sticky sap"
	return "The sore paw"

func _walk(delta: float) -> void:
	var before:=state
	super._walk(delta)
	if before==Visit.ARRIVING and state==Visit.CARE and not _is_paw_visit():
		# Freeze only the settled pose, so details and hit targets stay aligned.
		pup_anim.stop()
		match patient:
			Patient.MUD: sign.text="She found a muddy puddle."
			Patient.TANGLES: sign.text="Her fur is all tangled."
			Patient.LEAVES: sign.text="She rolled in a leaf pile."
			Patient.SAP: sign.text="She brushed against a pine tree."

func _overview() -> void:
	camera.position=EXAM_EYE
	camera.fov=38
	camera.look_at(to_global(EXAM_TARGET))

func _focus_paw() -> void:
	# Picking a paw changes the tools, not the framing.
	_overview()

func _screen_center() -> Vector2:
	if _is_paw_visit() or not is_instance_valid(pup): return super._screen_center()
	return camera.unproject_position(pup.to_global(Vector3(0,.42,0)))

func brush_screen() -> Vector2:
	return camera.unproject_position(to_global(BRUSH_REST))

func sponge_screen() -> Vector2:
	return camera.unproject_position(to_global(EXAM_SPONGE))

func _tray_choice() -> CareTool:
	var reach:=clampf(get_viewport().get_visible_rect().size.x*.039,26,48)
	var brush_dist:=cursor.distance_to(brush_screen())
	var sponge_dist:=cursor.distance_to(sponge_screen())
	if _over_tweezers(cursor) and tweezers.visible and minf(brush_dist,sponge_dist)>reach*.80:
		return CareTool.TWEEZERS
	if minf(brush_dist,sponge_dist)<=reach:
		return CareTool.BRUSH if brush_dist<sponge_dist else CareTool.SPONGE
	return CareTool.NONE

func mark_screen(i: int) -> Vector2:
	return camera.unproject_position(coat_marks[i].global_position)

func brush_direction() -> Vector2:
	var front:=camera.unproject_position(pup.to_global(Vector3(0,.59,.20)))
	var rear:=camera.unproject_position(pup.to_global(Vector3(0,.59,-.24)))
	return (rear-front).normalized()

func _choose_coat_tool(choice: CareTool) -> bool:
	var right:=CareTool.SPONGE
	if patient==Patient.TANGLES: right=CareTool.BRUSH
	if patient==Patient.LEAVES: right=CareTool.TWEEZERS
	if choice!=right:
		match patient:
			Patient.MUD: _note("Try the sponge for the mud.")
			Patient.TANGLES: _note("Try the brush on those tangles.")
			Patient.LEAVES: _note("Try the tweezers to lift the leaves.")
			Patient.SAP: _note("Try holding the sponge on the sap.")
		return false
	selected=choice
	hint=""
	return true

func _begin() -> void:
	if opening or not focused or state!=Visit.CARE or not error_message.is_empty(): return
	if account!=null and ticket.is_empty(): return
	if case_step==Case.WELL:
		super._begin()
		return
	var choice:=_tray_choice()
	if _is_paw_visit():
		if extraction>=0.0: return
		if choice!=CareTool.NONE and case_step==Case.LOOK and cursor.distance_to(paw_screen())>maxf(29.0,get_viewport().get_visible_rect().size.x*.039):
			_note("Check the paw she is holding up first.")
			return
		if choice==CareTool.BRUSH and case_step in [Case.CHOOSE,Case.PULL]:
			_note("That burr needs tweezers, not a brush.")
			return
		super._begin()
		return
	if choice!=CareTool.NONE:
		applying=_choose_coat_tool(choice)
	elif selected!=CareTool.NONE:
		applying=true
	else:
		_note("Pick a tool from the tray first.")
	last_at=cursor
	if applying and patient==Patient.LEAVES and choice==CareTool.NONE:
		_try_leaf()

func _near_mark(point: Vector2, radius: float) -> int:
	var hit:=-1
	for i in coat_marks.size():
		if worked[i]>=1.0: continue
		var distance:=point.distance_to(mark_screen(i))
		if distance<radius:
			radius=distance
			hit=i
	return hit

func _try_leaf() -> void:
	if leaf_drop>=0: return
	var hit:=_near_mark(cursor,clampf(get_viewport().get_visible_rect().size.x*.028,20,37))
	if hit<0: return
	leaf_grab=hit
	leaf_origin=cursor
	hint=""

func _pull_leaf() -> void:
	if leaf_drop>=0: return
	if leaf_grab<0:
		_try_leaf()
		return
	var move:=cursor-leaf_origin
	if move.length()<clampf(get_viewport().get_visible_rect().size.x*.052,33,65): return
	var mark:=coat_marks[leaf_grab]
	var home:=pup.to_global(mark_home[leaf_grab])
	drop_from=camera.project_position(camera.unproject_position(home)+move.limit_length(65),absf(camera.to_local(home).z)-.03)
	leaf_drop=leaf_grab
	worked[leaf_drop]=1.0
	leaf_grab=-1
	drop_time=0.0

func _motion() -> void:
	if _is_paw_visit():
		super._motion()
		return
	if not applying or state!=Visit.CARE or case_step==Case.WELL: return
	if patient==Patient.LEAVES:
		_pull_leaf()
		return
	var movement:=cursor-last_at
	if movement.length()<2.5: return
	var viewport_width:=get_viewport().get_visible_rect().size.x
	var scaled:=clampf(viewport_width/1100.0,.52,1.8)
	var hit_radius:=31.0*scaled if patient==Patient.MUD else 34.0*scaled
	var samples:=clampi(ceili(movement.length()/7.0),1,100)
	var segment:=movement.length()/float(samples)/scaled
	var toward_tail:=movement.normalized().dot(brush_direction())
	var backstroke:=false
	for s in range(1,samples+1):
		var point:=last_at.lerp(cursor,float(s)/float(samples))
		var best:=hit_radius
		var hit:=-1
		for i in coat_marks.size():
			if worked[i]>=1.0: continue
			var distance:=point.distance_to(mark_screen(i))
			if distance<best:
				best=distance
				hit=i
		if hit<0: continue
		if patient==Patient.SAP and softened[hit]<SAP_SOAK: continue
		if patient==Patient.TANGLES and toward_tail<.24:
			backstroke=true
			continue
		worked[hit]=minf(1.0,worked[hit]+segment/(58.0 if patient==Patient.MUD else 44.0))
		coat_marks[hit].scale=Vector3.ONE.lerp(Vector3.ONE*.29,worked[hit])
		coat_marks[hit].visible=worked[hit]<1.0
		feedback=.24
		feedback_mark=hit
	last_at=cursor
	if backstroke and feedback<=0.0 and (hint.is_empty() or elapsed>=hint_until): _note("Brush from head toward tail.")
	_finish_if_clear()

func _finish_if_clear() -> void:
	if not worked.is_empty() and not worked.any(func(amount: float) -> bool: return amount<1.0):
		case_step=Case.WELL
		step=DONE
		applying=false
		selected=CareTool.NONE
		hint=""
		_play_puppy("gesture-positive")
		sign.text="All clean!" if patient in [Patient.MUD,Patient.SAP] else "That feels better!"

func _process(delta: float) -> void:
	feedback=maxf(0.0,feedback-delta)
	if state==Visit.CARE:
		if patient==Patient.SAP and applying and focused and selected==CareTool.SPONGE:
			var hit:=_near_mark(cursor,clampf(get_viewport().get_visible_rect().size.x*.032,24,43))
			if hit>=0 and softened[hit]<SAP_SOAK:
				softened[hit]=minf(SAP_SOAK,softened[hit]+delta)
				feedback=.18
				feedback_mark=hit
				if softened[hit]>=SAP_SOAK:
					coat_marks[hit].get_node(^"Softened").show()
					_note("The sap softened. Wipe it away!")
		if leaf_drop>=0:
			drop_time+=delta
			var mark:=coat_marks[leaf_drop]
			var t:=clampf(drop_time/.42,0.0,1.0)
			mark.global_position=drop_from+Vector3(.28*t,.17*sin(PI*t)-.55*t*t,.12*t)
			mark.rotate_object_local(Vector3.FORWARD,delta*5.8)
			mark.scale=Vector3.ONE.lerp(Vector3.ONE*.47,t)
			if t>=1.0:
				mark.hide()
				leaf_drop=-1
				_finish_if_clear()
	super._process(delta)

func _cancel_drag() -> void:
	super._cancel_drag()
	applying=false
	if leaf_grab>=0 and leaf_grab<coat_marks.size() and is_instance_valid(coat_marks[leaf_grab]):
		coat_marks[leaf_grab].position=mark_home[leaf_grab]
	leaf_grab=-1

func _exit_view() -> void:
	super._exit_view()
	_rest_tray()

func _show_tool() -> void:
	if _is_paw_visit():
		super._show_tool()
		_rest_tray()
		tweezers.visible=not pointer_tweezers.visible
		return
	_rest_tray()
	pointer_tweezers.hide()
	paw_hint.hide()
	if state!=Visit.CARE or case_step==Case.WELL or not applying: return
	var depth:=absf(camera.to_local(pup.to_global(Vector3(0,.54,0))).z)-.37
	var tip:=camera.project_position(cursor,depth)
	if selected==CareTool.SPONGE:
		tool.global_position=tip
		tool.rotation.y=.24+sin(elapsed*15.0)*.12
		if feedback>0 and feedback_mark>=0:
			var center:=coat_marks[feedback_mark].global_position
			for i in 4:
				var bubble:=droplets[i]
				var phase:=fposmod(elapsed*1.9+i*.22,1.0)
				bubble.show()
				bubble.global_position=center+Vector3(cos(i*2.4)*.088,.04+phase*.17,sin(i*2.4)*.088)
				bubble.scale=Vector3.ONE*(.92-phase*.56)
	elif selected==CareTool.BRUSH:
		brush.global_position=tip+Vector3(.070,.043,.035)
	elif selected==CareTool.TWEEZERS and leaf_drop<0:
		_show_leaf_tweezers(depth)

func _show_leaf_tweezers(default_depth: float) -> void:
	tweezers.hide()
	pointer_tweezers.show()
	var tip_point:=cursor
	var depth:=default_depth
	if leaf_grab>=0:
		var home:=pup.to_global(mark_home[leaf_grab])
		depth=absf(camera.to_local(home).z)-.03
		tip_point=camera.unproject_position(home)+(cursor-leaf_origin)*.74
	var tip:=camera.project_position(tip_point,depth)
	var angle:=lerpf(.39,2.76,smoothstep(.77,.97,tip_point.x/get_viewport().get_visible_rect().size.x))
	var axis:=(camera.project_position(tip_point+Vector2.from_angle(angle)*100,depth)-tip).normalized()
	var up:=camera.global_basis.z.normalized()
	pointer_tweezers.global_transform=Transform3D(Basis(up.cross(axis).normalized(),up,axis),tip)
	_pose_jaws(pointer_tweezers,0.0 if leaf_grab>=0 else 1.0)
	if leaf_grab>=0:
		coat_marks[leaf_grab].global_position=tip

func _refresh() -> void:
	super._refresh()
	if not focused: return
	if state==Visit.CARE and account!=null and error_message.is_empty():
		if ticket.is_empty():
			label.text="Getting the puppy settled."
			return
		if case_step==Case.WELL and wallet_ack<_wallet_targets_complete():
			label.text="All better! Getting ready to hand her back."
			return
	if _is_paw_visit():
		if case_step==Case.LOOK: paw_hint.hide()
		return
	title.text=_visit_title()
	paw_hint.hide()
	if state!=Visit.CARE or not error_message.is_empty(): return
	if case_step==Case.WELL:
		label.text="All better! Tap the puppy to return her to the owner."
	elif not hint.is_empty() and elapsed<hint_until:
		label.text=hint
	elif selected==CareTool.NONE:
		match patient:
			Patient.MUD: label.text="Those mud spots need a scrub. Pick a tool."
			Patient.TANGLES: label.text="That fur is tangled. Pick a tool."
			Patient.LEAVES: label.text="She's got leaves stuck in her fur. Pick a tool."
			Patient.SAP: label.text="Those shiny spots are sticky sap. Pick a tool."
	else:
		match patient:
			Patient.MUD: label.text="Rub the sponge over the muddy patches."
			Patient.TANGLES: label.text="Brush the tangles from head toward tail."
			Patient.LEAVES: label.text="Grip each leaf and pull it away."
			Patient.SAP: label.text="Hold the sponge on each spot to soften it, then wipe."

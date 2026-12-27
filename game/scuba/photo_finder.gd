extends Control
## A short, steady frame of a living fish or a physical landmark.
const MISSION := preload("res://game/scuba/photo_missions.gd")
const PHOTOS := preload("res://game/scuba/reef_photos.gd")
const UI := preload("res://game/scuba/dive_style.gd")
const HOLD := .48
var reef: Node3D
var state := {}
var targets: Array[Dictionary] = []
var focus := 0.0
var subject := ""
var _spot := Vector2.ZERO
var _hint := ""
var _ready_shot := false
var _individual: Node3D
var _waiting := false

func setup(host: Node3D) -> void:
	reef = host
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var account: Node = reef._photo_account
	if account!=null and account.has_signal("survey_reply"):
		account.survey_reply.connect(_reply)
	refresh()

func refresh() -> void:
	state = MISSION.read(reef._profile,reef._photo_account)
	targets.clear()
	if not state.is_empty() and state.shots>=0:
		targets = MISSION.pair(state.done)
	_reset()

func _reset() -> void:
	subject = ""
	focus = 0
	_individual = null
	_ready_shot = false
	_hint = ""
	queue_redraw()

func goal() -> String:
	if targets.is_empty(): return ""
	if _waiting: return "Saving photo…"
	if state.shots==3: return "2/2 photos  ·  Return to Dive Shop"
	if state.shots==0: return "%s  +  %s" % [targets[0].name,targets[1].name]
	return "1/2 photos  ·  "+str(targets[1 if state.shots==1 else 0].name)

func bearing() -> Dictionary:
	if targets.is_empty() or state.shots==3 or _waiting: return {}
	var i := 0
	if state.shots==1 or (state.shots==0 and reef.diver.position.distance_to(MISSION.point(targets[1]))<reef.diver.position.distance_to(MISSION.point(targets[0]))): i=1
	return {"point":MISSION.point(targets[i]),"label":"Fish" if i==0 else "Site"}

func update(delta: float, blocked: bool) -> void:
	if reef._photo_account!=null and reef._photo_account.has_method("send_survey"):
		if not reef._photo_account.admitted:
			if not subject.is_empty(): _reset()
			return
		if state!=reef._photo_account.reef_survey: refresh()
	if blocked or targets.is_empty() or state.shots==3 or _waiting:
		if not subject.is_empty(): _reset()
		return
	var cam: Camera3D = reef.camera
	var center := size*.5
	var limit := minf(size.x,size.y)
	var best := limit*.46
	var chosen := -1
	var at := Vector3.ZERO
	var actor: Node3D
	for i in 2:
		if state.shots & (1<<i): continue
		var target := targets[i]
		if reef.diver.position.distance_to(MISSION.point(target))> (15 if i==0 else 18): continue
		var nodes: Array[Node3D] = []
		if i==0:
			var species: String = PHOTOS.entry_for_id(target.id).species
			for fish: Dictionary in reef.art._fish:
				if fish.species==species and fish.node!=null: nodes.append(fish.node)
		else: nodes.append(null)
		for node in nodes:
			var pos := node.global_position if node!=null else MISSION.point(target)
			if not cam.is_position_in_frustum(pos): continue
			var spot := cam.unproject_position(pos)
			var offset := center.distance_to(spot)
			if offset>=best: continue
			var sight := PhysicsRayQueryParameters3D.create(cam.global_position,pos,1)
			var wall := cam.get_world_3d().direct_space_state.intersect_ray(sight)
			# The plane's target is inside its own cockpit collider.
			if not wall.is_empty() and wall.position.distance_to(pos)>(2.6 if target.id=="plane" else .35): continue
			chosen=i
			best=offset
			at=pos
			actor=node
			_spot=spot
	if chosen<0:
		if not subject.is_empty(): _reset()
		return
	if _individual!=actor or subject!=targets[chosen].id: focus=0
	subject=targets[chosen].id
	_individual=actor
	var distance := cam.global_position.distance_to(at)
	_hint=""
	if distance>(11.8 if chosen==0 else 17.5): _hint="Swim closer"
	elif distance<(2.0 if chosen==0 else 6.0): _hint="Back up"
	elif best>limit*.165: _hint="Center the shot"
	if _hint.is_empty(): focus=minf(HOLD,focus+delta)
	else: focus=0
	_ready_shot=focus>=HOLD
	if _hint.is_empty(): _hint="Take photo!" if _ready_shot else "Hold steady"
	queue_redraw()

func _flash(text: String, ok: bool) -> void:
	reef.treasure_banner.text=text
	reef.treasure_banner.add_theme_color_override("font_color",UI.FOAM if ok else UI.GOLD)
	reef.treasure_banner.show()
	reef._banner_time=3.1

func shoot() -> Dictionary:
	if _waiting: return {"ok":false,"pending":true}
	if targets.is_empty() or state.shots==3: return {}
	update(0.0,false)
	if subject.is_empty(): return {}
	if not _ready_shot:
		# A loose photo can still go in the normal book.
		if _spot.distance_to(size*.5)>minf(size.x,size.y)*.165: return {}
		_flash(_hint+" for the assignment.",false)
		return {"ok":false,"text":_hint}
	var id := subject
	if not MISSION.submit(reef._profile,reef._photo_account,id,state.done):
		_flash("Could not save. Try that shot again.",false)
		return {"ok":false}
	_waiting=reef._photo_account!=null
	if _waiting: _reset()
	else: _reply(id,true,"")
	return {"ok":true,"pending":_waiting,"subject":id}

func _reply(id: String, ok: bool, text: String) -> void:
	_waiting=false
	if not ok:
		_flash(text,false)
		return
	refresh()
	reef._reef_photos=PHOTOS.load_collection_reef(reef._profile,reef._photo_account)
	if targets.is_empty(): return
	var title: String = targets[0].name if id==targets[0].id else targets[1].name
	_flash(title+" captured!  "+goal(),true)

func _draw() -> void:
	if subject.is_empty() or reef.is_book_open(): return
	var s: float = reef.sonar.factor
	var color := UI.FOAM if _ready_shot else UI.GOLD
	var r := 27.0*s
	for side in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
		var p: Vector2 = _spot+side*r
		var line := PackedVector2Array([p-Vector2(side.x*11*s,0),p,p-Vector2(0,side.y*11*s)])
		draw_polyline(line,UI.INK,5*s,true)
		draw_polyline(line,color,2.6*s,true)
	var box := Rect2(_spot+Vector2(-68,36)*s,Vector2(136,27)*s)
	draw_style_box(UI.box(UI.GLASS,10),box)
	draw_string(ThemeDB.fallback_font,box.position+Vector2(0,18)*s,_hint,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,roundi(14*s),color)
	if focus>0:
		draw_line(box.position+Vector2(7,25)*s,box.position+Vector2(7+122*focus/HOLD,25)*s,color,3*s)

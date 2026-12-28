extends "res://game/interiors/room.gd"

const HOME_ART := preload("res://game/home/room_art.gd")
const TANK_PANEL:=preload("res://game/home/aquarium_panel.gd")
var _tank_panel: TANK_PANEL

const EDIT_CAMERA := preload("res://game/interiors/home_decorator_camera.gd")
var _decorator: EDIT_CAMERA
var _editor_key := ""
var _edit_room := 0
var _edit_rooms := 1
var _edit_pieces: Array = []
var _edit_indices: Array[int] = []
var _edit_supports: Array[Dictionary] = []
var _edit_surfaces: OptionButton
var _edit_hint: Label
var _edit_apply: Button
var _edit_pack: Button
var _edit_turn := 0
var _edit_at := Vector2.ZERO
var _edit_orbit := false
var _drag_orbit := false
var _drag_offset := Vector2.ZERO
var _drag_height := 0.0
var _edit_pointer := -1
var _edit_mouse_button := MOUSE_BUTTON_LEFT


# Draw public sample materials a frame at a time during the first swing.
# The viewport belongs to this room, so cancellation releases it too.
# No furniture, profile or guest data is used to prepare the shaders.
func prepare_tank(door: Node) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(16,16)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	view.find_world_3d().environment = get_world_3d().environment
	var camera := Camera3D.new()
	camera.position = Vector3(0,1.3,5)
	view.add_child(camera)
	view.add_child(DirectionalLight3D.new())

	await get_tree().process_frame
	var sample := TANK_PANEL.TANK.new()
	view.add_child(sample)
	for part in sample.get_children(): part.hide()
	await get_tree().process_frame
	sample._school([0])
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await get_tree().process_frame
	for part in sample.get_children():
		if part is MeshInstance3D and part.material_override==sample.backdrop: part.show()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await get_tree().process_frame
	for part in sample.get_children(): part.show()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	door.tank_ready = true
	view.queue_free()


func _new_room_art() -> ART:
	return HOME_ART.new()

func spawn_position() -> Vector3:
	return Vector3(0,.04,3.5)

func bounds() -> Vector2:
	# All home floors end at z = 5. Keep the player inside that edge, within exit range.
	return Vector2(30,4.8)

func _near_exit() -> bool:
	return absf(player.position.x)<1.25 and player.position.z>=4.0

const DOCK := preload("res://game/home/workshop_dock.gd")
const OUTFITS := "res://game/wearables/wardrobe.gd"
const STARTER := {"wardrobe":1,"aquarium":1,"sofa":1,"chair":2,"table":1,"bed":1,"lamp":1,"plant":1,"books":1,"rug":1}
const PAPER_CATALOG := preload("res://game/network/browser/wallpaper_catalog.json")
const WALLS := PAPER_CATALOG.data
var _dock: DOCK
var _voice_clearance := 0.0
var _voice_check_in := 0.0
var _tab := "Furniture"
var _paper := ""
var _seen_walls: Array = []
var _workshop: Dictionary = {}
var _hidden_labels: Array[Label] = []
var _choice := -1


func _snapshot() -> Dictionary:
	var p := super._snapshot()
	var account := _account()
	if not _visiting() and account!=null and account.has_method("room_workshop"):
		p.roomWorkshop = account.room_workshop()
	elif account==null and not _visiting() and p.get("roomWorkshop",{}).get("kit",false):
		if not p.furniture.any(func(item): return item.kind=="aquarium"):
			_add_stock(p.furniture,"aquarium",1)
	return p


func guest_walls(patterns: Array) -> void:
	if _visiting() and patterns != _seen_walls:
		_seen_walls = patterns.duplicate()
		(art as HOME_ART).finish_walls(patterns)


func interaction_prompt() -> String:
	var prompt := super.interaction_prompt()
	if is_modal_open() or not is_instance_valid(player) or player.position.y>1.3: return prompt
	if prompt in ["","Decorate your home","Sit down","Lie down"] and _at_tank(): return "View reef aquarium"
	if _visiting(): return prompt
	if prompt not in ["","Decorate your home","Sit down","Lie down"]: return prompt
	var room := floori((player.position.x+6.)/12.)
	for row: Dictionary in _snapshot().get("furniture",[]):
		if row.get("kind")!="wardrobe" or not row.has("x") or int(row.get("room",-1))!=room: continue
		if Vector2(player.position.x-room*12.,player.position.z).distance_to(Vector2(row.x,row.z))<=2.35:
			return "Change clothes"
	return prompt


func _interact_room_specific(prompt: String) -> bool:
	if prompt=="View reef aquarium" and _at_tank():
		_tank_panel=TANK_PANEL.new()
		hud.add_child(_tank_panel)
		var limits: Dictionary={} if _visiting() else TANK_PANEL.BOOK.for_owner(_snapshot(),_account())
		_tank_panel.open(self,(art as HOME_ART).aquarium.layout,limits)
		host.set_zone_modal(true)
		return true
	if prompt!="Change clothes" or _visiting() or interaction_prompt()!=prompt: return false
	if ResourceLoader.exists(OUTFITS):
		var bridge = load(OUTFITS)
		bridge.open(self)
	else:
		feedback("Outfit changing is not installed in this preview.")
	return true


func _at_tank() -> bool:
	var tank: Node3D=(art as HOME_ART).aquarium
	if not is_instance_valid(tank): return false
	var at:=tank.to_local(player.global_position)
	return absf(at.x)<2.5 and at.z>.5 and at.z<3.0 and absf(at.y)<1.8

func is_modal_open() -> bool:
	return is_instance_valid(_tank_panel) or super.is_modal_open()

func controller_panel() -> Control:
	return _tank_panel if is_instance_valid(_tank_panel) else super.controller_panel()

func close_modal() -> void:
	if not is_instance_valid(_tank_panel):
		super.close_modal()
		return
	_tank_panel.hide()
	_tank_panel.queue_free()
	_tank_panel=null
	host.set_zone_modal(false)

func refresh_guest_decor() -> void:
	super.refresh_guest_decor()
	if not _visiting() or not is_instance_valid(_tank_panel): return
	if not _at_tank(): close_modal()
	else: _tank_panel.accept_layout((art as HOME_ART).aquarium.layout)

func save_aquarium(layout: Dictionary) -> void:
	if _visiting() or not is_instance_valid(_tank_panel): return
	var profile:=_snapshot()
	var account:=_account()
	if not _at_tank() or not TANK_PANEL.BOOK.valid(layout,TANK_PANEL.BOOK.for_owner(profile,account)):
		_tank_panel.failed("Check your collection and try again.")
		return
	if account!=null:
		for row: Dictionary in profile.furniture:
			if row.kind=="aquarium" and row.has("id"):
				if account.furniture_command("aquarium",{"id":row.id,"expectedRevision":int(row.revision),"layout":layout}): return
		_tank_panel.failed("Reconnect to save your aquarium.")
		return
	if OS.has_feature("web"):
		_tank_panel.failed("Sign in to save your aquarium.")
		return
	profile.homeAquarium=layout
	if not _commit(profile,"Aquarium saved."):
		_tank_panel.failed("Could not save your aquarium.")
		return
	(art as HOME_ART).aquarium.arrange(layout)
	_tank_panel.accept_layout(layout,"Aquarium saved.")

func _home_menu(reset := true) -> void:
	if _visiting(): return
	super._home_menu(reset)
	_room_window.visible = _tab=="Home"
	heading.text = "Home & garden"
	body.text = "Care for pets, manage your door and improve your yard."
	_room_scroll.custom_minimum_size.x = minf(510., get_viewport().get_visible_rect().size.x-64.)


func _on_furniture_result(ok: bool, message: String) -> void:
	if ok:
		(art as HOME_ART).finish_walls(_snapshot().get("roomWorkshop",{}).get("walls",[]))
	super._on_furniture_result(ok,message)
	if is_instance_valid(_tank_panel):
		var tank: Node3D=(art as HOME_ART).aquarium
		if ok and is_instance_valid(tank): _tank_panel.accept_layout(tank.layout,message)
		else: _tank_panel.failed(message)


func feedback(message: String) -> void:
	super.feedback(message)
	if is_instance_valid(_dock) and _tab!="Home": _dock.hint.text = message


func _workshop_action(operation: String) -> void:
	if _visiting() or not _editing_furniture(): return
	if operation not in ["unpack","paperApply"]: return
	if operation=="paperApply" and _paper not in _workshop.owned: return
	if operation=="unpack": _editor_key="packed:wardrobe"
	if _account()!=null:
		_send_furniture(operation,{} if operation=="unpack" else {"room":_edit_room,"paper":_paper})
		return
	var p := _snapshot()
	var state := _workshop.duplicate(true)
	match operation:
		"unpack":
			if state.kit: return
			for kind: String in STARTER: _add_stock(p.furniture,kind,STARTER[kind])
			state.kit = true
		"paperApply":
			state.walls[_edit_room] = _paper
	p.roomWorkshop = state
	if _commit(p,"Saved."):
		_home_menu(false)


func _select_paper(key: String) -> void:
	_paper = key
	var preview: Array = _workshop.walls.duplicate()
	preview[_edit_room] = key
	(art as HOME_ART).finish_walls(preview)
	var owned: bool = key in _workshop.owned
	var current: bool = _workshop.walls[_edit_room]==key
	_dock.highlight(WALLS.keys().find(key))
	_edit_hint.text = "Already on these walls." if current else "Yours to reuse in any room." if owned else "Preview only. Buy at the General Store."
	_edit_apply.text = "On walls" if current else "Apply" if owned else "Not owned"
	_edit_apply.disabled = current or not owned


func _tab_changed(which: String) -> void:
	if _tab == which: return
	_tab = which
	_edit_pointer = -1
	_home_menu(false)


func _cycle(direction: int) -> void:
	if _tab=="Wallpaper":
		_select_paper(WALLS.keys()[posmod(WALLS.keys().find(_paper)+direction,WALLS.size())])
	elif _tab=="Furniture" and not _edit_indices.is_empty():
		_choose_furniture(posmod(_choice+direction,_edit_indices.size()))


func _rotate() -> void:
	if _tab!="Furniture" or _choice<0: return
	_edit_turn = posmod(_edit_turn + 1, 4)
	_edit_at = HOUSING_PLACEMENT.snap_inside(_edit_at,_edit_piece().kind,_edit_turn)
	_refresh_furniture_preview()


func _build_furniture_editor(p: Dictionary) -> void:
	if is_instance_valid(_dock):
		_dock.hide()
		_dock.queue_free()
	_dock = DOCK.new()
	hud.add_child(_dock)
	_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	balance.hide()
	notice.hide()
	var old_key := _editor_key
	var old_at := _edit_at
	var old_turn := _edit_turn
	_workshop = {"kit":false,"owned":["linen"],"walls":["linen","linen","linen"]}
	_workshop.merge(p.get("roomWorkshop",{}),true)
	_edit_pieces = p.get("furniture",[])
	_edit_rooms = HOUSING_PLACEMENT.room_count(p)
	_edit_room = clampi(floori((art.to_local(player.global_position).x + 6.) / 12.), 0, _edit_rooms - 1)
	_edit_indices.clear()
	_choice = -1
	_edit_hint = _dock.hint
	(art as HOME_ART).selection("")
	(art as HOME_ART).finish_walls(_workshop.walls)
	_dock.title.text = "  Room %d / %d  " % [_edit_room+1,_edit_rooms]
	for which: String in ["Furniture","Wallpaper","Home"]:
		var tab_button := _editor_button(_dock.bar,which,_tab_changed.bind(which))
		if _tab==which: tab_button.add_theme_color_override("font_color",DOCK.GOLD)
	_editor_button(_dock.bar,"Done",close_modal)
	var controls := _dock.camera_controls
	_editor_button(controls,"View <",func(): _decorator.turn(PI*.25))
	_editor_button(controls,"View >",func(): _decorator.turn(-PI*.25))
	_editor_button(controls,"+",func(): _decorator.zoom_by(.88))
	_editor_button(controls,"-",func(): _decorator.zoom_by(1./.88))
	controls.visible = _tab!="Home"
	_dock.stage.visible = _tab!="Home"
	if _tab=="Home": return
	_editor_button(_dock.tools,"<",_cycle.bind(-1))
	_editor_button(_dock.tools,">",_cycle.bind(1))
	if _tab=="Wallpaper":
		for key: String in WALLS:
			var data: Array = WALLS[key]
			var detail := "On walls" if _workshop.walls[_edit_room]==key else "Owned" if key in _workshop.owned else "At the store"
			_dock.add_card(key,data[0],detail,_select_paper.bind(key))
		_edit_apply = _editor_button(_dock.tools,"Apply",_workshop_action.bind("paperApply"))
		_select_paper(_paper if _paper in WALLS else _workshop.walls[_edit_room])
		return
	if not _workshop.kit:
		_editor_button(_dock.tools,"Unpack free set",_workshop_action.bind("unpack"))
		for kind: String in STARTER:
			if _edit_pieces.is_empty(): _dock.add_card(kind,DATA.data.furnitureCatalog[kind].name,"Welcome gift",_workshop_action.bind("unpack"))
	var kept := -1
	for i in _edit_pieces.size():
		var piece: Dictionary = _edit_pieces[i]
		var kind := str(piece.get("kind", ""))
		var spec: Dictionary = DATA.data.furnitureCatalog.get(kind, {})
		if spec.is_empty() or (piece.has("x") and int(piece.get("room", -1)) != _edit_room): continue
		if _furniture_key(piece) == old_key: kept = _edit_indices.size()
		_dock.add_card(kind,spec.name,"In room" if piece.has("x") else "%d in storage" % int(piece.get("quantity",1)),_choose_furniture.bind(_edit_indices.size()))
		_edit_indices.append(i)
	if _edit_indices.is_empty():
		_editor_key = ""
		_edit_hint.text = "Unpack a wardrobe, reef aquarium and nine more pieces." if not _workshop.kit else "Visit the General Store for furniture."
		return
	_edit_surfaces = OptionButton.new()
	_edit_surfaces.name = "FurnitureSurface"
	_edit_surfaces.fit_to_longest_item = false
	_edit_surfaces.get_popup().add_theme_constant_override("v_separation", 18)
	_edit_surfaces.custom_minimum_size = Vector2(146,44)
	_dock.tools.add_child(_edit_surfaces)
	_editor_button(_dock.tools,"Rotate",_rotate)
	_edit_pack = _editor_button(_dock.tools, "Put away", func(): _pack_furniture(_edit_indices[_choice]))
	_edit_apply = _editor_button(_dock.tools, "Place", _apply_furniture_edit)
	_edit_apply.name = "ConfirmFurniturePlacement"
	_edit_apply.add_theme_color_override("font_color",DOCK.GOLD)
	_edit_surfaces.item_selected.connect(_choose_surface)
	_choose_furniture(maxi(0,kept),kept>=0 and old_at!=Vector2.ZERO,old_at,old_turn)


func _choose_surface(option: int) -> void:
	_edit_surfaces.select(option)
	var support := _edit_support()
	if not support.is_empty():
		var base: Dictionary = _edit_pieces[support.index]
		var surface: Dictionary = support.surface
		var turn := int(base.rotation)
		var at := Vector2(float(surface.x), float(surface.z)).rotated(-turn * PI / 2.0)
		_edit_turn = turn
		_edit_at = HOUSING_PLACEMENT.snap_inside(Vector2(float(base.x),float(base.z))+at,_edit_piece().kind,turn)
	_refresh_furniture_preview()


func _editor_button(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(44, 44)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _furniture_key(piece: Dictionary) -> String:
	return "placed:" + str(piece.id) if piece.has("x") else "packed:" + str(piece.kind)


func _edit_piece() -> Dictionary:
	if _choice < 0: return {}
	return _edit_pieces[_edit_indices[_choice]]


func _choose_furniture(option: int, preserve := false, at := Vector2.ZERO, turns := 0) -> void:
	_choice = option
	_dock.highlight(_choice)
	var piece := _edit_piece()
	_editor_key = _furniture_key(piece)
	var moving := piece.has("x")
	_edit_turn = int(piece.get("rotation",0)) if moving or not preserve else turns
	_edit_at = Vector2(float(piece.x),float(piece.z)) if moving else (at if preserve else Vector2(1.75,-1.75))
	_edit_surfaces.clear()
	_edit_surfaces.add_item("On the floor")
	_edit_supports = [{}]
	if DATA.data.furnitureCatalog[piece.kind].get("surfacePlaceable",false):
		for i in range(_edit_pieces.size()):
			var base: Dictionary = _edit_pieces[i]
			if not base.has("x") or not base.has("id") or base.get("supportId") != null or base.get("id") == piece.get("id", "") or int(base.room) != _edit_room: continue
			for surface: Dictionary in DATA.data.furnitureSurfaces.get(base.kind,[]):
				_edit_supports.append({"index":i,"surface":surface})
				_edit_surfaces.add_item("%s / %s" % [DATA.data.furnitureCatalog[base.kind].name,surface.label])
				if moving and piece.get("supportId") == base.id and piece.get("surfaceId") == surface.id:
					_edit_surfaces.select(_edit_supports.size()-1)
	_edit_surfaces.visible = _edit_supports.size() > 1
	_edit_pack.visible = moving
	_edit_apply.text = "Save move" if moving else "Place"
	if not moving and not str(_edit_candidate(_edit_at).error).is_empty():
		# Prefer the last working spot, then a nearby clear square. Do not save until confirmed.
		var offsets := [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1)]
		var found := false
		for step in range(1, 21):
			for delta: Vector2 in offsets:
				var next := HOUSING_PLACEMENT.snap_inside(_edit_at + delta * step * .25,piece.kind,_edit_turn)
				if str(_edit_candidate(next).error).is_empty():
					_edit_at = next
					found = true
					break
			if found: break
	_refresh_furniture_preview()


func _edit_support() -> Dictionary:
	return _edit_supports[_edit_surfaces.selected] if is_instance_valid(_edit_surfaces) and _edit_surfaces.selected >= 0 else {}


func _edit_candidate(at: Vector2) -> Dictionary:
	var piece := _edit_piece()
	var moving := piece.has("x")
	var item := {"kind":piece.kind,"room":_edit_room,"x":at.x,"z":at.y,"rotation":_edit_turn}
	var others: Array = _edit_pieces
	if moving:
		others = _edit_pieces.filter(func(other: Dictionary): return other.get("id") != piece.id)
		for other: Dictionary in others:
			if other.get("supportId") == piece.id:
				return {"item":item,"error":"Move or pack the decorations on this furniture first."}
	var support := _edit_support()
	var base: Dictionary = {} if support.is_empty() else _edit_pieces[int(support.index)]
	var surface: Dictionary = support.get("surface",{})
	if not base.is_empty():
		item.supportId = base.id
		item.surfaceId = surface.id
		item.y = float(surface.y)
	var err := HOUSING_PLACEMENT.placement_error(item,others,_edit_rooms,art.to_local(player.global_position),_placement_player_radius(),base,surface,_account()!=null)
	return {"item":item,"error":err}


func _refresh_furniture_preview() -> void:
	if not is_instance_valid(_edit_apply) or _edit_piece().is_empty(): return
	var result := _edit_candidate(_edit_at)
	var ready: bool = str(result.error).is_empty()
	_edit_apply.disabled = not ready
	_edit_hint.text = "%s  /  Drag to move. Tap Place to save." % DATA.data.furnitureCatalog[_edit_piece().kind].name if ready else str(result.error)
	if ready and _edit_piece().has("x"): _edit_hint.text = "Drag to move. Tap another piece to select it."
	if ready and _edit_piece().kind=="wardrobe": _edit_hint.text = "Place the wardrobe, then walk up to change clothes."
	if ready and _edit_piece().kind=="aquarium": _edit_hint.text="Face the arrow into the room. Walk up to decorate your reef."
	_edit_hint.add_theme_color_override("font_color",Color("fffaf0") if ready else Color("ffb6a2"))
	(art as HOME_ART).selection(str(_edit_piece().get("id","")))
	art.show_placement_ghost(result.item,ready)


func _apply_furniture_edit() -> void:
	var piece := _edit_piece()
	if piece.is_empty() or _visiting(): return
	var result := _edit_candidate(_edit_at)
	if not str(result.error).is_empty():
		feedback(result.error)
		return
	var index := _edit_indices[_choice]
	if not piece.has("x"):
		_place_furniture(index,_edit_room,_edit_at.x,_edit_at.y,_edit_turn,_edit_support())
		return
	var item: Dictionary = result.item
	var account := _account()
	if account != null:
		item.erase("y")
		item.id = str(piece.id)
		item.expectedRevision = int(piece.get("revision",0))
		_send_furniture("move",item)
		return
	var p := _snapshot()
	if index >= p.furniture.size() or p.furniture[index].get("id") != piece.id: return
	item.id = piece.id
	item.revision = int(piece.get("revision",0))+1
	p.furniture[index] = item
	if _commit(p,"Furniture position saved."):
		art.redraw_decor(p)
		_home_menu(false)


func _setup_home_editor(profile: Dictionary) -> void:
	if not is_instance_valid(_decorator):
		_decorator = EDIT_CAMERA.new()
		art.add_child(_decorator)
		_decorator.view_changed.connect((art as HOME_ART).cutaway)
	for child in hud.get_children():
		if child is Label and child.visible and child!=balance and child!=notice:
			child.hide()
			_hidden_labels.append(child)
	_decorator.start(get_viewport())
	_build_furniture_editor(profile)
	_layout_room_panel()


func _close_home_editor() -> void:
	_editor_key = ""
	_edit_pointer = -1
	_edit_orbit = false
	(art as HOME_ART).selection("")
	(art as HOME_ART).cutaway(-1,0.0)
	(art as HOME_ART).finish_walls(_snapshot().get("roomWorkshop",{}).get("walls",[]))
	_room_window.show()
	for label in _hidden_labels:
		if is_instance_valid(label): label.show()
	_hidden_labels.clear()
	balance.visible = not has_meta("connected_room")
	notice.show()
	_choice = -1
	_tab = "Furniture"
	_paper = ""
	if is_instance_valid(_dock):
		_dock.hide()
		_dock.queue_free()
		_dock = null
	if is_instance_valid(_decorator):
		_decorator.stop()
		_decorator.yaw = -.32
		_decorator.zoom = 1.0


func _layout_home_editor(viewport_size: Vector2) -> void:
	if not is_instance_valid(_decorator) or not is_instance_valid(_dock): return
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edit_pointer = -1
	_voice_clearance = DOCK.voice_clearance(viewport_size)
	_voice_check_in = .18
	_decorator.frame_room(_edit_room,viewport_size,_dock.layout(viewport_size,_voice_clearance))


func _process(delta: float) -> void:
	super._process(delta)
	if not OS.has_feature("web") or not _editing_furniture() or not is_instance_valid(_dock): return
	# The voice panel can grow on join, feedback, or roster changes without a
	# viewport resize. Reframe only on an actual change and not during a drag.
	_voice_check_in -= delta
	if _voice_check_in > 0.0 or _edit_pointer != -1: return
	_voice_check_in = .18
	var view := get_viewport().get_visible_rect().size
	var next := DOCK.voice_clearance(view)
	if next == _voice_clearance: return
	_voice_clearance = next
	_decorator.frame_room(_edit_room,view,_dock.layout(view,_voice_clearance))


func _command(key: int) -> bool:
	if key==JOY_BUTTON_B:
		close_modal()
		return true
	if key==JOY_BUTTON_Y:
		_tab_changed("Wallpaper" if _tab=="Furniture" else "Furniture")
		return true
	if _tab=="Home": return false
	match key:
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			_cycle(-1 if key==JOY_BUTTON_LEFT_SHOULDER else 1)
		JOY_BUTTON_X: _rotate()
		JOY_BUTTON_A:
			if _tab=="Furniture" and not _workshop.kit:
				_workshop_action("unpack")
			elif is_instance_valid(_edit_apply) and not _edit_apply.disabled: _edit_apply.pressed.emit()
		JOY_BUTTON_LEFT_STICK:
			if _tab=="Furniture" and _edit_piece().has("x"): _edit_pack.pressed.emit()
		JOY_BUTTON_RIGHT_STICK:
			if _tab=="Furniture" and _choice>=0 and _edit_supports.size()>1:
				_choose_surface(posmod(_edit_surfaces.selected+1,_edit_supports.size()))
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if _tab=="Wallpaper":
				_cycle(-1 if key in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT] else 1)
			elif _choice>=0:
				var direction := Vector2.RIGHT
				if key==JOY_BUTTON_DPAD_UP: direction = Vector2.UP
				if key==JOY_BUTTON_DPAD_DOWN: direction = Vector2.DOWN
				if key==JOY_BUTTON_DPAD_LEFT: direction = Vector2.LEFT
				direction = direction.rotated(-_decorator.yaw).round()
				_edit_at = HOUSING_PLACEMENT.snap_inside(_edit_at+direction*.25,_edit_piece().kind,_edit_turn)
				_refresh_furniture_preview()
		_: return false
	return true


func _input(event: InputEvent) -> void:
	if not _editing_furniture(): return
	if event is InputEventJoypadButton and event.pressed and _command(event.button_index):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and _tab!="Home":
		var keys := {KEY_LEFT:JOY_BUTTON_DPAD_LEFT,KEY_RIGHT:JOY_BUTTON_DPAD_RIGHT,KEY_UP:JOY_BUTTON_DPAD_UP,KEY_DOWN:JOY_BUTTON_DPAD_DOWN,KEY_R:JOY_BUTTON_X,KEY_ENTER:JOY_BUTTON_A,KEY_BRACKETLEFT:JOY_BUTTON_LEFT_SHOULDER,KEY_BRACKETRIGHT:JOY_BUTTON_RIGHT_SHOULDER}
		if keys.has(event.keycode) and (not event.echo or event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]):
			if _command(keys[event.keycode]):
				get_viewport().set_input_as_handled()
				return
	# Finish a drag even if the pointer travels over the dock.
	if _edit_pointer == -1: return
	if event is InputEventScreenDrag and event.index == _edit_pointer:
		_drag_in_room(event.position, event.relative)
	elif event is InputEventScreenTouch and event.index == _edit_pointer:
		if not event.pressed or event.canceled: _edit_pointer = -1
	elif event is InputEventMouseMotion and _edit_pointer == -2 and event.device != -1:
		_drag_in_room(event.position, event.relative)
	elif event is InputEventMouseButton and _edit_pointer == -2 and event.device != -1 and event.button_index == _edit_mouse_button:
		if not event.pressed: _edit_pointer = -1
	else: return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _editing_furniture() or _edit_pointer != -1 or _tab=="Home": return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_modal()
	elif event is InputEventScreenTouch and event.pressed and not event.canceled:
		if not _start_room_drag(event.position,event.index,_edit_orbit): return
	elif event is InputEventMouseButton and event.pressed and event.device != -1:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _dock.over_bar(event.position): return
			_decorator.zoom_by(.90 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/.90)
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			_edit_mouse_button = event.button_index
			if not _start_room_drag(event.position,-2,_edit_orbit or event.button_index == MOUSE_BUTTON_RIGHT): return
		else: return
	else: return
	get_viewport().set_input_as_handled()


func _editing_furniture() -> bool:
	return active_panel == "home" and is_modal_open() and is_instance_valid(_decorator) and not _visiting()


func _start_room_drag(at: Vector2, finger: int, orbit: bool) -> bool:
	if _dock.over_bar(at): return false
	orbit = orbit or _tab=="Wallpaper" or _choice<0
	var hit := ""
	var preview_hit := false
	if not orbit and not _edit_piece().is_empty():
		# A press on a placed object picks it up. A press on empty space moves
		# the current preview. Neither action writes to the save.
		var item := _edit_piece()
		hit = _decorator.pick_item(at,_edit_pieces,str(item.get("id","")))
		var preview: Dictionary = _edit_candidate(_edit_at).item
		preview_hit = is_finite(_decorator.hit_distance(at,preview))
		if not hit.is_empty() and not preview_hit:
			for option in range(_edit_indices.size()):
				if _edit_pieces[_edit_indices[option]].get("id") == hit:
					_choose_furniture(option)
					break
	_drag_orbit = orbit
	_edit_pointer = finger
	_drag_offset = Vector2.ZERO
	_drag_height = 0.0
	if not orbit and not _edit_piece().is_empty():
		if preview_hit or not hit.is_empty():
			_drag_height = HOUSING_PLACEMENT.height(str(_edit_piece().kind))
			var point := _decorator.point_at(at,float(_edit_support().get("surface",{}).get("y",0.0)) + _drag_height)
			if point.is_finite(): _drag_offset = _edit_at - Vector2(point.x,point.z)
		else:
			_drag_in_room(at,Vector2.ZERO)
	return true


func _drag_in_room(at: Vector2, motion: Vector2) -> void:
	if _drag_orbit:
		_decorator.turn(-motion.x * .009)
		return
	if _edit_piece().is_empty() or _dock.over_bar(at): return
	var selected_surface := _surface_under_pointer(at)
	var surface: Dictionary = _edit_supports[selected_surface].get("surface",{})
	var projected := _decorator.point_at(at,float(surface.get("y",0.0)) + _drag_height)
	if not projected.is_finite(): return
	var next := HOUSING_PLACEMENT.snap_inside(Vector2(projected.x,projected.z)+_drag_offset,_edit_piece().kind,_edit_turn)
	if next != _edit_at or selected_surface != _edit_surfaces.selected:
		_edit_surfaces.select(selected_surface)
		_edit_at = next
		_refresh_furniture_preview()


func _surface_under_pointer(at: Vector2) -> int:
	# Only server-supported surfaces are offered. Prefer the upper surface
	# if shelves overlap on screen; the chooser can select a lower shelf.
	var hit := 0
	var highest := -1.0
	for option in range(1,_edit_supports.size()):
		var support := _edit_supports[option]
		var row: Dictionary = _edit_pieces[int(support.index)]
		var surface: Dictionary = support.surface
		var height := float(surface.y)
		if height < highest: continue
		var point := _decorator.point_at(at,height + _drag_height)
		if not point.is_finite(): continue
		var offset := Vector2(point.x-float(row.x),point.z-float(row.z)).rotated(int(row.rotation)*PI/2.0)
		var size := Vector2(float(surface.width),float(surface.depth))
		var centered := Vector2(float(surface.x),float(surface.z))-size*.5
		if Rect2(centered,size).grow(.045).has_point(offset):
			hit = option
			highest = height
	return hit


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_edit_pointer = -1

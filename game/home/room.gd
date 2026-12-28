extends "res://game/interiors/room.gd"

const HOME_ART := preload("res://game/home/room_art.gd")
const TANK_PANEL:=preload("res://game/home/aquarium_panel.gd")
var _tank_panel: TANK_PANEL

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

const OUTFITS := "res://game/wearables/wardrobe.gd"
var _seen_walls: Array = []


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
	if active_panel=="opening_editor": _editor_request += 1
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

# Keep editor dependencies off the entry path, even for owners. Hold each
# script until the next one takes its references so Godot won't load it twice.
const EDITOR_PARTS := [
	"res://game/home/workshop_dock.gd",
	"res://game/interiors/home_decorator_camera.gd",
	"res://game/home/furniture_editor.gd"
]
var _editor: Node
var _editor_request := 0


func _home_menu(reset := true) -> void:
	if _visiting() or active_panel=="opening_editor": return
	if not _editor:
		_editor_request += 1
		var request := _editor_request
		var parts: Array[Script] = []
		if OS.has_feature("web"):
			_open_panel("opening_editor","Decorate your home","Getting your tools ready…")
		for path: String in EDITOR_PARTS:
			var part := load(path) as Script
			if not part or not part.can_instantiate():
				if active_panel=="opening_editor": close_modal()
				feedback("Could not open the decorating tools. Please try again.")
				return
			parts.append(part)
			if OS.has_feature("web"):
				await get_tree().process_frame
				if request!=_editor_request or active_panel!="opening_editor" or _visiting(): return
		_editor = parts.back().new()
		add_child(_editor)
	super._home_menu(reset)
	_room_window.visible = _editor._tab=="Home"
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
	if _editor: _editor.feedback(message)


func _setup_home_editor(profile: Dictionary) -> void:
	_editor.open(profile)


func _layout_home_editor(viewport_size: Vector2) -> void:
	if _editor: _editor.layout(viewport_size)


func _close_home_editor() -> void:
	if _editor: _editor.close()

extends SceneTree

const PROFILE := preload("res://game/progression/profile.gd")
const TOWN := preload("res://game/town_layout.gd")
const PLACEMENT := preload("res://game/interiors/housing_placement.gd")

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		quit(1)
	return ok

func mouse(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = at
	root.push_input(ev,true)

func drag_mouse(from: Vector2, to: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	mouse(button,true,from)
	var ev := InputEventMouseMotion.new()
	ev.position = to
	ev.relative = to - from
	root.push_input(ev,true)
	mouse(button,false,to)

func drag_touch(from: Vector2, to: Vector2) -> void:
	var down := InputEventScreenTouch.new()
	down.index = 1
	down.position = from
	down.pressed = true
	root.push_input(down,true)
	var move := InputEventScreenDrag.new()
	move.index = 1
	move.position = to
	move.relative = to - from
	root.push_input(move,true)
	var up := InputEventScreenTouch.new()
	up.index = 1
	up.position = to
	root.push_input(up,true)

func projected(room: Node3D, x: float, z: float, height := 0.0) -> Vector2:
	return room._editor._decorator.camera.unproject_position(room.art.to_global(Vector3(x,height,z)))

func step_frame() -> void:
	await process_frame
	await process_frame
	await process_frame

func run() -> void:
	# The same near-wall spots are checked by the Node furniture test.
	var lamp := {"kind":"lamp","room":0,"x":4.5,"z":-2.5,"rotation":0}
	var sofa := {"kind":"sofa","room":0,"x":0.0,"z":-3.5,"rotation":0}
	for item in [lamp,sofa]:
		if not expect(PLACEMENT.placement_error(item,[],1,Vector3.INF,.32).is_empty(),"local position should fit"): return
		if not expect(PLACEMENT.placement_error(item,[],1,Vector3.INF,.32,{},{},true).is_empty(),"near-wall position rejected"): return
	lamp.x=5.70
	sofa.z=-4.30
	for item in [lamp,sofa]:
		if not expect(PLACEMENT.placement_error(item,[],1,Vector3.INF,.32,{},{},true).is_empty(),"legal online position rejected"): return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	root.size = Vector2i(1366,768)
	var profile := PROFILE.new("")
	set_meta("willowbrook_profile",profile)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var next: Dictionary = profile.snapshot()
	next.stars = 12
	next.home = {"plot":0,"variant":"starter"}
	next.furniture = [{"kind":"chair","quantity":3},{"kind":"books","quantity":2},{"kind":"table","id":"fixture-table","room":0,"x":2.0,"z":1.75,"rotation":0}]
	if not expect(profile.commit(next),"Fixture rejected"): return
	var town := current_scene
	town.player.position = TOWN.HOME_DOORS[0] + Vector3(0,.04,1.3)
	town._interact()
	await scene_changed
	var map := current_scene
	var room: Node3D = map.room
	if not expect(room._editor==null,"Decorating tools created during entry"): return
	for path in room.EDITOR_PARTS:
		if not expect(not ResourceLoader.has_cached(path),"Editor loaded on entry: "+path): return
	room._home_menu()
	var editor: Node = room._editor
	if not expect(is_instance_valid(editor),"Owner could not start decorating"): return
	await step_frame()
	if not expect(editor._decorator.camera.is_current() and map.zone_modal,"editor camera and modal did not open"): return
	# Emulate the logical inset measured from a browser voice panel.
	var view := root.get_visible_rect().size
	var unobstructed: Rect2 = editor._dock.layout(view)
	var with_voice: Rect2 = editor._dock.layout(view,104.0)
	await step_frame()
	var toolbar: Rect2 = editor._dock.top.get_global_rect()
	if not expect(toolbar.position.y>=104.0 and with_voice.position.y>=toolbar.end.y and is_equal_approx(with_voice.end.y,unobstructed.end.y),"voice clearance should move the toolbar without shifting the bottom controls"): return
	if not expect(editor._dock.over_bar(toolbar.get_center()),"moved toolbar lost its input exclusion"): return
	room._layout_home_editor(view)
	await step_frame()
	var floor_point := projected(room,-2.0,-1.0)
	var point: Vector3 = editor._decorator.point_at(floor_point,0.0)
	if not expect(point.distance_to(Vector3(-2.0,0,-1.0)) < .02,"projection did not round trip: %s" % str(point)): return
	var from := projected(room,editor._edit_at.x,editor._edit_at.y,1.15)
	var to := from + (projected(room,-2.0,-1.0) - projected(room,editor._edit_at.x,editor._edit_at.y))
	drag_mouse(from,to)
	if not expect(editor._edit_at.is_equal_approx(Vector2(-2,-1)),"mouse failed to drag packed preview: %s" % str(editor._edit_at)): return
	if not expect(profile.snapshot().furniture.size()==3,"drag wrote before confirmation"): return
	var confirm_at: Vector2 = editor._edit_apply.get_global_rect().get_center()
	mouse(MOUSE_BUTTON_LEFT,true,confirm_at)
	mouse(MOUSE_BUTTON_LEFT,false,confirm_at)
	await step_frame()
	if not expect(room.art.decor.get_child_count()==2 and not editor._edit_at.is_equal_approx(Vector2(-2,-1)) and not editor._edit_apply.disabled,"second placement did not get a clear preview"): return
	root.size=Vector2i(820,1180)
	await step_frame()
	if not expect(editor._dock.stage.get_global_rect().position.y > 0.0 and editor._dock.stage.get_global_rect().end.y <= root.get_visible_rect().end.y + 1.0,"portrait control dock overflowed"): return
	var touch_at := projected(room,2,-1)
	drag_touch(touch_at,projected(room,2.5,-1.5))
	if not expect(editor._edit_at.is_equal_approx(Vector2(2.5,-1.5)),"touch failed to drag packed preview: %s" % str(editor._edit_at)): return
	editor._edit_apply.pressed.emit()
	await step_frame()
	if not expect(room.art.decor.get_child_count()==3,"second confirmed placement not saved"): return
	var placed_at := projected(room,-2,-1,1.15)
	drag_touch(placed_at,placed_at + (projected(room,-2.5,-2.5) - projected(room,-2,-1)))
	if not expect(editor._edit_piece().has("id") and editor._edit_at.is_equal_approx(Vector2(-2.5,-2.5)),"world picking or dragging placed chair failed: %s" % str(editor._edit_at)): return
	editor._edit_apply.pressed.emit()
	await step_frame()
	var moved: Array = profile.snapshot().furniture.filter(func(item: Dictionary): return item.get("x") == -2.5 and item.get("z") == -2.5)
	if not expect(moved.size()==1,"placed chair move did not persist"): return
	var books := -1
	for option in range(editor._edit_indices.size()):
		if editor._edit_pieces[editor._edit_indices[option]].get("kind") == "books":
			books = option
			break
	if not expect(books >= 0,"packed books missing"): return
	editor._choose_furniture(books)
	var origin := projected(room,editor._edit_at.x,editor._edit_at.y,.27625)
	drag_touch(origin,projected(room,2.0,1.75,.698906+.27625))
	if not expect(not editor._edit_apply.disabled and editor._edit_support().get("surface",{}).get("id") == "top","touch did not snap books onto the table: %s" % editor._edit_hint.text): return
	editor._edit_apply.pressed.emit()
	await step_frame()
	var stacked: Array = profile.snapshot().furniture.filter(func(item: Dictionary): return item.get("supportId") == "fixture-table" and item.get("surfaceId") == "top")
	if not expect(stacked.size() == 1 and float(stacked[0].y) > .69,"stacked books did not persist"): return
	var table_screen := projected(room,2.6,1.75,.698906)
	var table_choice: String = editor._decorator.pick_item(table_screen,editor._edit_pieces)
	if not expect(table_choice == "fixture-table","stack must still allow selection of its support"): return
	var table_option := -1
	for option in range(editor._edit_indices.size()):
		if editor._edit_pieces[editor._edit_indices[option]].get("id") == "fixture-table":
			table_option = option
			break
	if not expect(table_option >= 0,"placed table missing"): return
	editor._choose_furniture(table_option)
	if not expect(editor._edit_apply.disabled,"table with books accepted unsafe move"): return
	var turn_before: float = editor._decorator.yaw
	drag_mouse(projected(room,0,-2),projected(room,0,-2)+Vector2(35,0),MOUSE_BUTTON_RIGHT)
	if not expect(not is_equal_approx(editor._decorator.yaw,turn_before),"camera drag failed"): return
	room.close_modal()
	await step_frame()
	if not expect(not map.zone_modal and map.camera.is_current() and not room.art.placement_ghost.visible,"close did not restore world camera/input or clear preview"): return
	room._home_menu()
	if not expect(editor==room._editor,"Reopening rebuilt the editor"): return
	editor._workshop_action("unpack")
	await step_frame()
	if not expect(editor._edit_piece().kind=="wardrobe" and profile.snapshot().roomWorkshop.kit,"missing welcome wardrobe"): return
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	root.push_input(pad,true)
	if not expect(editor._edit_turn==1,"controller rotate failed"): return
	var edge := PLACEMENT.snap_inside(Vector2(-6,-5),"wardrobe",1)
	if not expect(edge.is_equal_approx(Vector2(-5.45,-4.0)),"rotated flush failed"): return
	editor._edit_at = edge
	editor._apply_furniture_edit()
	await step_frame()
	editor._tab_changed("Wallpaper")
	editor._select_paper("starglow")
	if not expect(profile.snapshot().roomWorkshop.walls[0]=="linen","preview saved without confirmation"): return
	if not expect(editor._edit_apply.disabled and editor._edit_hint.text.contains("General Store"),"Home preview should point to the store"): return
	editor._workshop_action("paperBuy")
	editor._edit_apply.pressed.emit()
	if not expect(profile.snapshot().stars==12 and not "starglow" in profile.snapshot().roomWorkshop.owned,"Home preview unlocked a paid design"): return
	room.close_modal()
	map.player.position = Vector3(0,.04,4.35)
	map._interact()
	if not expect(map.changing,"Couldn't leave home to shop"): return
	await scene_changed
	town = current_scene
	town.player.position = TOWN.BUSINESS_DOORS["store"] + Vector3(0,.04,-1.3)
	town._interact()
	if not expect(town.changing,"Could not enter the General Store"): return
	await scene_changed
	map = current_scene
	var store: Node3D = map.room
	await physics_frame
	await physics_frame
	map.player.position = Vector3(0,.04,-1.55)
	map._interact()
	var browse: Array = store.fields.find_children("*","Button",true,false).filter(func(b):return b.text=="Wallpaper")
	if not expect(browse.size()==1,"No Wallpaper option at the counter"): return
	browse[0].pressed.emit()
	var buy := store.fields.get_node_or_null("Wallpaper_starglow/Buy") as Button
	if not expect(buy!=null and buy.text=="Buy for 8 Stars" and not buy.disabled,"Wallpaper price missing"): return
	buy.pressed.emit()
	store._buy_paper("starglow")
	if not expect(store.fields.get_node("Wallpaper_starglow/Buy").disabled,"Purchased design is not marked owned"): return
	await step_frame()
	if not expect(profile.snapshot().stars==4 and profile.snapshot().roomWorkshop.walls[0]=="linen","Purchase charged twice or auto-applied"): return
	store.close_modal()
	map.player.position = Vector3(0,.04,6.55)
	map._interact()
	if not expect(map.changing,"Could not leave the General Store"): return
	await scene_changed
	town = current_scene
	town.player.position = TOWN.HOME_DOORS[0] + Vector3(0,.04,1.3)
	town._interact()
	if not expect(town.changing,"Could not return home"): return
	await scene_changed
	map = current_scene
	room = map.room
	room._home_menu()
	editor = room._editor
	editor._tab_changed("Wallpaper")
	editor._select_paper("starglow")
	if not expect(not editor._edit_apply.disabled,"Purchased design did not unlock at home"): return
	editor._edit_apply.pressed.emit()
	await step_frame()
	if not expect(profile.snapshot().stars==4 and profile.snapshot().roomWorkshop.walls[0]=="starglow","failed to apply owned paper"): return
	editor._select_paper("petal")
	room.close_modal()
	await step_frame()
	if not expect(room.art.get_node("Layout/Room1/BackWall").material_override.get_shader_parameter("paper")==4,"unsaved preview survived close"): return
	room.player.position = Vector3(-4.0,.04,-4.)
	if not expect(room.interaction_prompt()=="Change clothes","placed wardrobe inactive"): return
	room.player.position = Vector3(0,.04,3.5)
	if not expect(room.interaction_prompt()!="Change clothes","wardrobe available from across the room"): return
	print("PASS: home editor mouse and touch placement, repeat placement, selecting and moving saved item, portrait layout, stacking, orbit, and camera restore.")
	quit(0)
extends CanvasLayer
## Lives alongside the current scene, from the last departure frame through
## the first destination draw. No extra gameplay scene or minimum show time.

const SCREEN := preload("res://game/travel/screen.gd")
const ROOM_NAMES := {"city_hall":"City Hall","bank":"Willowbrook Bank","vet":"Willowbrook Vet","salon":"Salon","store":"General Store","cafe":"Sunny Cafe","library":"Willowbrook Library","arcade":"Willowbrook Arcade","home":"Home","dive_shop":"Dive Shop"}
const ROUTES := {
	"res://game/town.tscn":["town","Willowbrook Town"],
	"res://game/home/neighborhood/neighborhood.tscn":["home","The Neighborhood"],
	"res://game/beach.tscn":["ferry","Willowbrook Island"],
	"res://game/arena.tscn":["paint","Warehouse Yard"],
	"res://game/skatepark/skatepark_preview.tscn":["skate","Skate Park"],
	"res://game/airfield/airfield.tscn":["plane","Airfield"],
	"res://game/mail_dash/dash.tscn":["plane","Air Mail Dash"],
	"res://game/rapids/lodge.tscn":["woods","Wildwater Rapids"],
	"res://game/snowbell/island.tscn":["snowbell","Snowbell Island"],
	"res://game/firefly/woods.tscn":["woods","Firefly Woods"],
	"res://game/firefly/bugs/lobby.tscn":["museum","Bug Museum"],
	"res://game/skyhill/skyhill.tscn":["skyhill","Skyhill Park"],
	"res://game/jetpack/academy.tscn":["academy","Jetpack Academy"],
	"res://game/balloon_climb/climb.tscn":["town","Balloon Climb"],
}
const LAYER := "WillowbrookTravel"
const ACTIVITY_RETURN := &"willowbrook_activity_return"
var _web: JavaScriptObject
var _interior: Resource
var _worker: Thread
var _origin_id := 0


static func destination(tree: SceneTree, path: String) -> Array:
	if path == "res://game/town.tscn" and tree.has_meta("airfield_dash"): return ["plane","Airfield"]
	if path == "res://game/room.tscn":
		var room := str(tree.get_meta("room_destination","library"))
		if ROOM_NAMES.has(room):
			return ["dive" if room=="dive_shop" else room,ROOM_NAMES[room]]
	return ROUTES.get(path,["town","Willowbrook"])


# Decode only when a travel prompt first appears, outside the scene swap.
static func approach(prompt: String) -> void:
	match prompt:
		"Ferry to Island","Ferry to Town": prepare("ferry")
		"Visit the Skate Park": prepare("skate")
		"Enter paintball": prepare("paint")
		"Visit Skyhill Park": prepare("skyhill")
		"To the airfield","Air Mail Dash": prepare("plane")
		"Firefly Woods","Wildwater Rapids": prepare("woods")
		"Enter Bug Museum": prepare("museum")
		"Visit the neighborhood","Drive to the neighborhood","Visit home": prepare("home")
		_:
			if prompt.begins_with("Enter "):
				var id = ROOM_NAMES.find_key(prompt.trim_prefix("Enter "))
				if id!=null: prepare("dive" if id=="dive_shop" else id)


static func prepare(key: String) -> void:
	if not OS.has_feature("web"): return
	var bridge := JavaScriptBridge.get_interface(LAYER)
	if bridge != null: bridge.prepare(key)


static func preview(tree: SceneTree, key: String, title: String) -> CanvasLayer:
	var previous := tree.root.get_node_or_null(LAYER)
	if previous: previous.dismiss()
	var cover := new()
	cover.name = LAYER
	cover.layer = 120
	tree.root.add_child(cover)
	if OS.has_feature("web"):
		cover._web = JavaScriptBridge.get_interface(LAYER)
	if cover._web != null:
		cover._web.begin(key,title)
	elif DisplayServer.get_name()!="headless":
		var screen := SCREEN.new()
		cover.add_child(screen)
		screen.setup(key,title)
	return cover


static func change(tree: SceneTree, path: String, interior := "") -> Error:
	# Capture before the old scene leaves the tree, but commit the one-shot
	# walking pose only if the swap succeeded. No player or scene references.
	var origin := tree.current_scene
	var back: Dictionary = {}
	if origin and origin.has_method("activity_departure"):
		back = origin.activity_departure(path)
	var result := await _swap(tree,path,interior)
	if result==OK and not back.is_empty():
		tree.set_meta(ACTIVITY_RETURN,back)
	return result


static func _swap(tree: SceneTree, path: String, interior: String) -> Error:
	var origin := tree.current_scene
	var cover := tree.root.get_node_or_null(LAYER)
	# A redirect can occur in scene_changed, before the first draw. Only
	# reject a second request from the same departing scene.
	if cover!=null and cover._origin_id!=0:
		if origin==null or cover._origin_id==origin.get_instance_id(): return ERR_BUSY
		cover.dismiss()
		cover = null
	if DisplayServer.get_name()=="headless" or origin==null:
		if cover: cover.dismiss()
		return tree.change_scene_to_file(path)
	if OS.has_feature("web") and path=="res://game/balloon_climb/climb.tscn":
		var takeoff := JavaScriptBridge.get_interface("WillowbrookTakeoff")
		if takeoff!=null and takeoff.active(): return tree.change_scene_to_file(path)
	if cover==null:
		var route := destination(tree,path)
		cover = preview(tree,route[0],route[1])
	cover._origin_id = origin.get_instance_id()
	var previous_mode := origin.process_mode
	origin.process_mode = Node.PROCESS_MODE_DISABLED
	var result: Error = await cover._load_map(tree,origin,path,interior)
	if result!=OK and is_instance_valid(origin) and origin==tree.current_scene:
		origin.process_mode = previous_mode
	return result


static func _read_map(path: String, interior: String) -> Array:
	# Hold the dynamically selected room until its _ready runs.
	return [load(path),load(interior) if not interior.is_empty() else null]


func _exit_tree() -> void:
	if _worker!=null and _worker.is_started():
		_worker.wait_to_finish()


func _load_map(tree: SceneTree, origin: Node, path: String, interior: String) -> Error:
	# Native loads on a dedicated thread. Web gets a paint opportunity before
	# entering the synchronous loader. Neither path waits for the film to end.
	if not OS.has_feature("web"):
		_worker = Thread.new()
		if _worker.start(_read_map.bind(path,interior))!=OK: _worker = null
	await RenderingServer.frame_post_draw
	await tree.process_frame
	while _worker!=null and _worker.is_alive():
		await tree.process_frame
	var assets: Array = _worker.wait_to_finish() if _worker!=null else _read_map(path,interior)
	var packed := assets[0] as PackedScene
	_interior = assets[1]
	if is_queued_for_deletion() or not is_instance_valid(origin) or origin!=tree.current_scene:
		dismiss()
		return ERR_SKIP
	var result := tree.change_scene_to_packed(packed) if packed!=null else ERR_CANT_OPEN
	if result==OK:
		tree.scene_changed.connect(_first_draw,CONNECT_ONE_SHOT)
	else:
		dismiss()
	return result


func _first_draw() -> void:
	await RenderingServer.frame_post_draw
	dismiss()


func dismiss() -> void:
	if is_queued_for_deletion(): return
	name = "LeavingTravel"
	hide()
	queue_free()
	if _web!=null:
		_web.finish()
		_web = null

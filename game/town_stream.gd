extends Node
## Visual residency only. Every slot is a leaf GLB with no gameplay or physics.
const VISUAL := preload("res://game/town_visual.gd")
const DISTANCE := "res://game/town_distance.res"
const WALK_LIBRARY := "res://game/library/exterior_art/walk-in-library.glb"
const ENTER := 34.0
const LEAVE := 43.0
const START := 30.0

class Site:
	var slot: VISUAL
	var far: MeshInstance3D
	var near: Node3D
	var center: Vector3
	var pieces: Array[MeshInstance3D] = []
	var detailed := false
	var failed := false

var sites: Array[Site] = []
var models: Dictionary
var paint := StandardMaterial3D.new()
var focus_source: Callable
var previous := Vector3.INF
var loads := 0
var releases := 0


static func enabled() -> bool:
	return "--town-stream" in OS.get_cmdline_user_args()


static func install(layout: Node3D, scenery: Node3D, baked: bool) -> void:
	var stream: Node
	if baked and enabled() and ResourceLoader.exists(DISTANCE):
		stream = new()
		stream.name = "TownStream"
		stream.models = load(DISTANCE).get_meta("models")
		stream.paint.vertex_color_use_as_albedo = true
		stream.paint.roughness = .9
		stream.paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		layout.add_child(stream)
	for slot in scenery.find_children("*","Node3D",true,false):
		if not slot is VISUAL: continue
		if stream == null or slot.model_path == WALK_LIBRARY or not stream.models.has(slot.model_path):
			slot.load_detail()
		else:
			stream.register(slot)


func register(slot: VISUAL) -> void:
	var site := Site.new()
	site.slot = slot
	site.far = MeshInstance3D.new()
	site.far.mesh = models[slot.model_path]
	site.far.material_override = paint
	slot.add_child(site.far)
	site.center = site.far.global_transform * site.far.get_aabb().get_center()
	sites.append(site)
	if site.center.distance_to(Vector3(0, 0, 3.5)) < START:
		_show_detail(site)


# Homes keep their live paint node. The nursery keeps its translucent glass
# and interactive parts. Only the fixed trim changes with distance.
func link_trim(model: Node3D) -> void:
	if not model or not models.has(model.scene_file_path): return
	if model.scene_file_path.get_file().begins_with("house-"):
		var net := get_node_or_null("/root/WillowbrookBrowserSession")
		if net and "world_light" in net: net.world_light.windows(model)
	var site := Site.new()
	site.far = MeshInstance3D.new()
	site.far.mesh = models[model.scene_file_path]
	site.far.material_override = paint
	for piece: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if piece.name not in ["HousePaint", "little-nursery - Window mint", "DoorLeaf"]:
			site.pieces.append(piece)
			piece.hide()
	if model.name == "CommunityGarden":
		site.far.transform = model.transform
		model.get_parent().add_child(site.far)
	else:
		model.add_child(site.far)
	site.center = site.far.global_transform * site.far.get_aabb().get_center()
	sites.append(site)
	previous = Vector3.INF


# A new server-side house tier replaces this model and all its trim nodes.
func unlink_trim(model: Node3D) -> void:
	for site in sites:
		if not site.slot and site.far.get_parent() == model:
			sites.erase(site)
			return


func _show_detail(site: Site) -> void:
	if not site.slot:
		for piece in site.pieces: piece.show()
		site.far.hide()
		site.detailed = true
		return
	site.near = site.slot.load_detail()
	if site.near:
		site.far.hide()
		site.detailed = true
		loads += 1
	else:
		site.failed = true


func refresh_centers() -> void:
	# Civic and nursery trees move after the authored layout is installed.
	for site in sites:
		site.center = site.far.global_transform * site.far.get_aabb().get_center()
	previous = Vector3.INF


func _process(_delta: float) -> void:
	var eye: Vector3
	if focus_source.is_valid():
		eye = focus_source.call()
		if not eye.is_finite(): return
	else:
		var camera := get_viewport().get_camera_3d()
		if not camera: return
		eye = camera.global_position
	if previous.distance_squared_to(eye) < 1.0: return
	var closest: Site
	var furthest: Site
	var low := ENTER * ENTER
	var high := LEAVE * LEAVE
	for site in sites:
		if site.failed: continue
		var d := site.center.distance_squared_to(eye)
		if not site.detailed and d < low:
			closest = site
			low = d
		elif site.detailed and d > high:
			furthest = site
			high = d
	# Limit scene instantiation to one site per frame, including after a teleport.
	if closest:
		_show_detail(closest)
	if furthest:
		furthest.far.show()
		furthest.detailed = false
		if furthest.near:
			furthest.near.hide()
			furthest.near.queue_free()
			furthest.near = null
			releases += 1
		else:
			for piece in furthest.pieces: piece.hide()
	if not closest and not furthest:
		previous = eye

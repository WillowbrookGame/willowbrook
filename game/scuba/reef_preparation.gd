extends RefCounted
## S4 owns one inactive Reef. No input, travel, sound or zone handoff here.
const FILES := preload("res://game/scuba/reef_resources.gd")
const EXTRA := [
	"reef_bounds.gd", "reef_rotation.gd", "reef_photos.gd", "reef_stream.gd", "reef_sector.gd",
	"reef_kit/reef-coral-gate.glb", "reef_kit/reef-limestone-wall.glb",
	"reef_kit/reef-boarding.glb", "reef_kit/dive-islands.glb",
	"turtle_art.gd", "turtle_trail.gd", "turtle_inlet.gd", "coral_school.gd",
	"hermit_hollow.gd", "shark_encounter.gd", "reef_prizes.gd", "pearl_trail.gd",
	"diver.gd", "dive_style.gd", "dive_button.gd", "dive_wash.gd",
	"../photo_book_ui.gd", "../beach_audio/gentle_waves_stereo.wav", "audio/scuba-bubbles.mp3",
]
var prefetch_only := true
var _pending: Array[String] = []
var _keep: Array[Resource] = []
var _scene: PackedScene
var view: SubViewport
var reef: Node3D
var failed := false
var ready := false
var task := ""
var _drawn := false
var _groups: Array = []
var _effect := 0

func _init() -> void:
	for part in EXTRA + FILES.REEF_PARTS:
		_pending.append(FILES.SCENE.get_base_dir().path_join(part).simplify_path())

func close() -> void:
	ready=false
	_pending.clear()
	_groups.clear()
	_keep.clear()
	_scene=null
	reef=null
	if is_instance_valid(view):
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		view.queue_free()
	view=null

func _fail() -> void:
	failed=true
	close()

# The voyage calls this once per rendered frame, never once per physics tick.
func advance(host: Node, character: String) -> void:
	if failed or ready: return
	while not _pending.is_empty():
		# Only inexpensive dependencies until a successful gear request.
		if prefetch_only and _pending.size()<=FILES.REEF_PARTS.size(): return
		task=_pending.pop_front()
		var cached:=ResourceLoader.get_cached_ref(task)
		if cached:
			_keep.append(cached)
			continue
		var part:=ResourceLoader.load(task) if ResourceLoader.exists(task) else null
		if not part or (part is Script and not part.can_instantiate()):
			_fail()
			return
		_keep.append(part)
		return
	if prefetch_only: return
	if not _scene:
		task="reef.tscn"
		_scene=load(FILES.SCENE) as PackedScene
		if not _scene or not _scene.can_instantiate(): _fail()
		return
	if not view:
		task="layout"
		reef=_scene.instantiate() as Node3D
		if not reef or not reef.has_method("build_next"):
			if reef: reef.free()
			_fail()
			return
		view=SubViewport.new()
		view.world_3d=World3D.new()
		view.size=Vector2i(96,54)
		view.size_2d_override=Vector2i(1280,720)
		view.size_2d_override_stretch=true
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		view.gui_disable_input=true
		view.process_mode=Node.PROCESS_MODE_DISABLED
		host.add_child(view)
		reef.preparing=true
		reef.deck_character=character
		view.add_child(reef)
		return
	task=reef.next_task()
	if task:
		reef.build_next()
		if reef.next_task(): return
		reef.refresh_entry_light()
		_split_first_draw()
	elif not _groups.is_empty():
		task="materials"
		for item in _groups.pop_back():
			item.show()
	elif _effect<5:
		task="water effect "+str(_effect)
		reef._prime_water_effects(_effect)
		_effect+=1
	elif not _drawn:
		task="launch sectors"
		var status: Error=reef.art.stream.prepare_near(reef.spawn_position)
		if status==OK:
			_drawn=true
			_keep.clear()
		elif status!=ERR_BUSY:
			_fail()
			return
	else:
		task="ready"
		ready=true
		return
	if reef.camera:
		view.render_target_update_mode=SubViewport.UPDATE_ONCE

# Reveal one material group per offscreen draw before adding nearby sectors.
# Never unhide art that was intentionally hidden by a mission or by depth.
func _split_first_draw() -> void:
	var groups: Dictionary={}
	for item: GeometryInstance3D in reef.find_children("*","GeometryInstance3D",true,false):
		if not item.is_visible_in_tree(): continue
		var material: Material=item.material_override
		if not material and item is MeshInstance3D and item.mesh and item.mesh.get_surface_count()>0:
			material=item.get_active_material(0)
		# Procedural scenery often creates hundreds of color-only copies.
		var key: Variant=material
		if material is StandardMaterial3D:
			key=[material.shading_mode,material.transparency,material.vertex_color_use_as_albedo,
				material.albedo_texture!=null,material.emission_enabled,material.cull_mode]
		elif material is ShaderMaterial:
			key=material.shader
		if not groups.has(key): groups[key]=[]
		groups[key].append(item)
		item.hide()
	_groups=groups.values()

func check_entry() -> bool:
	if not ready or failed or not is_instance_valid(reef): return false
	reef.refresh_entry_light()
	return true

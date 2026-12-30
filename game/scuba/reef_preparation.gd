extends RefCounted
## S4 owns one inactive Reef. No input, travel, sound or zone handoff here.
const FILES := preload("res://game/scuba/reef_resources.gd")
const EXTRA := [
	"reef_bounds.gd", "reef_rotation.gd", "reef_photos.gd", "reef_stream.gd", "reef_sector.gd",
	"reef_kit/reef-coral-gate.glb", "reef_kit/reef-limestone-wall.glb",
	"reef_kit/reef-boarding.glb",
	"turtle_art.gd", "turtle_trail.gd", "turtle_inlet.gd", "coral_school.gd",
	"hermit_hollow.gd", "shark_encounter.gd", "reef_prizes.gd", "pearl_trail.gd",
	"diver.gd", "dive_style.gd", "dive_button.gd", "dive_wash.gd",
	"../fishing_game.gd", "../photo_book_ui.gd", "../beach_audio/gentle_waves_stereo.wav", "audio/scuba-bubbles.mp3",
]
# Optional deck-scoped cache. Packed resources have no live scene state.
var reuse_template := false
var prefetch_only := true
var _pending: Array[String] = []
var _keep: Array[Resource] = []
var _scene: PackedScene
var screen: SubViewportContainer
var view: SubViewport
var reef: Node3D
var failed := false
var ready := false
var task := ""
# Never render the entire private world on every sector read.
const SLICE_USEC := 4000
var _hud_drawn := false
var _launch_loaded := false
var _camera_mask := 0
var _geometry: Array[Node] = []
var _solids: Array[Node] = []
var _batches: Dictionary = {}
var _groups: Array = []
var _effect := 0

func _init() -> void:
	for part in EXTRA + FILES.REEF_PARTS:
		_pending.append(FILES.SCENE.get_base_dir().path_join(part).simplify_path())

func close() -> void:
	ready=false
	_pending.clear()
	_groups.clear()
	_geometry.clear()
	_solids.clear()
	_batches.clear()
	_keep.clear()
	_scene=null
	reef=null
	if is_instance_valid(view):
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if is_instance_valid(screen): screen.queue_free()
		else: view.queue_free()
	screen=null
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
	if not _scene and reuse_template: _scene=host.get_dive_template()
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
		if host.has_method("mount_reef"):
			screen=host.mount_reef(view)
			reef.platform=host
			reef.get_node("ReefArt").standalone_horizon=false
		else: host.add_child(view)
		reef.preparing=true
		reef.deck_character=character
		view.add_child(reef)
		return
	task=reef.next_task()
	if task:
		reef.build_next()
		# Compile the sky without geometry or the HUD, then draw the HUD
		# alone after layout. Both use the final private camera and world.
		if task=="_build_camera":
			_camera_mask=reef.camera.cull_mask
			reef.camera.cull_mask=0
			if screen: host.align_reef(reef)
		else:
			return
	elif not _hud_drawn:
		# Do not link the canvas shaders on the layout frame. Keep the
		# private HUD out of subsequent material draws, then restore it.
		task="first HUD draw"
		reef.refresh_entry_light()
		_hud_drawn=true
	elif not _launch_loaded:
		task="launch sectors"
		reef.hud.hide()
		var until:=Time.get_ticks_usec()+SLICE_USEC
		while true:
			var status: Error=reef.art.stream.prepare_near(reef.diver.position)
			if status==OK:
				_launch_loaded=true
				if screen: _solids=reef.find_children("*","StaticBody3D",true,false)
				_geometry=reef.find_children("*","GeometryInstance3D",true,false)
				break
			if status!=ERR_BUSY:
				_fail()
				return
			if Time.get_ticks_usec()>=until: break
		return
	elif not _solids.is_empty():
		# Put static shapes into the isolated World3D a few at a time.
		# Keep scripts, input and dynamic bodies asleep until admission.
		task="static collisions"
		var until:=Time.get_ticks_usec()+SLICE_USEC
		while not _solids.is_empty():
			var body:=_solids.pop_back() as StaticBody3D
			if body.process_mode==Node.PROCESS_MODE_INHERIT:
				body.disable_mode=CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
			if Time.get_ticks_usec()>=until: break
		return
	elif not _geometry.is_empty():
		task="sort materials"
		_group_slice()
		return
	elif not _groups.is_empty():
		task="materials"
		for item in _groups.pop_back():
			item.show()
	elif _effect<5:
		task="water effect "+str(_effect)
		reef._prime_water_effects(_effect)
		_effect+=1
		# Each effect draws its own tiny viewport.
		return
	else:
		task="ready"
		if reuse_template: host.keep_dive_template(_scene)
		reef.hud.show()
		_keep.clear()
		ready=true
		return
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

# Work in small batches, including launch scenery. Only restore art that
# was visible before sorting. A mission may already have hidden an object.
func _group_slice() -> void:
	var until:=Time.get_ticks_usec()+SLICE_USEC
	while not _geometry.is_empty():
		var item: GeometryInstance3D=_geometry.pop_back()
		if item.is_visible_in_tree():
			var key:=_material_key(item)
			if not _batches.has(key): _batches[key]=[]
			_batches[key].append(item)
			item.hide()
		if Time.get_ticks_usec()>=until: break
	if _geometry.is_empty():
		_groups=_batches.values()
		_batches.clear()
		reef.camera.cull_mask=_camera_mask

func _material_key(item: GeometryInstance3D) -> Array:
	var material: Material=item.material_override
	if not material and item is MeshInstance3D and item.mesh and item.mesh.get_surface_count()>0:
		material=item.get_active_material(0)
	# One material may link separate programs for skinned, instanced,
	# vertex-coloured or differently lit meshes on the Web renderer.
	var instanced:=item is MultiMeshInstance3D
	var mesh: Mesh
	if item is MeshInstance3D: mesh=item.mesh
	elif instanced and item.multimesh: mesh=item.multimesh.mesh
	var format_bits: int=mesh.surface_get_format(0) if mesh is ArrayMesh and mesh.get_surface_count()>0 else 0
	var variant_key:=[instanced,format_bits & (Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TANGENT),item.cast_shadow]
	if mesh and mesh.get_surface_count()>1: variant_key.append(mesh)
	if not material and mesh and mesh.get_surface_count()>0: material=mesh.surface_get_material(0)
	if material is StandardMaterial3D:
		return [variant_key,material.billboard_mode,material.no_depth_test,material.shading_mode,material.transparency,material.vertex_color_use_as_albedo,
			material.albedo_texture!=null,material.emission_enabled,material.cull_mode,
			material.disable_fog,material.normal_enabled,material.distance_fade_mode]
	if material is ShaderMaterial: return [variant_key,material.shader]
	return [variant_key,material]

func check_entry() -> bool:
	if not ready or failed or not is_instance_valid(reef): return false
	reef.refresh_entry_light()
	return true

extends SceneTree
## Isolated local walk-through; no account credentials or live saves.
const PAINT = preload("res://game/home/house_paint.gd")
const HOME_LOT = preload("res://game/progression/home_lot.gd")
const TOWN = preload("res://game/town_layout.gd")
const TIERS := ["starter", "cottage", "family"]
const COLORS := ["sage", "sky", "peach"]
class PreviewPaintAccount extends Node:
	signal furniture_snapshot_changed
	signal furniture_result(ok: bool, message: String)
	signal pet_snapshot_changed
	signal yard_public_changed
	signal yard_result(ok: bool, message: String)
	signal house_paint_result(ok: bool, message: String)
	signal paint_changed(paint: String)
	const FILE := "user://housing-preview-paint.cfg"
	var home := {"plot": 7, "variant": "cottage", "paint": "sky"}
	var config := ConfigFile.new()
	var key := "neighborhood"
	var pending := false

	func load_sample(in_town: bool) -> void:
		key = "town" if in_town else "neighborhood"
		home.plot = 1 if in_town else 7
		config.load(FILE)
		var last := str(config.get_value(key, "paint", "sky"))
		home.paint = last if PAINT.COLORS.has(last) else "sky"

	func saved_home() -> Dictionary: return home
	func saved_stars() -> int: return 0
	func furniture_deliveries() -> Array: return []
	func yard_eligible() -> bool: return false
	func yard_exterior() -> Array: return []
	func house_paint_waiting() -> bool: return pending
	func request_house_paint(paint: String) -> bool:
		if pending or not PAINT.COLORS.has(paint): return false
		pending = true
		finish.call_deferred(paint)
		return true

	func finish(paint: String) -> void:
		config.set_value(key, "paint", paint)
		var ok := config.save(FILE) == OK
		pending = false
		if ok:
			home.paint = paint
			paint_changed.emit(paint)
		house_paint_result.emit(ok, "Saved in this local preview." if ok else "Could not save the preview color.")


var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Housing-Preview-"):
		quit(2)
		return
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("willowbrook_separate_profile", true)
	var args := OS.get_cmdline_user_args()
	var town := args.has("--town")
	var capture := args.has("--capture") and DisplayServer.get_name() != "headless"
	var probe := args.has("--probe")
	if not town: set_meta("neighborhood_block", 0)
	var path := "res://game/town.tscn" if town else "res://game/home/neighborhood/neighborhood.tscn"
	if change_scene_to_file(path) != OK:
		quit(1)
		return
	await scene_changed
	var world := current_scene
	var rows: Array = []
	for i in 3:
		rows.append({"plot": i, "lot": i, "variant": TIERS[i], "paint": COLORS[i], "fence": false, "trees": false, "decor": false})
	var layout
	if town:
		layout = world.get_node("TownLayout")
		layout.set_home_exteriors(rows)
		world.player.position = TOWN.HOME_DOORS[1] + Vector3(1.0,.04,8.0)
	else:
		layout = world.get_node("Block")
		world.sync_neighborhood_lots(rows)
		world.player.position = Vector3(-10.0,.04,-6.0)
	world.look_yaw = 0
	for i in 18: await physics_frame
	if not probe and not capture:
		enable_sample_paint(world, layout, rows, town)
		return
	var in_view: Array[Node3D] = []
	for i in 3:
		var house: Node3D
		if town:
			house = layout._facades[i]
		else:
			var lot: Node3D = layout.get_node("Lots/Lot%02d" % (i+1))
			house = lot.get_node("StarterExterior" if i==0 else "UpgradedFacade")
		in_view.append(house)
		var siding := house.find_child("HousePaint", true, false) as MeshInstance3D
		check(siding != null, "Paintable siding exists for %s" % TIERS[i])
		if siding == null: continue
		var mat := siding.get_surface_override_material(0) as StandardMaterial3D
		check(mat != null and mat.albedo_color.is_equal_approx(PAINT.COLORS[COLORS[i]]), "Matching facade swatch for %s" % TIERS[i])
		check((siding.mesh.surface_get_material(0) as StandardMaterial3D) != mat, "Paint is per instance")
		var count := 0
		for mesh: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
			for idx in mesh.mesh.get_surface_count():
				if mesh.get_surface_override_material(idx) != null: count += 1
		check(count == 1, "Roof, trim and windows unchanged")
	if capture:
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.make_current()
		camera.fov = 58
		for layer: CanvasLayer in world.find_children("*", "CanvasLayer", true, false): layer.hide()
		world.player.hide()
		for i in in_view.size():
			var siding := in_view[i].find_child("HousePaint", true, false) as MeshInstance3D
			if siding == null: continue
			var at := siding.global_position
			camera.position=at + Vector3(-13.0 if town else 10.5,8.8,19.3)
			camera.look_at(at + Vector3(-2.4 if town else 2.2,2.1,3.35))
			for j in 4: await RenderingServer.frame_post_draw
			var file := "user://Willowbrook-%s-%s.png" % ["Town" if town else "Neighborhood",TIERS[i]]
			check(root.get_texture().get_image().save_png(file)==OK, "Saved housing screenshot")
			print("HOUSING_CAPTURE ",ProjectSettings.globalize_path(file))
	# Change only paint on an existing facade, and verify the neighbor kept its color.
	var keep := in_view[0]
	var kept_siding := keep.find_child("HousePaint", true, false) as MeshInstance3D
	var neighbor_siding := in_view[1].find_child("HousePaint", true, false) as MeshInstance3D
	rows[0].paint = "slate"
	if town: layout.set_home_exteriors(rows)
	else: world.sync_neighborhood_lots(rows)
	var active: Node3D = layout._facades[0] if town else layout.get_node("Lots/Lot01/StarterExterior")
	check(active == keep, "Repaint does not replace the building or move its door")
	if kept_siding != null and neighbor_siding != null:
		var repaint := kept_siding.get_surface_override_material(0) as StandardMaterial3D
		var neighbor := neighbor_siding.get_surface_override_material(0) as StandardMaterial3D
		check(repaint != null and repaint.albedo_color.is_equal_approx(PAINT.COLORS.slate), "Same-tier repaint refreshes the siding")
		check(neighbor != null and neighbor.albedo_color.is_equal_approx(PAINT.COLORS.sky), "Same-tier repaint leaves neighboring paint alone")
		rows[0].paint = "default"
		if town: layout.set_home_exteriors(rows)
		else: world.sync_neighborhood_lots(rows)
		check(kept_siding.get_surface_override_material(0) == null, "Default restores the original material")

	if probe:
		enable_sample_paint(world, layout, rows, town)
		var panel: Node = world.home_lot
		check(panel.interaction_prompt() == "Home and yard" and panel.interact(), "Preview owner can open the normal yard menu")
		await process_frame
		var swatch := panel._yard_buttons.get("paint_butter") as Button
		check(swatch != null, "Preview uses the real house-paint controls")
		if swatch != null:
			swatch.pressed.emit()
			for i in 3: await process_frame
			var file := ConfigFile.new()
			check(file.load(PreviewPaintAccount.FILE) == OK and file.get_value("town" if town else "neighborhood", "paint", "") == "butter", "Preview swatch is saved only in its disposable profile")
			var changed_siding := in_view[1].find_child("HousePaint", true, false) as MeshInstance3D
			var mat := changed_siding.get_surface_override_material(0) as StandardMaterial3D
			check(mat != null and mat.albedo_color.is_equal_approx(PAINT.COLORS.butter), "Preview swatch repaints the sample home")

	print("Housing exterior checks (", "Town" if town else "Neighborhood", "): ", failures, " failures")
	quit(failures)

func enable_sample_paint(world: Node3D, layout: Node3D, rows: Array, town: bool) -> void:
	var sample := PreviewPaintAccount.new()
	world.add_child(sample)
	sample.load_sample(town)
	rows[1].paint = sample.home.paint
	var update := func(paint: String):
		rows[1].paint = paint
		if town: layout.set_home_exteriors(rows)
		else: world.sync_neighborhood_lots(rows)
	update.call(sample.home.paint)
	sample.paint_changed.connect(update)
	var markers := {}
	if not town:
		var lot := layout.get_node("Lots/Lot02")
		markers[7] = {"door": lot.get_node("Door").global_position, "mailbox": lot.get_node("Mailbox").global_position, "yard": lot.get_node("Yard").global_position}
	var prior: Node = world.home_lot
	if prior != null:
		if is_instance_valid(prior._notice): prior._notice.queue_free()
		world.remove_child(prior)
		prior.queue_free()
	var tool := HOME_LOT.new()
	world.add_child(tool)
	world.home_lot = tool
	tool.setup(world, world.player, world.get_node("WorldHUD"), TOWN.HOME_DOORS if town else [], markers, sample)
	world.player.position = tool._yard_anchor() + Vector3(0,.04,1.0)


func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

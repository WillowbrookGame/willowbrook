extends SceneTree
## Bake collision for the imported Mini Skate annex props, including the
## lowered bank and platform. Run after importing the source GLBs.
const ASSET_DIR := "res://game/town_assets/kenney-skate/"
const OUTPUT := "res://game/skatepark/annex/collision/"
const SCALES := {
	"rail-curve": Vector3(3.4, 3.4, 3.4),
	"rail-slope": Vector3(2.2, 2.2, 2.2),
	"rail-slope-smooth": Vector3(2.7, 2.7, 2.7),
	"steps-rail": Vector3(3.4, 3.4, 3.4),
	"ramp-rail": Vector3(3.2, 3.2, 3.2),
	"obstacle-box-grind": Vector3(3, 3, 3),
	"obstacle-box": Vector3(3.2, 3.2, 3.2),
	"pallet": Vector3(2.1, 2.1, 2.1),
	"plank": Vector3(2.4, 2.4, 2.4),
	"slope-smooth": Vector3(3.4, 1.275, 3.4),
	"bowl-platform": Vector3(3.2, 0.72, 3.2),
	"benches": Vector3(2.2, 2.2, 2.2),
}

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	for id: String in SCALES:
		var scene := load(ASSET_DIR + id + ".glb") as PackedScene
		if scene == null:
			push_error("Could not load " + id)
			quit(1)
			return
		var model := scene.instantiate() as Node3D
		root.add_child(model)
		var points := PackedVector3Array()
		var size: Vector3 = SCALES[id]
		for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for point in instance.mesh.get_faces():
				points.append(model.to_local(instance.to_global(point)) * size)
		model.free()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(points)
		if points.is_empty() or ResourceSaver.save(shape, OUTPUT + id + ".tres") != OK:
			push_error("Could not bake " + id)
			quit(1)
			return
	print("SKATE_ANNEX_COLLISION_BAKED")
	quit()

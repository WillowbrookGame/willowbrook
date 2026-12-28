extends SceneTree
## Reuse the exact stock roof and deck collision without scanning GLBs on the tablet.
func _initialize() -> void:
	bake.call_deferred()

func bake() -> void:
	var layout = load("res://game/beach_layout.gd").new()
	root.add_child(layout)
	var shapes := {}
	var scenery: Node = layout.get_child(0)
	for lot in scenery.get_node("Shops").get_children():
		var collider = lot.get_node_or_null("RoofSurface")
		if collider: shapes[lot.name] = collider.get_child(0).shape
	for boat in scenery.get_node("MooredBoats").get_children():
		shapes[boat.name] = boat.get_node("WalkableHull").shape
	var result := Resource.new()
	result.set_meta("shapes",shapes)
	print("Island shapes ",shapes.keys())
	quit(ResourceSaver.save(result,"res://game/ferry_art/island_shapes.res",ResourceSaver.FLAG_COMPRESS))

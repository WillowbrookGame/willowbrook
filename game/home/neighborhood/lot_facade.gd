extends RefCounted
## Apply the same model, paint and wall dimensions to both street presentations.
const FACADES := preload("res://game/town_layout.gd").HOME_FACADES
const HOUSE_PAINT := preload("res://game/home/house_paint.gd")

static func apply(lot: Node3D, variant: String, paint: String) -> void:
	if not FACADES.has(variant): return
	if lot.get_meta("variant","starter") == variant:
		var existing := lot.get_node_or_null("StarterExterior" if variant == "starter" else "UpgradedFacade") as Node3D
		if existing != null: HOUSE_PAINT.apply_to(existing, paint)
		return
	var current := lot.get_node_or_null("UpgradedFacade")
	if current != null:
		lot.remove_child(current)
		current.queue_free()
	var starter: Node3D = lot.get_node("StarterExterior")
	var collider: CollisionShape3D = lot.get_node("HouseWalls/Shape")
	var box := collider.shape.duplicate() as BoxShape3D
	var walls: StaticBody3D = collider.get_parent()
	lot.set_meta("variant",variant)
	starter.visible = variant=="starter"
	if starter.visible:
		box.size = Vector3(6.9,3.2,6.8)
		walls.position = Vector3(0,1.6,-0.54)
		collider.shape = box
		HOUSE_PAINT.apply_to(starter, paint)
		return
	var info: Array = FACADES[variant]
	var desired: Vector3 = info[1]
	var model := (load(info[0]) as PackedScene).instantiate() as Node3D
	model.name = "UpgradedFacade"
	model.rotation.y = float(info[2])
	lot.add_child(model)
	var bounds := AABB()
	var found := false
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var local: Transform3D = lot.global_transform.affine_inverse()*mesh.global_transform
		var part := local*mesh.get_aabb()
		bounds = bounds.merge(part) if found else part
		found = true
	if not found or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z)) < 0.001: return
	var center := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var scale_factor := desired / bounds.size
	var front: float = lot.get_node("Door").position.z-0.35
	var shifted := Vector3(0,0,front-desired.z*0.5)
	model.transform = Transform3D(model.transform.basis.scaled(scale_factor),shifted-center*scale_factor)
	box.size = Vector3(desired.x-0.25,3.2,desired.z-0.4)
	walls.position = shifted+Vector3(0,1.6,0)
	collider.shape = box
	HOUSE_PAINT.apply_to(model, paint)

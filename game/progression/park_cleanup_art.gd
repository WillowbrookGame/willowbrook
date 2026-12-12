extends RefCounted
## Temporary litter and basket only. The recycling bin is permanent Town scenery.
const PAPER_SCENE := preload("res://game/town_assets/willowbrook-cleanup/park-crumpled-paper.glb")
const CUP_SCENE := preload("res://game/town_assets/willowbrook-cleanup/park-tipped-cup.glb")
const ANCHORS := {
	Vector2(11,-24): "paper",
	Vector2(13,-20): "basket",
	Vector2(12,-22): "paper",
	Vector2(20,-22): "cup",
	Vector2(20,-27): "recycling", # Permanent bin: keep the prompt, not a temporary prop.
}


static func prop_for(marker: Dictionary) -> String:
	# Native marker dictionaries expose task IDs; account markers intentionally
	# only expose job/position. Both share exact Town anchors from web_tasks.json.
	if marker.get("job","park") != "park":
		return ""
	var point: Vector3 = marker.position
	return ANCHORS.get(Vector2(point.x,point.z),"")


static func make_prop(kind: String) -> Node3D:
	var prop := Node3D.new()
	prop.name = "Park" + kind.capitalize()
	prop.position.y = -0.01 # Existing park slab/path tops are about 0.10–0.11 m.
	match kind:
		"paper":
			prop.add_child(PAPER_SCENE.instantiate())
		"cup":
			prop.add_child(CUP_SCENE.instantiate())
		"basket":
			var dark := Color("#996339")
			_box(prop,Vector3(.60,.11,.37),Vector3(0,.064,0),dark)
			for direction in [-1,1]:
				_box(prop,Vector3(.62,.19,.045),Vector3(0,.185,.17*direction),Color("#d9a662"))
				_box(prop,Vector3(.047,.19,.34),Vector3(.28*direction,.185,0),Color("#c68a4f"))
				_box(prop,Vector3(.049,.34,.047),Vector3(.28*direction,.327,0),dark)
			_box(prop,Vector3(.60,.042,.053),Vector3(0,.499,0),dark)
	return prop


static func _box(parent: Node3D, size: Vector3, at: Vector3, tint: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _piece(parent,shape,at,tint)


static func _piece(parent: Node3D, shape: PrimitiveMesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = .94
	piece.mesh = shape
	piece.material_override = material
	piece.position = at
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

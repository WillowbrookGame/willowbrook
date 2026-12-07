extends RefCounted
## Mount decorative Blender meshes on the editable fixture roots; gameplay stays in the room.
const KIT := preload("res://game/store/interior_art/general-store-interior.glb")
const FIXTURES := {
	"CheckoutCounter":"CheckoutMillwork",
	"LeftBoxShelf":"BoxAisle", "RightBoxShelf":"BoxAisle",
	"LeftBagShelf":"BagAisle", "RightBagShelf":"BagAisle",
	"FruitDisplay":"ProduceCrate", "BreadDisplay":"BreadCrate",
	"Freezers":"ColdCabinet", "LeftPlant":"Plant", "RightPlant":"Plant",
	"SideBookcase":"CatalogShelf", "WaitingChair":"WaitingChairMillwork",
}

static func install(layout: Node3D) -> void:
	var kit := KIT.instantiate()
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .92
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color("#ddcda4")
	plaster.roughness = .98
	for wall: String in ["BackWall","LeftWall","RightWall","LeftFrontWall","RightFrontWall","DoorLintel"]:
		(layout.get_node(wall) as MeshInstance3D).material_override = plaster
	for id: String in FIXTURES:
		var root := layout.get_node(id) as Node3D
		(root.get_node("Model") as Node3D).hide()
		var finish := _mount(kit, FIXTURES[id], root, palette)
		if id == "CheckoutCounter": finish.scale.y = .63
	_mount(kit, "Floorboards", layout, palette)
	_mount(kit, "Millwork", layout, palette)
	_mount(kit, "Ceiling", layout, palette)
	_mount(kit, "ExitMillwork", layout.get_node("ExitDoor"), palette)
	(layout.get_node("ExitMat") as MeshInstance3D).hide()
	var parcel := layout.get_node("JobStations/StationParcel") as Node3D
	_mount(kit, "ParcelWayfinding", parcel, palette)
	_label(parcel,"ParcelPickupSign","PARCEL PICKUP",Vector3(0,2.64,-.035),52,.00315)
	_label(layout,"StoreWallSign","WILLOWBROOK  GENERAL STORE",Vector3(0,3.575,-6.76),56,.0038)
	_label(layout,"FurnitureSign","FURNITURE ORDERS",Vector3(0,.54,-2.459),56,.0034)
	kit.free()

static func _mount(kit: Node, id: String, root: Node3D, palette: Material) -> MeshInstance3D:
	var asset := kit.get_node(id) as MeshInstance3D
	var piece := MeshInstance3D.new()
	piece.name = id
	piece.mesh = asset.mesh
	piece.transform = asset.transform
	piece.material_override = palette
	root.add_child(piece)
	return piece

static func _label(root: Node3D, id: String, value: String, at: Vector3, size_: int, pixel: float) -> void:
	var label := Label3D.new()
	label.name = id
	label.text = value
	label.position = at
	label.font_size = size_
	label.pixel_size = pixel
	label.modulate = Color("#fff0c9")
	label.outline_size = 0
	root.add_child(label)

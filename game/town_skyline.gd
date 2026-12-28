extends RefCounted
## Far western approach only. The original scene still owns all physics.
const CACHE := "res://game/town_skyline.res"
const GROUPS := [
	"ShopsAndLots", "PaintballExterior", "ArcadeExterior", "StarlightStageGrounds",
	"VillageGreen", "Trees", "Pond", "NurseryAndGarden", "StreetLandmarks",
	"Recreation", "VehicleBays", "Waterfront"
]
const ENTER := -128.
const LEAVE := -117.
var proxy: MeshInstance3D
var hidden: Array[Node3D] = []
var tried := false


func update(layout: Node3D, west: bool, x: float) -> void:
	if not west or x > LEAVE:
		restore()
		return
	if x > ENTER or (proxy and proxy.visible): return
	if not tried:
		tried = true
		var stream := layout.get_node_or_null("TownStream")
		if not stream or not layout.has_meta("walk_library") or not ResourceLoader.exists(CACHE): return
		var mesh := load(CACHE) as ArrayMesh
		if not mesh or mesh.get_surface_count()!=1: return
		for group in GROUPS:
			if not layout.scenery.has_node(group): return
		proxy = MeshInstance3D.new()
		proxy.name = "WestSkyline"
		proxy.mesh = mesh
		proxy.material_override = stream.paint
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layout.add_child(proxy)
	if not proxy: return
	for group in GROUPS:
		_hide(layout.scenery.get_node(group))
	# Small moving details disappear at this distance. Keep the live homes,
	# hills, sky, roads, vehicles, other players and festival balloons.
	for path in ["TownNpcs","FerryLanding","TownScenery/TownBirds","TownScenery/TownStreetFurniture"]:
		_hide(layout.get_node_or_null(path))
	proxy.show()


func _hide(group: Node3D) -> void:
	if group and group.visible:
		hidden.append(group)
		group.hide()


func restore() -> void:
	if not proxy or not proxy.visible: return
	proxy.hide()
	for group in hidden:
		if is_instance_valid(group): group.show()
	hidden.clear()

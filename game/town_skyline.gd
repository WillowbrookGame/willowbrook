extends RefCounted
## One instance per approach. The original scene still owns all physics.
const CACHE := "res://game/town_skyline.res"
const OCEAN_CACHE := "res://game/town_ocean_skyline.res"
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


# The west bake includes the bay. From the south the waterfront is the
# foreground, and its live materials, ferry and moving gangway must stay.
static func ocean_groups() -> Array:
	var groups := GROUPS.duplicate()
	groups.erase("Waterfront")
	groups.append_array(["Roads", "Hills"])
	return groups


func update(layout: Node3D, west: bool, x: float) -> void:
	if not west or x > LEAVE:
		restore()
		return
	if x > ENTER or (proxy and proxy.visible): return
	_show_view(layout, GROUPS, CACHE, "WestSkyline")
	if proxy: _hide(layout.get_node_or_null("FerryLanding"))


func show_ocean(layout: Node3D, residential: Node3D) -> void:
	if proxy and proxy.visible: return
	_show_view(layout, ocean_groups(), OCEAN_CACHE, "OceanSkyline")
	# The west streets can still be resident after leaving via the Airfield.
	# Hide their common root with the distant scenery. Keep its stream and
	# per-street visibility intact for the ferry or flight back.
	if proxy: _hide(residential)


func _show_view(layout: Node3D, groups: Array, path: String, label: String) -> void:
	if not tried:
		tried = true
		var stream := layout.get_node_or_null("TownStream")
		if not stream or not layout.has_meta("walk_library") or not ResourceLoader.exists(path): return
		var mesh := load(path) as ArrayMesh
		if not mesh or mesh.get_surface_count()!=1: return
		for group in groups:
			if not layout.scenery.has_node(group): return
		proxy = MeshInstance3D.new()
		proxy.name = label
		proxy.mesh = mesh
		proxy.material_override = stream.paint
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layout.add_child(proxy)
	if not proxy: return
	for group in groups:
		_hide(layout.scenery.get_node(group))
	# Small moving details disappear at this distance. Keep the starter homes,
	# sky, vehicles, other players and festival balloons.
	for detail in ["TownNpcs","TownScenery/TownBirds","TownScenery/TownStreetFurniture"]:
		_hide(layout.get_node_or_null(detail))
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

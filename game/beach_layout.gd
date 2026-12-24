extends Node3D
## Willowbrook Island preserves the original beach activity coordinates.
const ROOFS := preload("res://game/inventory/roof_surfaces.gd")
const FERRY = preload("res://game/ferry_landing.gd")
const FERRY_SHORE := preload("res://game/ferry_shore.gd")
const ISLAND_PROMENADE := preload("res://game/beach_art/island_promenade/island_promenade.gd")
const ISLAND_DIVE_ART := preload("res://game/beach_art/island_dive_shop/island_dive_art.gd")
const MARINA_SNACKS_ART := preload("res://game/beach_art/marina_snacks/marina_snacks_art.gd")
const DEEP_SEA_CHARTER_ART := preload("res://game/beach_art/deep_sea_charters/deep_sea_charter_art.gd")
const FINN_PIER_ART := preload("res://game/beach_art/finn_fishing_pier/finn_fishing_pier_art.gd")
const FINN_ROD_DISPLAY := preload("res://game/beach_art/pier_spinning_rod/finn_rod_display.gd")
const BASE := preload("res://game/beach_base.tscn")
const SCENERY := preload("res://game/beach_scenery.tscn")
const SPLASH := preload("res://game/beach_splash.gd")
const WATER_Y := -.17
const SPAWN := Vector3(0, 0.05, 34)
const TOWN_DOOR := Vector3(0, 0, 38)
const WORLD_BOUNDS := Rect2(-57, -55, 114, 98)
const POLE := Vector3(2.8, 0, 2)
# Interaction happens in the customer aisle, not at the clerk's position inside.
const SHOP_NPC := Vector3(-19, 0, 28.5)
const MARINA_POSITION := Vector3(-19, .48, 32.65)
const FISHER_NPC := Vector3(1.7, 0.55, -31)
const SLIDE_ENTRY := Vector3(-46.05, 0, 3.5)
const SLIDE_SECONDS := 4.35
const SLIDE_CREST_TIME := 2.10
const SLIDE_GLIDE_END := 4.03
# Exact centerline at the top surface of the imported yellow straight chute,
# transformed by the Beach model's .35 scale. x=-46.05 throughout.
const SLIDE_CHUTE := [
	Vector2(7.203,3.521),Vector2(7.553,3.518),Vector2(7.903,3.468),
	Vector2(8.253,3.344),Vector2(8.603,3.156),Vector2(8.953,2.920),
	Vector2(9.303,2.641),Vector2(9.653,2.336),Vector2(10.003,2.014),
	Vector2(10.353,1.688),Vector2(10.703,1.370),Vector2(11.053,1.071),
	Vector2(11.403,.802),Vector2(11.753,.575),Vector2(12.103,.405),
	Vector2(12.453,.298),Vector2(12.803,.267),Vector2(13.503,.266)
]
const ART := "res://game/beach_art/"
const ROD := preload("res://game/beach_art/pier_spinning_rod/pier-spinning-rod.glb")

# Conservative waterline footprints for the two full-size moored charters;
# these fixed XZ bounds remain valid while the meshes bob in Y.
const MOORING_HULLS := [
	Rect2(19.60,-10.65,3.8,7.4),
	Rect2(40.50,-11.70,5.0,9.55),
]

var departure_only := false
var _boats: Array[Node3D] = []
var _boat_anchors: Array[Vector2] = []

static func is_water(at: Vector3) -> bool:
	if absf(at.x) >= 57.0 or at.z < -55.0 or at.z >= 1.0:
		return false
	var main_dock := (absf(at.x) <= 2.2 and at.z >= -23.0) or (absf(at.x) <= 3.25 and at.z >= -35.0 and at.z <= -23.0)
	var charter_dock := (absf(at.x - 32.0) <= 2.2 and at.z >= -11.0) or (absf(at.x - 32.0) <= 7.0 and at.z >= -11.45 and at.z <= -6.0)
	return not main_dock and not charter_dock and not is_boat_water(at)


static func is_boat_water(at: Vector3) -> bool:
	for hull: Rect2 in MOORING_HULLS:
		if hull.has_point(Vector2(at.x,at.z)):
			return true
	return false


static func slide_is_seated(elapsed: float) -> bool:
	return elapsed >= SLIDE_CREST_TIME and elapsed <= SLIDE_GLIDE_END


static func _slide_surface(z: float) -> float:
	for i in range(1,SLIDE_CHUTE.size()):
		var a: Vector2 = SLIDE_CHUTE[i-1]
		var b: Vector2 = SLIDE_CHUTE[i]
		if z <= b.x:
			return lerpf(a.y,b.y,clampf(inverse_lerp(a.x,b.x,z),0.0,1.0))
	return SLIDE_CHUTE.back().y


static func slide_pitch(elapsed: float) -> float:
	if not slide_is_seated(elapsed):
		return 0.0
	var z := slide_pose(elapsed).z
	return clampf(atan2(_slide_surface(z-.13)-_slide_surface(z+.13),.26)*.77,0.0,.67)


static func slide_pose(elapsed: float) -> Vector3:
	var t := clampf(elapsed,0.0,SLIDE_SECONDS)
	if t < .29:
		return Vector3(SLIDE_ENTRY.x,0.0,lerpf(3.5,5.1,t/.29))
	if t < 1.63:
		var u := inverse_lerp(.29,1.63,t)
		return Vector3(SLIDE_ENTRY.x,lerpf(0.0,3.521,u),lerpf(5.1,6.12,u))
	if t < SLIDE_CREST_TIME:
		return Vector3(SLIDE_ENTRY.x,3.521,lerpf(6.12,7.203,inverse_lerp(1.63,SLIDE_CREST_TIME,t)))
	if t <= SLIDE_GLIDE_END:
		var u := pow(inverse_lerp(SLIDE_CREST_TIME,SLIDE_GLIDE_END,t),1.20)
		var z := lerpf(7.203,13.503,u)
		return Vector3(SLIDE_ENTRY.x,_slide_surface(z),z)
	var u := inverse_lerp(SLIDE_GLIDE_END,SLIDE_SECONDS,t)
	return Vector3(SLIDE_ENTRY.x,lerpf(.266,.04,u),lerpf(13.503,14.35,u))


func _ready() -> void:
	if departure_only:
		add_child(BASE.instantiate())
		return
	var scenery := SCENERY.instantiate() as Node3D
	add_child(scenery)
	ISLAND_PROMENADE.install(scenery)
	var sand := scenery.get_node("BeachBase/Sand") as MeshInstance3D
	FERRY_SHORE.install(sand,sand.get_node("SandBody/BoxCollision"),FERRY_SHORE.ISLAND_BERTH)
	ISLAND_DIVE_ART.install(scenery)
	MARINA_SNACKS_ART.install(scenery)
	DEEP_SEA_CHARTER_ART.install(scenery)
	FINN_PIER_ART.install(scenery)
	# Beyond this range the small lettering resolves to flecks on a tablet.
	for sign: Label3D in scenery.find_children("*","Label3D",true,false):
		sign.visibility_range_end = 42.0 if sign.font_size >= 72 else 32.0
		sign.visibility_range_end_margin = 2.0
	for path: String in ["Shops/DiveShop","Shops/SnackKiosk","Shops/BeachSlide"]:
		var shop := scenery.get_node(path) as Node3D
		ROOFS.add(shop,shop.get_child(0) as Node3D)
	var marina := scenery.get_node("Shops/Marina") as Node3D
	ROOFS.add(marina, marina, .1)
	var ferry := FERRY.new()
	ferry.name = "FerryLanding"
	add_child(ferry)
	var pier := scenery.get_node("FerryPier") as Node3D
	ferry.global_transform = pier.global_transform
	ferry.build("Town")
	# Update bobbing hulls before the player samples moving-platform contact.
	process_physics_priority = -20
	for boat: Node3D in scenery.get_node("MooredBoats").get_children():
		_add_boat_hull(boat as AnimatableBody3D)
		_boats.append(boat)
		_boat_anchors.append(Vector2(boat.position.y,boat.rotation.z))
	_play_animation(scenery.get_node("Shops/Marina"),"idle")
	var fisher := scenery.get_node("FishingPier/FinnDisplay") as Node3D
	_play_animation(fisher.get_node("Finn"),"holding-right")
	var rod_display := FINN_ROD_DISPLAY.new()
	rod_display.name = "RodDisplay"
	fisher.add_child(rod_display)
	rod_display.bind(fisher)


func _physics_process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in _boats.size():
		_boats[i].position.y = _boat_anchors[i].x + sin(t * .7 + i * 2.0) * .035
		_boats[i].rotation.z = _boat_anchors[i].y + sin(t * .5 + i) * .012


func splash(at: Vector3) -> void:
	var fx := SPLASH.new()
	add_child(fx)
	fx.global_position = at
	fx.play()

func _add_boat_hull(boat: AnimatableBody3D) -> void:
	boat.sync_to_physics = false
	var to_boat := boat.global_transform.affine_inverse()
	var obj := boat.get_child(0)
	var faces := PackedVector3Array()
	for part: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
		if part.mesh == null or str(part.name).contains("paddle"): continue
		var local := to_boat*part.global_transform
		for vertex in part.mesh.get_faces(): faces.append(local*vertex)
	if faces.is_empty(): return
	var hull := ConcavePolygonShape3D.new()
	hull.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.name = "WalkableHull"
	collision.shape = hull
	boat.add_child(collision)

func _play_animation(model: Node3D, clip: String) -> void:
	for item in model.find_children("*", "AnimationPlayer", true, false):
		var animation := item as AnimationPlayer
		if animation.has_animation(clip):
			animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			animation.play(clip)
			break


func make_rod(length: float = 2.4) -> Node3D:
	# The authored butt is at the origin and its tip is exactly one unit up.
	var root := Node3D.new()
	var visual := ROD.instantiate() as Node3D
	visual.scale *= length
	root.add_child(visual)
	return root

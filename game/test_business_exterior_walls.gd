extends SceneTree
## Exercise the real Town player capsule against each wall and each normal entry.
const TOWN := preload("res://game/town_layout.gd")
const FACES := {
	"BeautySalon": [
		[Vector3(-2.91,0,3.55), Vector3.BACK],
		[Vector3(-1.60,0,3.73), Vector3.BACK],
		[Vector3(1.30,0,4.23), Vector3.BACK],
		[Vector3(3.42,0,1.75), Vector3.RIGHT],
		[Vector3(-3.42,0,-.70), Vector3.LEFT],
		[Vector3(0,0,-3.60), Vector3.FORWARD],
	],

	"PetVet": [
		[Vector3(-2.88,0,3.69), Vector3.BACK],
		[Vector3(-1.60,0,3.82), Vector3.BACK],
		[Vector3(3.25,0,1.60), Vector3.RIGHT],
		[Vector3(-3.25,0,1.60), Vector3.LEFT],
		[Vector3(0,0,-3.45), Vector3.FORWARD],
	],
	"SunnyCafe": [
		[Vector3(1.55,0,-3.41), Vector3.FORWARD],
		[Vector3(-.9315,0,-3.45), Vector3.FORWARD],
		[Vector3(3.39,0,-1.4), Vector3.RIGHT],
		[Vector3(-3.24,0,.70), Vector3.LEFT],
		[Vector3(-.20,0,3.23), Vector3.BACK],
	],
	"TownStore": [
		[Vector3(-1.84,0,-3.55), Vector3.FORWARD],
		[Vector3(0,0,-3.56), Vector3.FORWARD],
		[Vector3(3.34,0,-1.37), Vector3.RIGHT],
		[Vector3(-3.23,0,2.60), Vector3.LEFT],
		[Vector3(0,0,3.43), Vector3.BACK],
	],
	"WillowLibrary": [
		[Vector3(2.98,0,2.86), Vector3.BACK],
		[Vector3(-1.33,0,2.96), Vector3.BACK],
		[Vector3(5.125,0,0), Vector3.RIGHT],
		[Vector3(-5.125,0,0), Vector3.LEFT],
		[Vector3(0,0,-3.43), Vector3.FORWARD],
	],
}
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func require(okay: bool, label: String) -> void:
	if not okay:
		failed = true
		push_error(label)

func _run() -> void:
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("willowbrook_separate_profile", true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var world := current_scene
	var player := world.get("player") as CharacterBody3D
	await physics_frame
	await physics_frame
	for building: String in FACES:
		var structure := world.get_node("TownLayout/TownScenery/ShopsAndLots/" + building) as Node3D
		for entry: Array in FACES[building]:
			var normal: Vector3 = entry[1]
			var visible_face: Vector3 = structure.to_global(entry[0])
			var from := visible_face + normal * 1.0 + Vector3.UP * .10
			var hit := KinematicCollision3D.new()
			var found := player.test_move(Transform3D(Basis.IDENTITY,from), -normal*2.0,hit,.008)
			var collider := hit.get_collider() as Node if found else null
			require(collider != null and structure.is_ancestor_of(collider),
				"%s: player missed the expected wall at %s" % [building,entry[0]])
			if collider != null and structure.is_ancestor_of(collider):
				var face_error := (hit.get_position() - visible_face).dot(normal)
				require(face_error >= -.09 and face_error <= .15,
					"%s: wall mismatch at %s (%0.3f m; negative clips, positive is a gap)" % [building,entry[0],face_error])
	for id: String in ["cafe","store","library","vet","salon"]:
		world = current_scene
		player = world.get("player") as CharacterBody3D
		var portal: Vector3 = TOWN.BUSINESS_DOORS[id]
		var offset: Vector3 = TOWN.BUSINESS_RETURN_OFFSETS[id]
		player.global_position = portal + offset.normalized()*.85 + Vector3.UP*.09
		player.velocity = Vector3.ZERO
		for n in 12:
			await physics_frame
		require(String(world._interaction_text()).begins_with("Enter"),"Original %s entrance can still be used from the sidewalk" % id)
		world._interact()
		if not world.changing:
			require(false,"Could not open the real %s entrance" % id)
			continue
		await scene_changed
		var room := current_scene
		require(room.current_zone_id() == id,"%s enters its original interior" % id)
		room.go_to_town()
		await scene_changed
		var back := current_scene.get("player") as CharacterBody3D
		require(back.global_position.distance_to(portal+offset) < .75,"%s returns to the original sidewalk" % id)
	if not failed:
		print("PASS Business exteriors: 26 swept player contacts align with walls, all five doorways enter and return normally.")
	quit(1 if failed else 0)

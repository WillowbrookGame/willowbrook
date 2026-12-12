extends SceneTree
## Verify shipped resident art independently of accounts and saved player assignments.
const AV := preload("res://game/avatars/catalog.gd")
const ROOT := "res://game/avatars/neighbors/"
const LAYOUTS := {
	"bank/room_layout": {"Teller/Model":"teller"},
	"cafe/room_layout": {"Barista/Model":"barista"},
	"library/room_layout": {"Librarian/Model":"librarian"},
	"store/room_layout": {"Shopkeeper/Model":"shopkeeper"},
	"salon/room_layout": {"Stylist/Model":"stylist","JobStations/StationBrushClient/Customer/Model":"salon-client"},
	"vet/room_layout": {"VetActor/Model":"vet"},
	"scuba/shop_layout": {"DiveMaster/character-male-a2":"dive-master"},
	"beach_scenery": {"FishingPier/FinnDisplay/Finn":"angler","Shops/Marina":"marina"},
}
const GREETERS := ["gardener","mayor","host","dealer"]
const VISITORS := ["regular","commuter","reader","dog-walker","dog-lover","hiker"]
const TEAM := ["pip","scout","sunny"]
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _run() -> void:
	var roles := GREETERS + VISITORS + TEAM + ["riley","saver"]
	for layout: String in LAYOUTS:
		var scene := load("res://game/%s.tscn" % layout) as PackedScene
		var world := scene.instantiate()
		for path: String in LAYOUTS[layout]:
			var role: String = LAYOUTS[layout][path]
			var actor := world.get_node_or_null(path)
			_check(actor != null and actor.scene_file_path == ROOT + role + ".glb",layout+" should have "+role)
			roles.append(role)
		world.free()
	for role: String in roles:
		var model := AV.instantiate_teammate(role.capitalize(),"robot") if role in TEAM else AV.instantiate_neighbor(role,"robot")
		root.add_child(model)
		_check(model.get_meta("npc_role","")==role and model.get_meta("avatar_id")=="robot"
			and not model.has_meta("player_look"),role+" must keep its own look and original ID")
		var skeleton := model.find_child("Skeleton3D",true,false) as Skeleton3D
		var body := model.find_child("Walker-mesh",true,false) as MeshInstance3D
		_check(skeleton != null and skeleton.get_bone_count()==15 and body != null and body.skin != null
			and body.get_node(body.skeleton)==skeleton and body.mesh.get_surface_count()==1,role+" must use the Trail rig and a single surface")
		var clips := ["idle"]
		if role in GREETERS: clips.append("interact-right")
		if role in VISITORS or role in TEAM: clips.append("walk")
		if role in TEAM: clips.append("sprint")
		if role in TEAM or role=="angler": clips.append("holding-right")
		if role=="salon-client": clips.append("sit")
		var player := AV.animator(model)
		for clip in clips:
			if not player.has_animation(clip):
				_check(false,role+" missing "+clip)
				continue
			player.play(clip)
			player.advance(.1)
			_check(player.current_animation==clip,role+" cannot play "+clip)
		model.free()
	if failures==0:
		print("PASS resident layouts, IDs, skins and activity clips for %d models. Sam has a separate patrol and uniform test." % roles.size())
	quit(0 if failures==0 else 1)

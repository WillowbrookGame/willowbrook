extends SceneTree
## Enforces the three shared Town/Cedar Grove model contracts without running a save.
const TIERS := ["starter","cottage","family"]
const SIZE := [Vector3(7,6,7),Vector3(9,7,8),Vector3(11,8,10)]
const PAINT := ["#91ae91","#8bacba","#c38a78"]
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var set_node := Node3D.new()
	root.add_child(set_node)
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#c9dff0")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#e3f0e9")
	env.environment.ambient_light_energy=.42
	set_node.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-52,-36,0)
	sun.light_energy=.85
	sun.shadow_enabled=true
	set_node.add_child(sun)
	var stage := MeshInstance3D.new()
	var pad := PlaneMesh.new()
	pad.size=Vector2(108,76)
	stage.mesh=pad
	var grass:=StandardMaterial3D.new()
	grass.albedo_color=Color("#819269")
	stage.material_override=grass
	set_node.add_child(stage)
	for i in 3:
		var scene:=load("res://game/home/exterior_art/house-%s.glb" % TIERS[i]) as PackedScene
		_check(scene!=null,"Imported house "+TIERS[i])
		if scene==null: continue
		var house:=scene.instantiate() as Node3D
		set_node.add_child(house)
		var paint:=house.get_node_or_null("HousePaint") as MeshInstance3D
		_check(paint!=null and paint.mesh.get_surface_count()==1 and paint.mesh.surface_get_material(0).resource_name.begins_with("House Siding"),"Exactly one dedicated neutral paint surface on "+TIERS[i])
		_check(house.has_node("FrontDoor") and house.has_node("Roof") and house.has_node("Glazing") and house.has_node("Foundation"),"Untinted architectural details on "+TIERS[i])
		var bound:=AABB()
		var found:=false
		for m: MeshInstance3D in house.find_children("*","MeshInstance3D",true,false):
			var part:=house.global_transform.affine_inverse()*m.global_transform*m.get_aabb()
			bound=bound.merge(part) if found else part
			found=true
		_check(bound.size.distance_to(SIZE[i])<.028 and bound.position.y>=-.004 and absf(bound.get_center().x)<.009 and absf(bound.get_center().z)<.009,"Stable native bounds for "+TIERS[i]+": "+str(bound))
		var front:=house.get_node("FrontDoor") as MeshInstance3D
		var door:=front.transform*front.get_aabb()
		_check(absf(door.get_center().x)<.02 and door.position.z>SIZE[i].z*.5-.8 and door.end.z<SIZE[i].z*.5-.3,"Centered front door on positive Z for "+TIERS[i])
		_check(house.find_children("*","CollisionObject3D",true,false).is_empty(),"No baked gameplay blocker on "+TIERS[i])
		if paint:
			var original: StandardMaterial3D = paint.mesh.surface_get_material(0)
			var unique_material:=original.duplicate() as StandardMaterial3D
			unique_material.albedo_color=Color(PAINT[i])
			paint.set_surface_override_material(0,unique_material)
			_check(original.albedo_color!=unique_material.albedo_color and not (house.get_node("Glazing") as MeshInstance3D).get_surface_override_material(0),"Paint override changes only instance siding")
		_check_swing(house,front,SIZE[i])
		house.position.x=[-10.8,0.0,11.8][i]
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		root.msaa_3d=Viewport.MSAA_4X
		var camera:=Camera3D.new()
		set_node.add_child(camera)
		camera.position=Vector3(9.5,10.3,28.0)
		camera.look_at(Vector3(.3,2.6,.7))
		camera.make_current()
		camera.fov=47
		for i in 3: await RenderingServer.frame_post_draw
		var file:="user://willowbrook-house-art.png"
		_check(root.get_texture().get_image().save_png(file)==OK,"Three-tier house art screenshot")
		print(ProjectSettings.globalize_path(file))
	print("Willowbrook three-tier facade assets: ",failures," failures")
	quit(failures)

func _check_swing(house: Node3D, front: MeshInstance3D, size: Vector3) -> void:
	var materials := PackedStringArray()
	for index in front.mesh.get_surface_count():
		materials.append(front.mesh.surface_get_material(index).resource_name)
	_check("window glass" in materials and "bronze" in materials,"Door panes and knob travel with the leaf")
	var shell := Node3D.new()
	house.get_parent().add_child(shell)
	house.reparent(shell)
	var wall := StaticBody3D.new()
	wall.name = "HouseWalls"
	shell.add_child(wall)
	var collider := CollisionShape3D.new()
	var original := BoxShape3D.new()
	original.size = Vector3(size.x*.88,3.2,size.z-1.)
	collider.shape = original
	wall.add_child(collider)
	wall.position = Vector3(0,1.6,-.27)
	var frame := preload("res://game/interiors/walk_door.gd").new()
	shell.add_child(frame)
	var closed := front.global_transform
	frame.setup_home(house,true)
	_check(front.global_transform.is_equal_approx(closed),"Binding preserves the imported door position")
	_check(collider.shape!=original and wall.get_child_count()==3,"Stoop recess leaves the shared collider intact")
	frame.swing(1.)
	_check(frame.stop.disabled and not front.global_transform.is_equal_approx(closed),"The original leaf swings clear")
	for part in ["Glazing","DoorHardware","FacadeTrim"]:
		_check(house.has_node(part),"Fixed trim, windows and lamps stay on the house")
	frame.swing(0.)
	_check(not frame.stop.disabled and front.global_transform.is_equal_approx(closed),"Closing restores the original door and barrier")


func _check(ok: bool,msg: String) -> void:
	if not ok:
		failures+=1
		push_error(msg)

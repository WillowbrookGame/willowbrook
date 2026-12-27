extends Node3D
const ART := preload("res://game/scuba/aquarium_art.gd")
const WATER := preload("res://game/scuba/aquarium_water.gdshader")
const FISH := [
	preload("res://game/fish_art/Clownfish.glb"),
	preload("res://game/fish_art/BlueTang.glb"),
	preload("res://game/fish_art/ButterflyFish.glb"),
	preload("res://game/fish_art/CoralGrouper.glb"),
	preload("res://game/fish_art/ParrotFish.glb")]
static var _cabinet: ArrayMesh
var fish: Array[Node3D] = []
var _bubbles: Array[Node3D] = []
var _haul := MeshInstance3D.new()
var count := -1
var _time := 0.0
var _food := 0.0
var _flakes: Array[Node3D] = []

var storm_log:=0
var finds: Dictionary={}

var backdrop:=ShaderMaterial.new()

static func install_view(stage: SubViewportContainer,tank: Node3D) -> void:
	stage.stretch=true
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	stage.add_child(view)
	view.add_child(tank)
	var cam := Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.size=4.31
	cam.position=Vector3(0,1.4,5)
	cam.rotation_degrees.x=-2.2
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("#dcf5ff")
	cam.environment.ambient_light_energy=.92
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-27,0)
	sun.light_energy=.85
	view.add_child(sun)

func decorate(mask: int) -> void:
	storm_log=mask
	for i in 4:
		if mask&(1<<i) and not finds.has(i):
			var piece:=_part(preload("res://game/scuba/storm_art.gd").new().prize(i),Vector3((i-1.5)*.69,.706,.31))
			piece.scale=Vector3.ONE*.32
			finds[i]=piece
		if finds.has(i): finds[i].visible=bool(mask&(1<<i))

func near_front(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x)<2.18 and p.z>.5 and p.z<2.22

func _part(shape: Mesh, at: Vector3, mat: Material = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh=shape
	part.position=at
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mat!=null: part.material_override=mat
	add_child(part)
	return part

func _ready() -> void:
	if _cabinet==null: _cabinet=ART.new().frame()
	_part(_cabinet,Vector3.ZERO)
	var water := QuadMesh.new()
	water.size=Vector2(3.9,1.82)
	backdrop.shader=WATER
	_part(water,Vector3(0,1.4,-.5),backdrop)
	var glass := StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color(.28,.97,1,.064)
	_part(water,Vector3(0,1.4,.525),glass)
	var signboard := Label3D.new()
	signboard.text="R E E F    A Q U A R I U M"
	signboard.font_size=54
	signboard.pixel_size=.00254
	signboard.modulate=Color("#ffe39d")
	signboard.outline_size=0
	signboard.position=Vector3(0,.26,.608)
	add_child(signboard)
	var globe := SphereMesh.new()
	globe.radius=.018
	globe.height=.036
	globe.radial_segments=8
	globe.rings=4
	var pearl := glass.duplicate() as StandardMaterial3D
	pearl.albedo_color=Color(.7,1,1,.52)
	for i in 18:
		_bubbles.append(_part(globe,Vector3.ZERO,pearl))
	var food := StandardMaterial3D.new()
	food.albedo_color=Color("#ffad53")
	food.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 8:
		var flake := _part(globe,Vector3.ZERO,food)
		flake.hide()
		_flakes.append(flake)
	add_child(_haul)
	_haul.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func fill(done: int) -> void:
	if count==done: return
	count=done
	_haul.mesh=ART.new().salvage(done) if done>0 else null
	_school(range(mini(done,15)))

func _school(indices: Array) -> void:
	for actor in fish: actor.free()
	fish.clear()
	for i in indices.size():
		var species:=int(indices[i])
		var actor := FISH[species%5].instantiate() as Node3D
		add_child(actor)
		actor.scale=Vector3.ONE*(.51 if species<5 else .31)
		var animator := actor.get_node("AnimationPlayer") as AnimationPlayer
		animator.play("Swim")
		animator.speed_scale=.86+i%4*.115
		animator.seek(fmod(i*.37,animator.current_animation_length),true)
		for mesh in actor.find_children("*","MeshInstance3D",true,false):
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fish.append(actor)
	_process(0)

func feed() -> void:
	_food=4.8

func _process(dt: float) -> void:
	_time+=dt
	_food=maxf(0,_food-dt)
	for i in _bubbles.size():
		var t := fmod(_time*.21+i*.383,1.0)
		_bubbles[i].position=Vector3((-1.46 if i%2 else 1.53)+.06*sin(t*15+i),.73+1.49*t,.12+.16*sin(i*1.55))
		_bubbles[i].scale=Vector3.ONE*(.35+.79*t)
	for i in _flakes.size():
		var age := 4.8-_food-.14*i
		_flakes[i].visible=age>=0 and age<2.8
		if _flakes[i].visible: _flakes[i].position=Vector3(.34*sin(i*7.8)+.035*sin(age*4),2.21-.21*age,.12*cos(i*5.6))
	var hunger := smoothstep(0,1.5,_food)*(1.0-smoothstep(3.5,4.8,_food))
	for i in fish.size():
		var a := _time*(.53+.026*(i%5))+i*2.37+1.6
		var x := lerpf(1.35-i%3*.084,.92,hunger)
		var y := lerpf(1.3+.17*(i%5),1.75+.215*sin(2.0*i),hunger)
		fish[i].position=Vector3(x*cos(a),y+.086*sin(2*a+i),.204*sin(a)+.04)
		fish[i].rotation=Vector3(-.08*cos(2*a+i),atan2(-x*sin(a),.204*cos(a)),.05*sin(a))

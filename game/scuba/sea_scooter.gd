extends Node3D
const ART = preload("res://game/scuba/scooter_art.gd")
var motors: Array[Node3D] = []
var wakes: Array[CPUParticles3D] = []
var spin := 0.0

func _init(paint:=0) -> void:
	name="SeaScooter"
	if ART.hull_mesh==null:
		ART.hull_mesh=ART.new().hull()
		ART.rotor_mesh=ART.new().rotor()
	if paint!=0 and not ART.paints.has(paint): ART.paints[paint]=ART.new().hull(paint)
	_part(ART.paints.get(paint,ART.hull_mesh))
	for signum in [-1,1]:
		var rotor := _part(ART.rotor_mesh)
		rotor.position=Vector3(signum*.88,0,.14)
		motors.append(rotor)
	set_process(false)

func _part(shape: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh=shape
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece

func drive(moving: bool,boost: bool) -> void:
	spin=30.0 if boost else (14.0 if moving else 1.2)
	set_process(true)
	if moving and wakes.is_empty():
		for rotor in motors:
			var jet := CPUParticles3D.new()
			var bead := SphereMesh.new()
			bead.radial_segments=5
			bead.rings=2
			bead.radius=.033
			bead.height=.066
			var mat := StandardMaterial3D.new()
			mat.albedo_color=Color("#a8ffff")
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			bead.material=mat
			jet.mesh=bead
			jet.amount=26
			jet.lifetime=.34
			jet.direction=Vector3.FORWARD
			jet.gravity=Vector3.UP*3
			jet.spread=19
			jet.initial_velocity_min=1
			jet.initial_velocity_max=3
			jet.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
			jet.emission_sphere_radius=.16
			jet.position=rotor.position+Vector3.FORWARD*.2
			jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(jet)
			wakes.append(jet)
	for jet in wakes:
		jet.emitting=moving
		jet.scale_amount_max=1.45 if boost else .72
		jet.scale_amount_min=.28
		jet.lifetime=.34 if boost else .18

func _process(dt: float) -> void:
	motors[0].rotate_z(dt*spin)
	motors[1].rotate_z(-dt*spin)

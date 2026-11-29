extends RigidBody3D
## A visible world prop with an owner. The preview binds ownership to the
## player node; a future park session must bind it to authority-side identity.
const BOARD := preload("res://game/skatepark/board/starter_skateboard.tscn")
const RAGDOLL := preload("res://game/skatepark/skate_ragdoll.gd")
const PICKUP_RANGE := 1.45
const VISUAL_SCALE := 1.18
var _owner_id := 0
var _claimed := false

func _init() -> void:
	mass = 1.45
	collision_layer = 0
	continuous_cd = true
	linear_damp = 0.74
	angular_damp = 0.85
	var material := PhysicsMaterial.new()
	material.friction = 0.67
	material.bounce = 0.40
	physics_material_override = material
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.34, 0.14, 1.03)
	var hull := CollisionShape3D.new()
	hull.shape = shape
	add_child(hull)
	var visual := BOARD.instantiate() as Node3D
	visual.scale = Vector3.ONE * VISUAL_SCALE
	visual.position.y = -0.07
	add_child(visual)

func drop(world: Node3D, owner_player: CharacterBody3D, at: Transform3D, launch: Vector3, spin: Vector3) -> void:
	_owner_id = owner_player.get_instance_id()
	collision_mask = owner_player.collision_mask
	world.add_child(self)
	global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	add_collision_exception_with(owner_player)
	linear_velocity = launch
	angular_velocity = spin

func drop_from_impact(world: Node3D, player: CharacterBody3D, at: Transform3D, impact: Vector3, normal: Vector3, turn: Vector3, direction: Vector3) -> void:
	var compression := minf(impact.dot(normal), 0.0)
	var tangent := (impact - normal * compression).slide(Vector3.UP)
	var side := direction.cross(Vector3.UP)
	var speed := RAGDOLL.soft_limit(tangent.length() * 0.9, 5.8, 8.2)
	var lift := clampf(1.25 - compression * 0.11, 1.25, 2.4)
	at.origin = player.global_position + Vector3.UP * 0.27 + normal * 0.18
	var launch := direction * speed + side * (0.5 + 0.1 * speed) + Vector3.UP * lift
	var spin := turn * 0.65 + side * (3.0 + 0.35 * speed)
	drop(world, player, at, launch, spin)

func can_pick_up(requester: CharacterBody3D) -> bool:
	return not _claimed and is_instance_valid(requester) and requester.get_instance_id() == _owner_id and requester.is_on_floor() and requester.global_position.distance_to(global_position) <= PICKUP_RANGE

func try_pick_up(requester: CharacterBody3D) -> bool:
	if not can_pick_up(requester):
		return false
	var q := PhysicsRayQueryParameters3D.create(requester.global_position + Vector3.UP * 0.72, global_position)
	q.exclude = [requester.get_rid(), get_rid()]
	q.collision_mask = collision_mask
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	_claimed = true
	queue_free()
	return true

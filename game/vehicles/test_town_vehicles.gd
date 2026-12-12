extends SceneTree

const VEHICLES = preload("res://game/vehicles/town_vehicles.gd")
const PLAYER = preload("res://game/player.gd")
const SCOOTER_VISUAL = preload("res://game/vehicles/scooter_visual.gd")
const STANCE = preload("res://game/vehicles/scooter_rider.gd")
const SESSION = preload("res://game/network/session.gd")

class Wallet extends Node3D:
	var profile := {"stars":120,"fish":["goldfish"]}
	var allow_commit := true
	var vehicle_view: Node
	func car_for_peer(id: String) -> CharacterBody3D:
		return vehicle_view.rendered_car(id)
	func scooter_for_peer(id: String) -> CharacterBody3D:
		return vehicle_view.rendered_scooter(id)
	func profile_snapshot() -> Dictionary:
		return profile.duplicate(true)
	func profile_commit(next: Dictionary) -> bool:
		if not allow_commit:
			return false
		profile = next.duplicate(true)
		return true
	func _reset_input_context() -> void:
		pass

class VehicleFeed extends Node:
	var rows: Array[Dictionary] = []
	var own: Variant
	func town_vehicle_state() -> Dictionary:
		return {"rows": rows, "self": own}


var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var wallet := Wallet.new()
	root.add_child(wallet)
	var world := Node3D.new()
	wallet.add_child(world)
	var body := PLAYER.new()
	body.world_bounds = Vector2(80,62)
	world.add_child(body)
	var avatar := Node3D.new()
	body.add_child(avatar)
	var hud := CanvasLayer.new()
	world.add_child(hud)
	var module := VEHICLES.new()
	world.add_child(module)
	module.setup(wallet,body,avatar,hud)
	module.set_physics_process(false)
	await physics_frame
	_check(module.parked.size()==3,"Three shared scooters are staged in town")
	for slot in 3:
		var parked_scooter := module.parked[slot] as CharacterBody3D
		var art := parked_scooter.get_node_or_null("ScooterVisual") as SCOOTER_VISUAL
		_check(art!=null and art.paint_index==slot,"Parked scooter has stable bay palette")
		_check((parked_scooter.get_node("VehicleCollision").shape as BoxShape3D).size==Vector3(.46,.64,1.16),"Scooter collider stays exact")
		if art == null: continue
		var surfaces := 0
		var triangles := 0
		var tinted := false
		for piece: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
			surfaces += piece.mesh.get_surface_count()
			for surface in piece.mesh.get_surface_count():
				triangles += piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size()/3
				var tint := piece.get_surface_override_material(surface) as StandardMaterial3D
				tinted = tinted or (tint!=null and tint.albedo_color.is_equal_approx(SCOOTER_VISUAL.PALETTES[slot]))
		_check(surfaces==4 and triangles<=2700 and tinted,"Scooter uses the shared four-surface budget and paints only the accent")
	_check(VEHICLES.is_vehicle_ground(Vector3(-20,0,8.6)) and not VEHICLES.is_vehicle_ground(Vector3(-28,0,8)),"Scooter bay can connect to the road, not the lawn")
	_check(VEHICLES.is_vehicle_ground(Vector3(61.8,0,6)) and not VEHICLES.is_vehicle_ground(Vector3(62.4,0,6)),"East paved driveway allowed, neighboring lawn blocked")
	_check(VEHICLES.is_vehicle_ground(Vector3(-61.8,0,6)) and not VEHICLES.is_vehicle_ground(Vector3(-62.4,0,6)),"West paved driveway allowed, neighboring lawn blocked")
	_check((body.collision_mask & VEHICLES.VEHICLE_LAYER) != 0,"Town pedestrians include the parked vehicle collision layer")
	body.position = Vector3(-20,0.1,4.7)
	_check(module.interaction_prompt()=="Ride Scooter" and module.interact() and module.is_driving(),"Scooter boards through the interaction")
	_check(not body.is_physics_processing() and body.movement_locked and body.jump_buffer==0 and body.collision_mask==0,"Driving pauses on-foot movement and ignores the mounted vehicle")
	var scooter: CharacterBody3D = module.driven
	var scooter_visual := scooter.get_node("ScooterVisual")
	var front_spin := scooter.find_child("SpinFront",true,false) as Node3D
	var rear_spin := scooter.find_child("SpinRear",true,false) as Node3D
	_check(front_spin != null and rear_spin != null,"Two authored axle pivots")
	var scooter_start := scooter.position
	for i in 13:
		module.step_drive(1.0,0.0,0.1)
	_check(scooter.position.z > scooter_start.z+3.0 and body.position.z==scooter.position.z,"Scooter drives forward out of bay with player following")
	_check(front_spin!=null and rear_spin!=null and not is_zero_approx(front_spin.rotation.x) and is_equal_approx(front_spin.rotation.x,rear_spin.rotation.x),"Both wheels spin at the authored radius")
	_check(scooter.get_node("ScooterVisual")==scooter_visual,"Mounting retains the parked art")
	_check(module.interact() and module.is_driving(),"Can't dismount while moving")

	for i in 16:
		module.step_drive(0.0,0.0,0.1)
	scooter.position = Vector3(-20,0.08,5)
	_check(module.interact() and not module.is_driving() and body.is_physics_processing() and not body.movement_locked,"Stopping lets the rider dismount")
	_check(module.in_scooter_bay(scooter.position) and wallet.profile.stars==120 and (body.collision_mask & VEHICLES.VEHICLE_LAYER) != 0,"Returning scooter restores walking collision and parks it for free")
	body.position = VEHICLES.LOT
	_check(module.interaction_prompt()=="Shop at Willow Wheels" and module.interact() and module.is_modal_open(),"Willow Wheels opens the car offer")
	wallet.allow_commit = false
	module.purchase.pressed.emit()
	_check(wallet.profile.stars==120 and module.owned_car==null,"Failed purchase doesn't debit or spawn a car")
	wallet.allow_commit = true
	module.purchase.pressed.emit()
	_check(wallet.profile.stars==90 and wallet.profile.ownedCar.tier==0 and wallet.profile.fish.size()==1 and module.owned_car!=null,"30-star purchase atomically persists vehicle and stars")
	var car: CharacterBody3D = module.owned_car
	var visual := car.get_node_or_null("CarVisual") as Node3D
	var hub := car.find_child("SpinFL", true, false) as Node3D
	_check(visual != null and hub != null, "Starter car imports the authored model and wheel pivots")
	_check((car.get_node("VehicleCollision").shape as BoxShape3D).size == Vector3(1.9,1.03,3.62), "Vehicle collider is unchanged")
	body.position = car.position + Vector3(0,0,1.3)
	_check(module.interaction_prompt()=="Drive My Car" and module.interact() and module.vehicle_sitting() and avatar.visible,"Purchased car becomes drivable with a visible seated driver")
	var start := car.position
	for i in 10:
		module.step_drive(1.0,0.0,0.1)
	_check(car.position.x < start.x-2.0,"Car drives along its road")
	_check(hub != null and not is_zero_approx(hub.rotation.x), "Native drive spins the same parked car's wheels")
	_check(car.get_node_or_null("CarVisual") == visual, "Mounting does not replace starter art")
	_check(body.global_position.is_equal_approx(car.to_global(VEHICLES.car_seat_offset("driver"))), "Native driver follows the visible seat")
	for i in 28:
		module.step_drive(0.0,0.0,0.1)
	var parked_at := car.position
	_check(module.interact() and not module.is_driving() and avatar.visible and not module.vehicle_sitting(),"Car can park and driver gets out visibly")
	_check(is_equal_approx(float(wallet.profile.ownedCar.x),parked_at.x),"Parking persists the car position")
	body.position = VEHICLES.LOT
	module.interact()
	module.purchase.pressed.emit()
	_check(wallet.profile.stars==30 and wallet.profile.ownedCar.tier==1 and is_equal_approx(module.owned_car.position.x,parked_at.x),"Upgrade charges 60 stars and keeps the parking spot")
	module.queue_free()
	await process_frame
	var reloaded := VEHICLES.new()
	world.add_child(reloaded)
	reloaded.setup(wallet,body,avatar,hud)
	_check(reloaded.owned_car.get_meta("tier")==1 and is_equal_approx(reloaded.owned_car.position.x,parked_at.x),"Reload reconstructs car and parked position")
	body.position = VEHICLES.LOT
	wallet.profile.stars = 150
	_check(reloaded.interact(), "Convertible owner can open the final upgrade")
	reloaded.purchase.pressed.emit()
	_check(wallet.profile.stars==50 and wallet.profile.ownedCar.tier==2 and is_equal_approx(reloaded.owned_car.position.x,parked_at.x), "Sporty upgrade costs 100 Stars and retains the parking spot")
	var sporty: CharacterBody3D = reloaded.owned_car
	var sporty_art := sporty.get_node("CarVisual")
	_check(sporty_art.model.resource_path.ends_with("town-sporty.glb"), "Sporty upgrade uses its authored model")
	body.position = sporty.position + Vector3(0,0,1.3)
	_check(reloaded.interact() and reloaded.vehicle_sitting() and avatar.visible, "Sporty driver is visible on entry")
	reloaded.step_drive(1.0,0.0,0.1)
	_check(sporty.get_node("CarVisual") == sporty_art and avatar.visible, "Sporty driver and mesh remain visible during motion")
	reloaded.speed = 0.0
	_check(reloaded.interact() and not reloaded.is_driving() and avatar.visible, "Sporty driver exits normally")
	var feed := VehicleFeed.new()
	world.add_child(feed)
	reloaded._shared = feed
	feed.rows = [
		{"id":"starter", "kind":"car", "tier":0, "x":19.0, "z":11.0, "yaw":0.0, "speed":0.0},
		{"id":"convertible", "kind":"car", "tier":1, "x":23.0, "z":11.0, "yaw":0.0, "speed":0.0},
		{"id":"sport", "kind":"car", "tier":2, "x":27.0, "z":11.0, "yaw":0.0, "speed":0.0}
	]
	reloaded._sync_shared(0.1)
	var parked_sport_visual: Node3D = reloaded.rendered_car("sport").get_node("CarVisual")
	var observed: CharacterBody3D = reloaded._shared_bodies["starter"]
	var parked_visual := observed.get_node_or_null("CarVisual") as Node3D
	var front := observed.find_child("SteerFL", true, false) as Node3D
	var remote_hub := observed.find_child("SpinFL", true, false) as Node3D
	_check(parked_visual != null and front != null and remote_hub != null, "Shared parked starter uses the wheel rig")
	feed.rows[0].merge({"driver": {}, "passenger": {}, "z":10.5, "yaw":-0.15}, true)
	feed.rows[1]["driver"] = {}
	feed.rows[2]["driver"] = {}
	reloaded._sync_shared(0.1)
	_check(parked_visual != null and parked_visual.visible and observed.get_node_or_null("OpenCabin") == null, "Observed occupied starter stays in its parked art")
	_check(remote_hub != null and remote_hub.rotation.x < 0.0 and front != null and front.rotation.y < 0.0, "Observed forward turn animates both wheel axes")
	var convertible := reloaded.rendered_car("convertible")
	var drop_top: Node3D = convertible.get_node_or_null("CarVisual")
	_check(reloaded.rendered_car("starter") == observed and drop_top != null and drop_top.visible and convertible.get_node_or_null("OpenCabin") == null, "Convertible keeps its authored art when occupied")
	_check(reloaded.rendered_car("sport").get_node("CarVisual") == parked_sport_visual and parked_sport_visual.visible and reloaded.rendered_car("sport").get_node_or_null("OpenCabin") == null, "Sporty keeps the same art when someone boards")
	for car_id in ["convertible", "starter", "sport"]:
		var shared_car := reloaded.rendered_car(car_id)
		for seat in ["driver", "passenger"]:
			feed.own = {"car": car_id, "seat": seat}
			reloaded._sync_shared(0.1)
			_check(avatar.visible and reloaded.vehicle_sitting() and body.global_position.is_equal_approx(shared_car.to_global(VEHICLES.car_seat_offset(seat))), "Shared %s %s remains visible in the correct seat" % [car_id,seat])
			feed.own = null
			reloaded._sync_shared(0.1)
			_check(avatar.visible and not reloaded.vehicle_sitting(), "Exiting the shared car restores standing")
	if remote_hub != null:
		var roll := remote_hub.rotation.x
		feed.rows[0].merge({"driver": null, "passenger": null, "z":22.0}, true)
		reloaded._sync_shared(0.1)
		_check(is_equal_approx(remote_hub.rotation.x, roll), "Parking recall snap does not spin the wheels")
	wallet.vehicle_view = reloaded
	var observer := SESSION.new()
	world.add_child(observer)
	observer.zone = "town"
	observer._bound = wallet
	observer._ghost_root = Node3D.new()
	world.add_child(observer._ghost_root)
	for car_id in ["starter", "convertible", "sport"]:
		var watched := reloaded.rendered_car(car_id)
		observer.rows = {
			21: {"position":Vector3.ZERO,"yaw":0.0,"grounded":true,"moving":false,"alias":"Driver","vehicleSeat":true,"carRide":car_id,"carSeat":"driver"},
			22: {"position":Vector3.ZERO,"yaw":0.0,"grounded":true,"moving":false,"alias":"Guest","character":"female-a","vehicleSeat":true,"carRide":car_id,"carSeat":"passenger"}
		}
		observer._draw_ghosts(0.1)
		var driver_model: Node3D = observer._ghosts[21].model
		var guest_model: Node3D = observer._ghosts[22].model
		_check(driver_model.visible and guest_model.visible and driver_model.global_position.distance_to(guest_model.global_position) > 0.6, "An observer sees both %s riders at separate seats" % car_id)
		watched.position += Vector3(-.3,0,.1)
		watched.rotation.y += 0.2
		observer._draw_ghosts(0.1)
		_check(guest_model.global_position.is_equal_approx(watched.to_global(Vector3(.34,.58,.06))), "Observed passenger follows the rendered car through a turn")
		observer.rows[22].merge({"carRide":"","vehicleSeat":false},true)
		observer._draw_ghosts(0.1)
		_check(guest_model.position.is_zero_approx() and guest_model.scale.is_equal_approx(Vector3.ONE*2.5), "Observer restores walking model when passenger exits")
	# Test the same browser snapshot-to-model path with two player presets and out-of-order rows.
	for slot in [2,0,1]:
		feed.rows.append({"id":"s%d"%slot,"kind":"scooter","tier":0,"x":-22.0+2.0*slot,"z":3.5,"yaw":PI,"speed":0.0,"driver":null})
	reloaded._sync_shared(0.1)
	for slot in 3:
		_check(reloaded.rendered_scooter("s%d"%slot).get_node("ScooterVisual").paint_index==slot,"Shared palette does not depend on row order")
	var shared_scooter := reloaded.rendered_scooter("s2")
	var shared_art := shared_scooter.get_node("ScooterVisual")
	var model_wheel := shared_scooter.find_child("SpinFront",true,false) as Node3D
	for character in ["male-c","female-a"]:
		observer.rows = {
			23: {"position":shared_scooter.position,"yaw":PI,"grounded":true,"moving":true,"alias":"Rider","character":character,"vehicleSeat":true,"scooterRide":"s2"}
		}
		observer._draw_ghosts(0.1)
		var rider: Node3D = observer._ghosts[23].model
		_check(rider.has_meta(STANCE.ACTIVE) and rider.global_position.is_equal_approx(shared_scooter.to_global(STANCE.STAND)),"Observer sees %s with boots on the deck"%character)
		var rig := STANCE._rig(rider)
		_check(rig!=null and rig.get_bone_pose_rotation(rig.find_bone("arm-left"))!=Quaternion.IDENTITY,"Observer sees %s reaching the grips"%character)
		feed.rows[3]["z"] += 0.4
		feed.rows[3]["yaw"] -= 0.1
		feed.rows[3]["driver"] = 23
		var last_roll := model_wheel.rotation.x
		reloaded._sync_shared(0.1)
		observer._draw_ghosts(0.1)
		_check(shared_scooter.get_node("ScooterVisual")==shared_art and not is_equal_approx(last_roll,model_wheel.rotation.x),"Observer sees forward wheel roll without changing art")
		_check(rider.global_position.is_equal_approx(shared_scooter.to_global(STANCE.STAND)),"Observer sees %s follow through the turn"%character)
		observer.rows[23]["scooterRide"]=""
		observer.rows[23]["vehicleSeat"]=false
		observer._draw_ghosts(0.1)
		_check(not rider.has_meta(STANCE.ACTIVE) and rider.position.is_zero_approx(),"Observer sees %s dismount and regain standing animation"%character)
	var parked_roll := model_wheel.rotation.x
	feed.rows[3]["z"] = 15.0
	reloaded._sync_shared(0.1)
	_check(is_equal_approx(parked_roll,model_wheel.rotation.x),"A snapped scooter return does not spin the wheels")
	print("Town vehicle checks: ", failures, " failures")
	quit(failures)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


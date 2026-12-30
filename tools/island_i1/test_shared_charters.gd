extends SceneTree

## Run headless in the staged Web project with the island travel assets.
var passed := false

func _initialize():
	watchdog()
	check.call_deferred()

func watchdog():
	for i in 12: await process_frame
	if not passed: quit(1)


func check():
	var a=load("res://game/shared_beach.gd").new()
	root.add_child(a)
	a.body=CharacterBody3D.new()
	a.add_child(a.body)
	a.region=Node3D.new()
	a.add_child(a.region)
	a.field=load("res://ocean_field.gd").new()
	a.field.setup({})
	a.region.transform=a.field.frame
	a.phase="deck"
	a.body.global_position=Vector3(-28,.36,284)
	var one={"id":7,"x":-24.,"z":284.,"yaw":.76}
	var two={"id":8,"x":-35.,"z":284.,"yaw":1.18}
	var three={"id":9,"x":-9.,"z":284.,"yaw":2.24}
	var packet={"ships":[one,two,three],"riders":[{"boat":7,"seat":1,"character":"female-b","suit":"00000"},{"boat":7,"seat":2,"character":"male-a"}],"tick":21}
	# Web snapshots deserialize seat numbers as floats.
	packet.riders=JSON.parse_string(JSON.stringify(packet.riders))
	assert(typeof(packet.riders[0].seat)==TYPE_FLOAT)
	a._surface_traffic(packet)
	await process_frame
	await process_frame
	await process_frame
	var first=a.charters[7]
	var other=a.charters[8]
	assert(a.charters.size()==2 and first!=other and first.seats.size()==2)
	assert(first.global_position.distance_to(Vector3(-24,-.646,284))<.002)
	assert(absf(angle_difference(first.global_rotation.y,.76))<.001)
	a.body.position.x=-32.
	packet.tick+=6
	a._surface_traffic(packet)
	assert(first==a.charters[7] and other==a.charters[8])
	assert(a.charters[7].seats.size()==2)
	# Keep our boat when another is closer. The Town body owns
	# the local seat, while the passenger still belongs to the hull.
	packet.aboard=true
	packet.player=4
	packet.craft=7
	packet.riders[0].id=4
	packet.riders[1].id=5
	a.body.position.x=-32.
	packet.tick+=6
	a._surface_traffic(packet)
	assert(first==a.charters[7] and first.seats.size()==1 and first.seats.has(2))
	assert(a.charters.size()==2 and a.charters.has(8))
	packet.aboard=false
	packet.ships=[three,two]
	packet.tick+=6
	a._surface_traffic(packet)
	assert(first==a.charters[9] and other==a.charters[8] and not first.seats)
	packet.ships=[]
	a._surface_traffic(packet)
	assert(not a.charters and a.idle_hulls.size()==2 and not first.visible and not other.visible)
	# No overhead craft below the visibility cutoff, even if a packet survives.
	a._surface_traffic({"tick":40,"ships":[one],"riders":[]})
	a.phase="swim"
	a.point=Vector3(-24,-12.,284)
	await process_frame
	assert(not a.charters[7].visible)
	a.phase="deck"
	var moored := Node3D.new()
	moored.name="Speedboat"
	a.add_child(moored)
	a.town={"ferry_link":{"coast":{"_boats":[moored]}}}
	a.body.position=Vector3(-44.,0,151.)
	var docked={"tick":46,"ships":[{"id":7,"x":-48.,"z":151.,"yaw":PI}],"riders":[]}
	a._surface_traffic(docked)
	assert(not moored.visible)
	a.occluded[moored.get_instance_id()]=moored
	a._sightline(Vector3(30,10,20),Vector3(30,10,25))
	assert(not moored.visible)
	a._traffic(0,[])
	assert(moored.visible)
	passed=true
	print("PASS network seats, local captain exclusion, deck transform, yaw, two seats, changing nearest, two-slot reuse, stale seat removal range exit, depth cutoff and moored hull restoration")
	a.queue_free()
	await process_frame
	quit()

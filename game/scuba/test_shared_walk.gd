extends SceneTree
## Run headless with --script res://game/scuba/test_shared_walk.gd.
const Helm = preload("res://game/scuba/shared_helm.gd")

func _initialize() -> void:
	var helm := Helm.new()
	var foot := Vector3(-1.297,.36,9.411)
	var rider := {"id":2,"port":"reef","foot":{"x":foot.x,"y":foot.y,"z":foot.z}}
	var packet := {"tick":13,"player":2,"port":"reef","aboard":false,"riders":[
		{"id":1,"port":"reef","foot":{"x":0,"y":0,"z":0}},rider]}
	helm.state=packet
	helm.track_foot(packet)
	var locker := Vector3(3,0,24)
	assert(not helm.in_reach("reef",locker,2.6))
	# Replay the original unrecoverable separation, then simulate a link
	# pause with an unchanged tick. Holding forward cannot outrun the host.
	var ahead := Vector3(2.995,.36,22.137)
	assert(helm.reconcile_walk("reef",ahead,ahead)==foot)
	var pos := foot
	for i in 180:
		pos=helm.reconcile_walk("reef",pos,pos+Vector3.BACK*.07)
	assert(pos.z>foot.z+2 and pos.z<foot.z+4)
	assert(helm.reconcile_walk("reef",pos,pos-Vector3.BACK*.1).z<pos.z)
	# A fresh accepted point resets the stall timer. An unchanged one
	# eventually pulls a rejected walk back to the last accepted position.
	packet.tick+=59
	rider.foot.z=pos.z
	helm.track_foot(packet)
	var next := pos+Vector3.BACK*.2
	assert(helm.reconcile_walk("reef",pos,next)==next)
	packet.tick+=3
	helm.track_foot(packet)
	assert(helm.reconcile_walk("reef",next,next)==next)
	packet.tick+=57
	helm.track_foot(packet)
	assert(helm.reconcile_walk("reef",next,next)==pos)
	rider.foot={"x":ahead.x,"y":ahead.y,"z":ahead.z}
	helm.track_foot(packet)
	assert(helm.in_reach("reef",locker,2.6))
	assert(not helm.in_reach("lantern",locker,2.6))
	packet.aboard=true
	helm.track_foot(packet)
	assert(not helm.in_reach("reef",locker,2.6))
	packet.aboard=false
	rider.rest={"kind":"swim"}
	helm.track_foot(packet)
	assert(not helm.in_reach("reef",locker,2.6))
	rider.erase("rest")
	for port in ["snow","lantern"]:
		packet.port=port
		rider.port=port
		helm.track_foot(packet)
		assert(helm.reconcile_walk(port,ahead,ahead+Vector3.BACK*11)==ahead)
		assert(helm.reconcile_walk(port,ahead,ahead+Vector3.BACK)==ahead+Vector3.BACK)
	helm.free()
	print("PASS shared pier walk and locker range")
	quit()

extends "res://ocean_pickup.gd"
## Shared camera adapter for the same server pickup tickets and rescue menu.
## Never predict departure, change seats, or commit a landing locally.
var shore
var jump: Button
var armed := ""
var expires := 0
var requested := 0
var departed := false
var near_boat := false
var in_channel := false
var other_docks: Array[Vector2] = []
var from := Vector3.ZERO
var origin := Transform3D.IDENTITY
var elapsed := 0.
var tender: Node3D
var peers := {}
var peer_targets := {}

func attach(driver) -> void:
	shore=driver
	setup(shore.link)
	for port in preload("res://voyage_ports.json").data.islands:
		if port.id not in ["home","reef","lantern"] and port.has("dock"):
			other_docks.append(Vector2(port.dock[0],port.dock[1]))
	jump=shore._button("Jump in",-156.)
	jump.offset_left=-259.
	jump.hide()
	jump.pressed.connect(_jump)

func _exit_tree() -> void:
	if is_instance_valid(tender): tender.queue_free()
	for boat in peers.values():
		if is_instance_valid(boat): boat.queue_free()
	if is_instance_valid(jump): jump.queue_free()

func _jump_key() -> String:
	if shore.phase!="helm" or not shore.helm or shore.helm.elapsed<.75: return ""
	var s: Dictionary=shore.helm.state
	if not s.get("jump",0) or s.pending or s.adrift or shore.helm.prompt(): return ""
	if s.helm and absf(s.boat.speed)>.1: return ""
	# Keep jumps in surveyed water with a reachable rescue port.
	if not _channel(Vector3(s.boat.x,0,s.boat.z),5.): return ""
	return "%s/%s/%s"%[s.craft,s.jump,s.helm]

func _channel(p: Vector3, margin: float) -> bool:
	if p.z<118.+margin or not shore.shared_water(p,margin): return false
	# A rescue must finish on a shore already handled by this camera.
	var here := Vector2(p.x,p.z)
	var gap := here.distance_to(Vector2(shore.offshore.x,shore.offshore.z))
	if not shore.key_port.is_empty():
		gap=minf(gap,here.distance_to(Vector2(shore.key_origin.x,shore.key_origin.z)))
	for dock in other_docks:
		if here.distance_to(dock)<=gap+margin*2.: return false
	return true

func _at_island_ladder() -> bool:
	if shore.phase=="snow": return shore.helm.state.get("ladder",false) and shore.snow.foot.distance_to(shore.snow.PIER)<3.4
	return shore.phase=="key" and shore.helm.state.get("ladder",false) and shore.lantern.foot.distance_to(Vector3(0,.36,6))<3.4

func land_island() -> void:
	var port=data.get("exit",{}).get("port")
	if port in ["lantern","snow"]:
		_transfer({"action":"land","ticket":data.ticket,"dock":port})

func _jump() -> void:
	if _at_island_ladder() and not shore.town._world_input_blocked():
		shore._send_foot()
		if shore._send("ladder"): shore._wait("key_entry")
		return
	var key := _jump_key()
	if not key or requested>Time.get_ticks_msec() or shore.town._world_input_blocked(): return
	if key!=armed or Time.get_ticks_msec()>expires:
		armed=key
		expires=Time.get_ticks_msec()+2300
		return
	armed=""
	requested=Time.get_ticks_msec()+900
	shore.helm.send("jump",{"side":int(shore.helm.state.jump)})

func handle(event: InputEvent) -> bool:
	if shore.town._world_input_blocked(): return false
	if event is InputEventScreenTouch and event.pressed:
		for b in [jump,primary,cancel,join]:
			if b.is_visible_in_tree() and b.get_global_rect().has_point(event.position):
				shore.fingers[event.index]=0
				b.pressed.emit()
				return true
	if event is InputEventJoypadButton and host.town._gamepad.device>=0 and host.town._gamepad.device!=event.device: return false
	if jump.visible and ((event is InputEventKey and event.physical_keycode==KEY_J and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_LEFT_SHOULDER)):
		_jump()
		return true
	return super.handle(event)

func _choose() -> void:
	if guest and shore.phase=="helm":
		shore.helm.send("inviteSwimmer",{"guest":guest})
	else: super._choose()

func _act(what: String) -> void:
	if not data or shore.phase!="swim" or not visible: return
	confirm=""
	var packet := {"ticket":data.ticket,"action":what,"dock":data.dock}
	if what=="join": packet.invite=data.get("invite",0)
	if what in ["call","cancel"]:
		shore._send("pickup",packet)
	else:
		_transfer(packet)

func _transfer(packet: Dictionary) -> void:
	if shore.phase!="swim" or Time.get_ticks_msec()<requested: return
	shore._pose()
	requested=Time.get_ticks_msec()+600
	if shore.equipped:
		if shore._send("surface",packet): shore._wait("pickup")
	elif packet.get("reboard",false): shore._send("reboard")
	else: shore._send("pickup",packet)

func reboard() -> void:
	if near_boat: _transfer({"reboard":true})

func _start(next: String) -> void:
	var ladder: bool=shore.phase in ["key_entry","key_suit"]
	origin=shore.town.camera.global_transform
	from=shore.body.global_position
	elapsed=0.
	shore.phase=next
	shore.timeout=0
	shore.status.text=""
	shore.fingers.clear()
	shore.up.hide()
	shore.down.hide()
	shore.use_platform.hide()
	shore.helm.reset_controls()
	shore.town._reset_input_context()
	shore.body.active=false
	shore.body.velocity=Vector3.ZERO
	shore.stroke=false
	shore.last_input=Vector3.ZERO
	if next=="splash": shore.town.look_yaw=0. if ladder else shore.helm.follow+PI
	shore.town.look_pitch=-.24
	near_boat=false
	armed=""
	requested=0
	confirm=""

func splash(at: Vector3, geared: bool) -> void:
	_start("splash")
	in_channel=true
	shore.point=at
	shore.equipped=geared
	shore.wading=false
	shore.rescue={}
	if geared: shore._send("watchCharter",{"enabled":true,"crew":true})
	shore._pose()

func overhead(packet: Dictionary) -> void:
	departed=packet.get("departed",false)
	near_boat=shore.rescue.get("reboard",false)

func active(s: Dictionary) -> void:
	if s.aboard:
		near_boat=false
		departed=false
		shore.rescue={}
		return
	var info: Dictionary=s.get("rescue",{})
	near_boat=s.get("boardNear",false)
	departed=s.get("departed",false)
	if info.get("phase")=="riding":
		if shore.phase!="tender":
			shore.prepare_helm()
			_start("tender")
		shore.rescue=info
		shore._surface_traffic(s)
	elif shore.phase=="helm" and info:
		for rider in s.riders:
			if rider.id==s.player and rider.get("rest",{}).get("kind")=="swim":
				splash(shore.offshore+Vector3(rider.rest.x,shore.SEA,rider.rest.z),false)
				break
	elif not info and shore.phase in ["swim","pickup"] and (s.port in ["home","lantern","snow"] or s.has("deck")):
		# Explicit recovery after a missed or blocked tender.
		shore.prepare_helm()
		shore.phase="tender"
		shore.timeout=0
	if not info: shore.rescue={}

func advance(dt: float) -> void:
	elapsed+=dt
	var town=shore.town
	var blend := smoothstep(0.,.66,elapsed)
	var riding: bool=shore.phase=="tender"
	var target: Vector3
	if riding:
		if not tender or not shore.rescue.has("boat"): return
		shore.point=tender.global_position
		target=shore.point+Vector3.UP*.45
		shore.wading=true
		if blend>=1.: town.look_yaw=lerp_angle(town.look_yaw,tender.global_rotation.y+PI,1.-exp(-dt*2.5))
		town.arena_avatar.global_rotation.y=tender.global_rotation.y
	else:
		target=shore.point-Vector3.UP*.87
		if Time.get_ticks_msec()>=shore.next_packet: shore._pose()
	shore.body.global_position=from.lerp(target,blend)+Vector3.UP*sin(PI*blend)*(.35 if riding else 1.05)
	shore._present(dt,false)
	# Keep the camera on its boom as it turns around the rescue boat.
	if not riding: town.camera.global_transform=origin.interpolate_with(town.camera.global_transform,blend)
	if not riding and blend>=1.:
		shore.phase="swim"
		shore.up.visible=shore.equipped
		shore.down.visible=shore.equipped

func _process(dt: float) -> void:
	if not shore: return
	var key := _jump_key()
	if key!=armed or Time.get_ticks_msec()>expires: armed=""
	jump.visible=not key.is_empty() and Time.get_ticks_msec()>=requested
	jump.text="Confirm jump" if armed else "Jump in"
	if _at_island_ladder():
		jump.visible=true
		jump.text="Swim"
		jump.offset_top=-78.
		jump.offset_bottom=-18.
	else:
		jump.offset_top=-156.
		jump.offset_bottom=-96.
	guest=int(shore.helm.state.get("guest",0)) if shore.phase=="helm" else 0
	data=shore.rescue if shore.phase in ["swim","pickup","tender"] else {}
	_update_tender(dt)
	if not (guest or data or (departed and shore.phase=="swim")) or shore.phase=="pickup":
		hide()
		confirm=""
		return
	_draw_offer(null,true,departed,dt)
	if shore.hunt: position.y=maxf(position.y,154.)

func _update_tender(dt: float) -> void:
	if data.has("boat"):
		var b: Dictionary=data.boat
		var p := Vector3(b.x,shore.SEA,b.z)
		var yaw: float=b.yaw
		var riding: bool=shore.phase=="tender"
		if shore.equipped and not riding:
			p=shore.field.frame*Vector3(b.x,0.,b.z)
			yaw+=shore.field.frame.basis.get_euler().y
		if not tender:
			tender=_skiff(self)
			shore.town.shared_world.add_child(tender)
			tender.global_position=p
			tender.global_rotation.y=yaw
		tender.global_position=tender.global_position.lerp(p,minf(1.,dt*17.))
		tender.global_rotation.y=lerp_angle(tender.global_rotation.y,yaw,minf(1.,dt*10.))
	elif tender:
		tender.queue_free()
		tender=null
	for id in peers.keys():
		if not peer_targets.has(id):
			peers[id].queue_free()
			peers.erase(id)
	for id in peer_targets:
		var t: Transform3D=peer_targets[id]
		if not peers.has(id):
			peers[id]=_skiff(self)
			shore.town.shared_world.add_child(peers[id])
			peers[id].global_transform=t
		peers[id].global_transform=peers[id].global_transform.interpolate_with(t,minf(1.,dt*15.))

# The same small tender as the outer voyage without loading its map.
func _part(parent: Node3D, shape: Mesh, p: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh=shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mesh.material_override=mat
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	mesh.position=p
	return mesh

func box(parent: Node3D,p: Vector3,size: Vector3,color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size=size
	return _part(parent,shape,p,color)

func cone(parent: Node3D,p: Vector3,r: float,top: float,h: float,color: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments=8
	shape.top_radius=top
	shape.bottom_radius=r
	shape.height=h
	return _part(parent,shape,p+Vector3.UP*h*.5,color)

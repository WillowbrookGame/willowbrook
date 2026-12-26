extends RefCounted
## Keep the exhibit small. None of the miniature scenery loads with the museum.
const AT := Vector3(3.08,0,6.48)
const PATH := "res://game/tiny/adventure.tscn"

static func unlocked(host: Node) -> bool:
	if OS.has_feature("web"):
		var net := host.get_node_or_null("/root/WillowbrookBrowserSession")
		return net!=null and net.admitted and net.shrink_ray
	return host.profile!=null and (int(host.profile.snapshot().get("tiny",{}).get("bits",0))&4096)!=0

static func enter(host: Node, portable: bool) -> void:
	if host.changing: return
	var tree := host.get_tree()
	var model: Node3D = host.arena_avatar
	var arrival := {"character":model.get_meta("avatar_id"),"style":model.get_meta("style","-----"),"portable":portable}
	if portable: arrival.back={"at":host.player.global_position+Vector3.UP*.05,"yaw":host.look_yaw}
	tree.set_meta("tiny_arrival",arrival)
	var old_size := model.scale
	host.changing = true
	host.player.movement_locked = true
	var beam := host.create_tween()
	beam.tween_property(model,"scale",old_size*1.14,.16)
	beam.tween_property(model,"scale",old_size*.025,.58).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await beam.finished
	if not is_instance_valid(host) or tree.current_scene!=host: return
	await host._change_zone(PATH)
	if is_instance_valid(host) and not host.changing:
		model.scale=old_size
		host.player.movement_locked=false
		tree.remove_meta("tiny_arrival")

static func display(parent: Node3D, at:=AT) -> void:
	var p := preload("res://game/snowbell/shapes.gd").new()
	p.cone(Vector3.ZERO,.23,1.19,1.08,p.INK,24)
	p.cone(Vector3.UP*.23,.08,1.08,1.04,p.MINT,24)
	p.cone(Vector3.UP*.31,.53,1.04,.73,Color("128796"),20)
	p.cone(Vector3.UP*.84,.09,.83,.85,p.GOLD,24)
	for side: int in [-1,1]:
		p.box(Vector3(side*.59,1.21,0),Vector3(.17,.68,.32),p.INK)
		p.ball(Vector3(side*.59,1.51,0),Vector3.ONE*.15,p.RED,8)
	p.hoop(Vector3.UP*1.54,.61,.12,p.GOLD,24)
	p.hoop(Vector3.UP*1.54,.48,.06,p.MINT,24)
	p.ball(Vector3.UP*1.54,Vector3(.33,.33,.28),Color("71ffe4"),14)
	p.ball(Vector3(-.08,1.64,.25),Vector3.ONE*.093,Color.WHITE,8)
	if at==AT: p.box(Vector3(0,2.65,0),Vector3(2.72,.69,.13),p.INK)
	p.put(parent,"PocketRay").position=at
	if at!=AT: return
	preload("res://game/firefly/bugs/glasshouse.gd").plaque(parent,AT+Vector3(0,2.66,.085),"Shrinking Machine",2.62,0.,.0042)

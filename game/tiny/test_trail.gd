extends SceneTree
## 60 Hz, in-memory Willowbrook profile and actual analog input.
const Schema := preload("res://game/network/browser/message_schema.gd")
var g: Node
var bad := 0
var player: CharacterBody3D

func _initialize() -> void: run.call_deferred()

func check(ok: bool,what: String) -> void:
	if not ok:
		bad+=1
		printerr("FAIL ",what," at ",player.position," flags ",g.bits," ride ",g.ride," action ",g.action)
	else: print("OK ",what)

func frames(n: int) -> void:
	for i in n: await physics_frame

func walk(x: float,z: float,jumping:=false,steps:=250,tol:=.35) -> void:
	for i in steps:
		var dp := Vector2(x-player.position.x,z-player.position.z)
		if dp.length()<tol: break
		player.touch_motion=(dp*1.73).limit_length()
		if jumping and player.is_on_floor(): g.jump()
		await physics_frame
	player.touch_motion=Vector2.ZERO

func run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("tiny_arrival",{"character":"female-a","style":"-----"})
	change_scene_to_file("res://game/tiny/adventure.tscn")
	await scene_changed
	g=current_scene
	player=g.player
	await frames(4)
	check(g.hud.page=="intro" and g.session.zone=="tiny" and not player.is_physics_processing(),"Story and family session")
	g.hud.close()
	await frames(10)
	var sample := {"type":"world","zone":"tiny","players":[{"zone":"tiny","x":0,"y":0,"z":0,"yaw":0,"grounded":true,"moving":false,"ride":2,"id":2,"alias":"sky"}],"presence":[],"tiny":{"bits":0,"home":0,"paint":0,"area":0,"failed":false,"giant":{"name":"Visitor","x":20,"z":47,"yaw":1.2,"moving":true}}}
	check(Schema.valid(sample),"Accept a garden friend and a giant")
	sample.players[0].ride=90
	check(not Schema.valid(sample),"Reject unknown rides")
	var session: Node=g.session
	var pal := {"id":2,"alias":"Sky","zone":"tiny","position":Vector3(3,0,3),"area":0,"moving":true,"grounded":true,"ride":1,"yaw":0.}
	var giant := {"giant":true,"name":"Visitor","x":21.,"z":49.,"yaw":0.,"moving":true}
	session._receive_local([giant,pal],[])
	session._draw_ghosts(.02)
	check(g.giant!=null and session._ghosts.has(2) and session._ghosts[2].has("bug"),"Show giant and mounted family visitor")
	pal.ride=7
	pal.position=Vector3(.22,4.,-14.)
	session._receive_local([pal],[])
	session._draw_ghosts(.1)
	check(session._ghosts[2].bug.has_method("attach"),"Remote carriage")
	pal.ride=0
	pal.area=5
	pal.bell=true
	session._receive_local([pal],[])
	session._draw_ghosts(.02)
	check(g.giant==null and session._ghosts.is_empty() and g.invited=="Sky","Filter other areas but keep the invitation")
	session._receive_local([],[])
	g.lite=true
	var rows := {}
	for i in 16: rows[i]={"position":Vector3(0,0,i)}
	check(g.tiny_friends(rows).size()==3,"Lite caps joined visitors")
	await walk(-2,1,false,200,1.73)
	g.interact()
	check(g.ride==1,"Dot")
	for i in 2:
		var seal: Vector3=g.Rail.LESSON[i]
		g.jump()
		await walk(seal.x,seal.z,false,94,.85)
		check(g.world.express.done==i+1,"Dash seal "+str(i))
		await frames(46)
	await walk(6,-12,false,160,1.73)
	g.interact()
	check(g.ride==2,"Pip")
	await walk(7,-18)
	check(g.bits&32!=0,"Leaf")
	await walk(0,-18.4)
	g.jump()
	await frames(123)
	check(g.world.express.done==3,"Leap hoop")
	await walk(-6,-26,false,150,1.88)
	g.interact()
	check(g.ride==3,"Skipper")
	for i in [3,4]:
		var seal: Vector3=g.Rail.LESSON[i]
		for step in 176:
			if g.world.express.done>i: break
			var dp:=seal-player.position
			player.touch_motion=Vector2(dp.x,dp.z).limit_length()
			g.held=dp.y>1.22
			await physics_frame
		check(g.world.express.done>i,"Fly to "+str(i))
	g.held=false
	await walk(1,-39)
	g.interact()
	check(g.silk>=0,"Board carriage")
	var start_y: float=player.position.y
	await frames(21)
	check(player.position.y>=minf(8.,start_y)-.02,"Board without dropping from flight")
	await frames(514)
	check(g.silk<0 and not g.bits&1 and player.position.z> -42,"No steering misses all fireflies")
	g.interact()
	player.touch_motion=Vector2.LEFT
	await frames(535)
	check(g.world.express.caught==3 and g.silk<0 and not g.bits&1,"One-sided steering cannot clear the pond")
	g.interact()
	var rail=g.world.express
	var gap:=0.
	for frame in 551:
		if g.silk>=0:
			if rail.next<5: player.touch_motion=Vector2(g.Rail.SIDE[rail.next],0)
			gap=maxf(gap,(player.position-rail.nest.position).length())
		if frame==122:
			var elapsed: float=g.silk
			g.hud.open("map")
			await frames(17)
			check(elapsed==g.silk,"Map freezes the lift")
			g.hud.close()
		await physics_frame
	check(rail.caught==5 and gap<.09 and player.is_on_floor() and g.bits&1!=0,"Attached all the way to the lily")
	check(g.swarm.trails.is_empty(),"A retry rules out a hatch")
	# Start a second trip at the powered dock. A saved lens must still show
	# on a replay, and a successful crossing should earn the new companion.
	g.visit(0)
	g.world.express.done=5
	g.anchor=g.Rail.BASE+Vector3(0,5.8,1.2)
	g._reset()
	g.interact()
	await frames(18)
	check(player.position.y>5.6 and g.world.items[0].visible,"Flying replay boards smoothly with a visible lens")
	for f in 535:
		var next: int=g.world.express.next
		if next<5: player.touch_motion=Vector2(g.Rail.SIDE[next],0)
		await physics_frame
	check(g.finished and g.swarm.trails==[0] and not g.swarm.hatch(0,player.position),"Perfect replay hatches Sunny once")
	g.visit(1)
	await frames(6)
	for i in 3:
		var p: Vector3=g.world.pads[i]
		await walk(p.x,p.z,true)
		await frames(56)
		if i==1:
			await walk(-7,-16)
			check(g.bits&64!=0,"Collect matches")
	for attempt in 7:
		if g.sugar==7: break
		for i in 3:
			if not g.sugar&(1<<i):
				var p: Vector3=g.world.pads[i]
				await walk(p.x,p.z,true)
				await frames(50)
	await walk(0,-40,true)
	await frames(62)
	check(g.sugar==7 and g.bits&2!=0 and g.bits&64!=0,"Ant queen and supplies")
	g.visit(2)
	await frames(5)
	await walk(0,-13.8,true,630)
	await frames(64)
	check(g.pancakes,"Jump the pancakes")
	await walk(0,-19,false,116)
	await frames(14)
	check(player.velocity.y>1. or player.position.y>1.4,"Jelly bounce")
	await walk(-3,-24,false,235)
	await frames(89)
	g.interact()
	check(g.ride==4,"Bottle cap")
	await walk(0,-29,false,200,.86)
	await walk(4.9,-34,false,200,.86)
	await walk(.2,-39,false,130,1.88)
	g.jump()
	await walk(-5,-44,false,200,1.)
	await walk(-4,-47)
	await walk(6,-46,false,240,.61)
	await walk(0,-49,false,100,.7)
	await walk(0,-53)
	check(g.count(g.surf)>=4 and g.ride==0 and g.bits&128!=0,"Surf through hoops")
	await walk(0,-89,true,510)
	await frames(65)
	check(g.escaped and g.bits&4!=0,"Vacuum escape")
	g.visit(3)
	await frames(8)
	await walk(0,4,false,180,1.93)
	g.interact()
	await frames(550)
	check(g.ride==0 and player.position.z>7,"Wind-up timer expires")
	await walk(0,4,false,180,1.93)
	g.interact()
	for i in 4:
		var p: Vector3=g.world.pads[i]
		await walk(p.x,p.z,false,70,1.17)
	await walk(-8,-22,false,57,.62)
	await walk(0,-29.85,false,100,.7)
	check(g.count(g.gates)>=4 and g.ride==0 and g.bits&256!=0,"Car and button")
	await walk(0,-50,true,720)
	await frames(65)
	check(g.anchor.y>8. and not g.bits&8,"Book climb does not bypass glide")
	await walk(0,-56)
	check(g.ride==6,"Handkerchief")
	for frame in 226:
		player.touch_motion=Vector2(clampf(-player.position.x*.55,-1,1),0)
		await physics_frame
	check(g.landed and player.is_on_floor() and g.bits&8,"Land on the rug")
	g.visit(4)
	await frames(5)
	var moth=g.world.hazards
	for step in 6:
		var i:int=moth.nearest(player.position)
		if i<0: break
		var pad: Vector3=g.world.pads[i]
		await walk(pad.x,pad.z)
		for f in 264:
			if moth.state=="dive": break
			await physics_frame
		await walk(pad.x-3.85*signf(pad.x+.25),pad.z)
		await frames(46)
	await walk(0,-46,true,500)
	await frames(63)
	check(g.lights==3 and (g.bits&31)==31,"Moth and five parts")
	g.visit(5)
	await frames(6)
	await walk(-4,1)
	for i in 5: g.interact()
	check(g.home==4 and g.paint==1,"Build and paint")
	await walk(4,1)
	g.interact()
	check(g.bits&4096!=0 and g.hud.page=="won","Repair and keep ray")
	g.hud.close()
	change_scene_to_file("res://game/tiny/adventure.tscn")
	await scene_changed
	g=current_scene
	player=g.player
	await frames(5)
	check(g.bits==8191 and g.home==4 and g.paint==1,"Revisit with profile")
	check(g.avatar.get_meta("avatar_id")==g.Looks.DEFAULT,"Fresh arrival cleared")
	print("tiny route failures ",bad)
	quit(1 if bad else 0)

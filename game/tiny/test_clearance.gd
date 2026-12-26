extends SceneTree
## Run on the compatibility renderer at 960x540, not headless. Compare the
## same avatar against the sky and then against the actual level. Allow edge
## antialiasing, mount seats and particles. A fully covered avatar must fail.
var game: Node
var failures := 0

func _initialize() -> void: run.call_deferred()

func capture() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func different(a: Color,b: Color) -> bool:
	return absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.22

func probe(area: int,at: Vector3,what: String,ride:=0) -> void:
	if game.area!=area: game.visit(area)
	game.player.set_physics_process(false)
	game.player.position=at
	game.player.velocity=Vector3.ZERO
	game._mount(ride)
	game.world.animated(.3,0.,at,8191,ride,false)
	game.aim=at
	game._follow(1.)
	game.anim.pause()
	for frame in 3: await process_frame
	game.world.hide()
	if game.model: game.model.hide()
	game.avatar.hide()
	var sky := await capture()
	game.avatar.show()
	var actor := await capture()
	game.world.show()
	if game.model: game.model.show()
	var view := await capture()
	var count := 0
	var obscured := 0
	var size := actor.get_size()
	for x in range(int(size.x*.35),int(size.x*.65)):
		for y in range(int(size.y*.27),int(size.y*.94)):
			var pixel := actor.get_pixel(x,y)
			if different(pixel,sky.get_pixel(x,y)):
				count+=1
				if different(pixel,view.get_pixel(x,y)): obscured+=1
	print(what," visible pixels ",count-obscured," / ",count)
	if count<80 or obscured>count*.58:
		failures+=1
		push_error("Camera obscures player at "+what)

func run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("tiny_arrival",{"character":"female-a","style":"-----"})
	change_scene_to_file("res://game/tiny/adventure.tscn")
	await scene_changed
	game=current_scene
	game.hud.close()
	game.hud.hide()
	game.lite=true
	game.visit(0)
	game.set_physics_process(false)
	game.set_process(false)
	await probe(0,Vector3(-7,0,-5.5),"mushroom shelter")
	await probe(0,Vector3(8,0,-10),"past the cap")
	await probe(0,Vector3(3,3,-77),"silk landing")
	await probe(0,Vector3(-3,0,-9),"ladybird",1)
	await probe(0,Vector3(5,3,-21),"grasshopper",2)
	await probe(0,Vector3(-2,4,-30),"dragonfly",3)
	await probe(1,Vector3(-7,0,-.25),"acorn")
	await probe(2,Vector3(3.61,0,-15.75),"pancakes")
	await probe(2,Vector3(8,0,-4),"cup")
	await probe(2,Vector3(3,0,-38),"bottle cap",4)
	await probe(3,Vector3(0,.04,-11),"racer",5)
	await probe(3,Vector3(-6,0,-48),"bookcase")
	await probe(3,Vector3(0,6,-57),"handkerchief",6)
	await probe(4,Vector3(-3,0,-8),"Sun button")
	await probe(4,Vector3(8,.49,-6.32),"lantern cabin")
	await probe(5,Vector3(-4,0,-4.7),"workbench sign")
	await probe(5,Vector3(4,0,-3),"pocket ray")
	print("tiny clearance failures ",failures)
	quit(1 if failures else 0)

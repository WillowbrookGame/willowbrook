extends SceneTree
## Offline virtual camera. Keep the bear near the optical centre for phone crops.
const Art := preload("res://game/balloon_climb/dive_art.gd")
const Bay := Art.Bay
const Paint := Art.Paint
const Backdrop := preload("res://game/balloon_climb/sky.gd")
const SECONDS := 8
const FPS := 30
var world := Art.new()
var camera := Camera3D.new()
var day := Backdrop.new()
var bear := Node3D.new()
var left: Node3D
var right: Node3D
var portal := Bay.new()
var wing: Node3D
var hoop: Node3D
var plane: Node3D
var scout: Node3D
var party: Node3D
var ship: Node3D
var clouds: Node3D
var mist: Node3D
var sparks: Array[Node3D] = []
var tails: Array[Node3D] = []

func _initialize() -> void:
	go.call_deferred()

func model(mesh: Mesh,s := 1.0) -> Node3D:
	var item := Bay.attach(world,mesh,world.coat)
	item.scale = Vector3.ONE*s
	return item

func scape() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(world)
	world._orbit()
	world.add_child(camera)
	camera.environment = world.sky
	camera.far = 350
	world.add_child(portal)
	portal.build(world.coat)
	portal.set_process(false)
	var cast := Bay.kit("couriers")
	world.add_child(bear)
	Bay.attach(bear,cast.Cosmo,world.coat)
	left = Bay.attach(bear,cast.Left,world.coat)
	right = Bay.attach(bear,cast.Right,world.coat)
	left.position.x = -.57
	right.position.x = .57
	wing = Art.canopy(world)
	hoop = model(Bay.kit("rings").Solar,4.7)
	plane = model(cast.Comet,.94)
	scout = model(cast.Scout,.23)
	party = model(Bay.kit("wonders_01").Companion,.82)
	ship = model(Bay.kit("wonders_00").Hero,.94)
	world.add_child(day)
	day.setup(false)
	day.region(0)
	day.set_process(false)
	for node in day.actors: node.hide()
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	var bank := Paint.new()
	for i in 48:
		var p := Vector3(rng.randf_range(-40,40),rng.randf_range(-13,-9),rng.randf_range(-33,3))
		for k in 5:
			bank.ball(p+Vector3(k*.89,sin(k*.79)*1.16,cos(k*1.88)),Vector3(3.7,2.9,3.7),Color("#ffe4de").lightened(.16*k),12)
	clouds = bank.put(world,"Cumulus")
	var veil := Paint.new()
	for i in 26:
		var p := Vector3(rng.randf_range(-15,15),rng.randf_range(-2,2),rng.randf_range(-1,1))
		veil.ball(p,Vector3(3.4,4,1.56),Color("#fff6eb"),12)
	mist = veil.put(world,"Condensation")
	for i in 80:
		var m := Paint.new()
		var gold := Color("#ffd155")
		var cream := Color("#fffacd")
		for k in 4:
			var d := Vector3.UP.rotated(Vector3.BACK,k*PI/2)
			var v := d.rotated(Vector3.BACK,PI/2)
			m.quad(Vector3.ZERO,(d+v)*.17,d,(d-v)*.17,cream,gold)
		sparks.append(m.put(world,"Stardust"))
	for i in 52:
		var m := Paint.new()
		m.tri(Vector3.LEFT*.013,Vector3.RIGHT*.013,Vector3.FORWARD*rng.randf_range(.65,3.1),Color("#c1faff"))
		tails.append(m.put(world,"Slipstream"))

func pose(t: float) -> void:
	var roll := smoothstep(2.3,4.14,t)
	var push := smoothstep(1.64,3.34,t)
	var open := smoothstep(5.94,6.66,t)
	var jump := maxf(0,t-1.69)
	var wave := smoothstep(.15,.55,t)*(1-smoothstep(1.31,1.86,t))
	var sun := t>=5.69
	var turn := .28*sin(t*2.28)
	var swing := sin(maxf(0,t-6.16)*4.7)*exp(-maxf(0,t-6.16)*.81)
	portal.visible = t<4
	portal.position = Vector3(0,-2.23+2.2*jump*jump,-1.27-10*jump*jump)
	portal.pose(t,1)
	portal.badge.position.y += .5
	portal.rotation.z = -.1*sin(1.8*t)
	bear.position = Vector3(-.53*sin(2.4*t),.14*sin(t*4)-.3*smoothstep(1.36,1.72,t)+.42*push+.58*swing,0)
	bear.rotation = Vector3(.23*push-.15*open,-turn*.83,-.15+turn*.67-TAU*roll+.31*swing)
	left.rotation.z = .74-.82*push+.15*sin(5*t)-.9*open
	right.rotation.z = -.64+wave*(1.64+.3*sin(t*15))+push*.7+.13*sin(4*t)+open*.99
	wing.visible = open>0
	if wing.visible:
		wing.rotation = Vector3(-.1,bear.rotation.y,bear.rotation.z)
		wing.scale = Vector3(2.22*open,1.71*sqrt(open),1.88*open)
		wing.position = bear.position+bear.basis*Vector3(0,-.23,0)-wing.basis*Art.CLIPS
	hoop.position = Vector3(0,0,(t-4.71)*15)
	hoop.basis = (Basis(Vector3.BACK,t*.67)*Basis(Vector3.RIGHT,PI/2+.11*sin(t*4))).scaled(Vector3.ONE*4.7)
	hoop.visible = t>2.85 and t<5.58
	plane.visible = t<5.69
	plane.position = Vector3(17-2.3*t+2.5*maxf(0,t-3.43)**2,-1.7+.81*t,-8+3.4*(t-2.5))
	plane.rotation = Vector3(.44,-.72+1.41*smoothstep(2.7,4.79,t),.41*sin(2*t))
	scout.visible = t<5.69
	scout.position = Vector3(-11+.33*t-1.3*maxf(0,t-3)**2,2.1*sin(t)-.23,-12+2.4*t)
	scout.rotation = Vector3(.2,t*.67,.17*t)
	day.visible = sun
	world.earth.visible = not sun
	world.horizon.visible = not sun
	world.earth.position = Vector3(-25*sin(t*.95),-94+26*push,-137)
	world.earth.rotation = Vector3(1.24,t*.045,.05+t*.13)
	world.earth.scale = Vector3(97+54*push,23,97+54*push)
	world.horizon.rotation.z = .43+roll*1.05+.11*t
	mist.visible = t>5.1 and t<6.34
	mist.position = Vector3(0,(t-5.69)*22,5.08)
	clouds.visible = sun
	clouds.position = Vector3(-2*t,-2+3.4*open,0)
	party.visible = sun
	party.position = Vector3(-17+t*.44,-6+1.7*open,-23)
	ship.visible = sun
	ship.position = Vector3(15-(t-6)*.71,-3+2*open,-13)
	ship.rotation.y = -t*.79
	for i in sparks.size():
		var a := Vector3.UP.rotated(Vector3.BACK,i*2.4)
		var f := fposmod(t*.38+i*.13,1.0)
		var gold := clampf((t-4.63)*1.8,0,1)
		var star := sparks[i]
		star.position = a*(2.5+6*f)+Vector3.BACK*(-3+5.6*f)
		if i%2:
			star.position = a*(1.58+gold*(i%9)) + Vector3(0,-3.1*gold*gold,1)
		star.visible = i%2==0 or (gold>0 and gold<1)
		star.rotation.z = f*PI
		star.scale = Vector3.ONE*(.04+.08*sin(t*3+i)**2)*((.3+sin(gold*PI)*2) if i%2 else 1.0)
	for i in tails.size():
		var v := Vector3.UP.rotated(Vector3.BACK,i*2.4)
		tails[i].visible = t>1.55 and t<6.24
		tails[i].position = v*(4+i%6)+Vector3.BACK*(fposmod(i*.13+jump*1.79,1)*18-11)
	camera.fov = 43+push*5-3*open
	camera.position = Vector3(1.03*sin(t*1.53),.68+.43*cos(t*2),10.45-4.37*smoothstep(0,1.72,t)+2.96*push+5.35*open)
	camera.look_at(Vector3(0,.35+.27*wave+1.94*open,0))
	camera.rotate_object_local(Vector3.BACK,.083*sin(2*t)-.14*sin(PI*roll))

# The loop is rendered with the same rig, framing and lighting as frame 0.
# One static background and a 48-frame alpha strip keep the browser compositor
# independent of both Godot and the video decoder during cold shader builds.
func preflight() -> void:
	const SIDE := 336
	pose(0)
	bear.hide()
	await RenderingServer.frame_post_draw
	var still := root.get_texture().get_image()
	assert(still.get_size()==Vector2i(1024,480))
	still.save_webp("res://browser-preview/halo-bay.webp",true,.93)
	for item in world.get_children():
		if item is Node3D and item!=camera and item!=bear: item.hide()
	bear.show()
	camera.environment = null
	root.transparent_bg = true
	var sheet := Image.create_empty(SIDE*8,SIDE*6,false,Image.FORMAT_RGBA8)
	for i in 48:
		var t := i/48.0
		var phase := TAU*t
		var wave := smoothstep(.05,.25,t)*(1-smoothstep(.59,.85,t))
		bear.position = Vector3(-.16*sin(phase),.13*(1-cos(phase)),0)
		bear.rotation = Vector3(.07*sin(phase),-.16*sin(phase),-.15+.16*sin(phase))
		left.rotation.z = .74-.51*wave+.13*sin(phase)
		right.rotation.z = -.64+wave*(1.24+.24*sin(phase*4))
		await RenderingServer.frame_post_draw
		var plate := root.get_texture().get_image()
		var frame := plate.get_region(Rect2i(344,72,SIDE,SIDE))
		var bounds := frame.get_used_rect()
		assert(bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<SIDE and bounds.end.y<SIDE)
		frame.fix_alpha_edges()
		sheet.blit_rect(frame,Rect2i(0,0,SIDE,SIDE),Vector2i(i%8,i/8)*SIDE)
	sheet.save_webp("res://browser-preview/halo-wave.webp",true,.93)
	print("Baked 48 preflight frames")

func go() -> void:
	scape()
	var args:=OS.get_cmdline_user_args()
	var folder:=args[0]
	var step:=int(args[1])
	if step==0:
		await preflight()
		world.queue_free()
		quit()
		return
	DirAccess.make_dir_recursive_absolute(folder)
	for n in range(0,SECONDS*FPS,step):
		pose(float(n)/FPS)
		await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		frame.save_png(folder+"/%04d.png"%n)
		if n%30==0: print("frame ",n)
	world.queue_free()
	for i in 5: await process_frame
	quit()

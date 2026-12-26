extends SceneTree
## Offline camera pass. Only the silent encoded clip ships with the web shell.
const Course = preload("res://game/balloon_climb/course.gd")
const Paint = Course.Paint
const Backdrop = Course.Backdrop
var world := Node3D.new()
var camera := Camera3D.new()
var sky := Backdrop.new()
var ship: MeshInstance3D
var bee: MeshInstance3D
var whale: MeshInstance3D
var mill: MeshInstance3D
var wheel: MeshInstance3D
var birds: MeshInstance3D
var train: MeshInstance3D
var village: MeshInstance3D
var other: MeshInstance3D
var flotilla: MeshInstance3D
var cloud_layer := Node3D.new()
var stars: Array[Node3D] = []
var sparkle: Array[Node3D] = []
var rng := RandomNumberGenerator.new()

var home: Texture2D
var dawn: Texture2D
const SECONDS := 8
const FPS := 30

func _initialize() -> void:
	go.call_deferred()

func prop(n: int,role: String,scale: float=1.0) -> MeshInstance3D:
	var root_art := (load(Backdrop.GALLERY%n) as PackedScene).instantiate()
	var item: MeshInstance3D
	for model in root_art.get_children():
		if String(model.name).begins_with(role+"_"): item=model
	root_art.remove_child(item)
	root_art.free()
	world.add_child(item)
	item.scale = Vector3.ONE*scale
	item.material_override = sky.paint
	return item

func deform(item: MeshInstance3D,code: String) -> void:
	var mat := sky.paint.duplicate() as ShaderMaterial
	var program := Shader.new()
	program.code = sky.paint.shader.code.replace("void vertex() {","uniform float clock = 0.0;\nvoid vertex(){\n"+code+"\n").replace("TIME","clock")
	mat.shader=program
	mat.set_shader_parameter("mist",Color("#f8e7d6"))
	item.material_override=mat

func scape() -> void:
	root.msaa_3d=Viewport.MSAA_4X
	root.add_child(world)
	world.add_child(camera)
	camera.fov=48
	camera.far=275
	world.add_child(sky)
	sky.setup(false)
	sky.region(0)
	sky.set_process(false)
	home=sky.here
	dawn=Backdrop.Panorama.new(6).finish()
	sky.dome.set_shader_parameter("previous",home)
	sky.dome.set_shader_parameter("horizon",dawn)
	sky.paint.set_shader_parameter("mist",Color("#f9eddb"))
	ship=prop(0,"Hero")
	deform(ship,"""
		// Fold the center stay behind the gondola in this close-up.
		if(abs(VERTEX.x)<.05 && ((abs(VERTEX.y+5.25)<.03 && abs(VERTEX.z-1.39)<.05) || (abs(VERTEX.y+.51)<.03 && abs(VERTEX.z-3.71)<.05))) VERTEX.z=-VERTEX.z;
		if (VERTEX.z>1.55 && VERTEX.y > -5.12 && VERTEX.y < -3.14 && abs(VERTEX.x)<1.03) {
			float wave = smoothstep(.39,.55,VERTEX.x) * (1.0-smoothstep(-4.80,-4.64,VERTEX.y));
			VERTEX.y+=wave*(.21+.12*sin(clock*12.0));
			VERTEX.x+=wave*(.11+.13*cos(clock*12.0));
		}
		if(VERTEX.x<-.87 && VERTEX.z>1.04 && VERTEX.y< -4.01 && VERTEX.y> -5.02){
			VERTEX.y+=smoothstep(.9,2.0,abs(VERTEX.x))*.25*sin(clock*8.0+VERTEX.x*2.6);
		}
		if(VERTEX.y>6.5) VERTEX.z+=.33*sin(clock*9.+VERTEX.x*1.9)*smoothstep(.14,1.6,abs(VERTEX.x));
	""")
	bee=prop(6,"Hero")
	deform(bee,"""
		if(VERTEX.x<-.58 && VERTEX.y>1.8 && abs(VERTEX.z)>.7){
			float beat=.42*sin(clock*44.0)*smoothstep(1.8,3.6,VERTEX.y);
			float s=sign(VERTEX.z);
			vec2 p=vec2(abs(VERTEX.z)-.84,VERTEX.y-1.7);
			VERTEX.z=s*(.84+cos(beat)*p.x+sin(beat)*p.y);
			VERTEX.y=1.7-sin(beat)*p.x+cos(beat)*p.y;
		}
		if(VERTEX.x< -5.3) VERTEX.y+=smoothstep(5.4,8.,-VERTEX.x)*.72*sin(clock*8.+VERTEX.x*1.2);
	""")
	bee.scale.x*=-1
	whale=prop(5,"Hero",1.14)
	deform(whale,"")
	whale.material_override.set_shader_parameter("movement",1)
	mill=prop(1,"Hero",.89)
	wheel=prop(1,"Rotor")
	wheel.reparent(mill,false)
	village=prop(0,"Companion",.83)
	train=prop(2,"Hero",.55)
	other=prop(2,"Companion",.57)
	flotilla=prop(1,"Companion",.9)
	birds=prop(0,"Detail",.64)
	deform(birds,"VERTEX.y+=.56*sin(clock*7.+VERTEX.x)*smoothstep(.45,2.1,VERTEX.y);")
	rng.seed=848
	world.add_child(cloud_layer)
	for i in 39:
		var m:=Paint.new()
		var size := rng.randf_range(1.6,4.2)
		for j in 7:
			var h:=rng.randf_range(.55,1.24)
			var r:=Vector3(h*1.28,h,h)*size
			var p:=Vector3((j-3)*.92,-absf(j-3)*.23,rng.randf_range(-.5,.5))*size
			var clr:=Color("#fffaf3") if j%3!=0 else Color("#fff5ea")
			for k in 7:
				var a:=PI*k/7
				var b:=PI*(k+1)/7
				for l in 16:
					var u:=Vector3.RIGHT.rotated(Vector3.UP,TAU*l/16)
					var v:=Vector3.RIGHT.rotated(Vector3.UP,TAU*(l+1)/16)
					m.quad(p+r*(Vector3.UP*cos(a)+u*sin(a)),p+r*(Vector3.UP*cos(a)+v*sin(a)),p+r*(Vector3.UP*cos(b)+v*sin(b)),p+r*(Vector3.UP*cos(b)+u*sin(b)),Color("#a7b9e6").lerp(clr,smoothstep(-.8,.36,cos(a))),Color("#a7b9e6").lerp(clr,smoothstep(-.8,.36,cos(b))))
		var cloud:=m.put(cloud_layer,"Puff")
		cloud.position=Vector3(rng.randf_range(-59,59),rng.randf_range(-20,69),rng.randf_range(-56,-31))
		if i<12:
			cloud.position=Vector3((1 if i%2==0 else -1)*rng.randf_range(15,29),i*5-9,rng.randf_range(-12,9))
		if i in [12,13]:
			cloud.position=Vector3(22 if i==12 else -20,20 if i==12 else 24,12)
	var kit:=Course.new()
	for k in 14:
		stars.append(kit._pin(world,Vector3.ZERO))
	kit.free()
	for j in 82:
		var s:=Paint.new()
		for k in 4:
			var v:=Vector3.UP.rotated(Vector3.BACK,TAU*k/4)
			var u:=v.rotated(Vector3.BACK,PI/4)
			s.quad(Vector3.ZERO,u*.21,v,u.rotated(Vector3.BACK,-PI/2)*.21,Color("#fff788"),Color.WHITE)
		sparkle.append(s.put(world,"Dust"))

func pose(t: float) -> void:
	var far := smoothstep(1.06,3.56,t)*(1-smoothstep(6.14,7.99,t))
	var curve := sin(t*TAU/8)
	var height:= 8.6*t-5*sin(t*.97)
	var aim:=Vector3(.84+far*curve*4.6,-4.19+4.87*far,1.42-far)
	var orbit:= .085+.57*far*sin(t*1.02-1.52)
	var back := Vector3(sin(orbit),.025+.145*far*sin(t*1.8+1.9),cos(orbit))
	camera.position=aim+back*(5.76+17.9*far+.34*sin(t*TAU*.25))
	camera.look_at(aim,Vector3.UP)
	camera.rotate_object_local(Vector3.BACK,.055*curve*far)
	sky.position=camera.position
	sky.dome.set_shader_parameter("amount",.95*smoothstep(3.6,6.7,t)*(1-smoothstep(6.85,8,t)))
	ship.rotation.z=.052*sin(t*PI*.5)-.04*far*curve
	ship.rotation.y=.088*sin(t*PI*.75)
	ship.position.y=.092*sin(PI*t)
	for actor in [ship,bee,whale,birds]: actor.material_override.set_shader_parameter("clock",t)
	mill.position=Vector3(18,16-height,-14)
	mill.rotation.y=-.45
	wheel.rotation.z=-t*1.54
	village.position=Vector3(-15,5-height,-11)
	village.rotation.y=.57
	train.position=Vector3(-22+(t-3.2)*7.4,19-height,-20)
	train.rotation.y=-.43
	birds.position=Vector3(-30+t*6,14-height*.44+sin(t),-15)
	birds.rotation.y=-.34
	other.position=Vector3(-17,43-height,-4)
	flotilla.position=Vector3(22,38-height,-25)
	whale.position=Vector3(-28+(t-3.9)*11,45-height*.86+1.9*sin(t*1.9),-21)
	whale.rotation=Vector3(.024,-.44,.13*sin(t*2.1))
	cloud_layer.position=Vector3(1.8*sin(.72*t),-height,0)
	# Bank out of the pilot's path, then skim the camera as the whale rises.
	var fly := smoothstep(1.24,3.8,t)
	var greet := smoothstep(0.02,1.16,t)
	var exit:= smoothstep(3.82,4.96,t)
	var dist:= (3.11+10.1*far)*(1.0-exit*.72)
	var bx:= 1.12-.68*greet+.06*cos(t*3)+.11*fly+exit*.76
	var by:= .065+.074*sin(t*4.55)+fly*.26*sin(3.4*t-1.42)+.27*exit
	bee.visible=t<5.1
	bee.position=camera.position+camera.basis*Vector3(bx,by,-1)*dist
	var look:=camera.position-bee.position
	var bee_yaw:=atan2(look.x,look.z)+.28+.19*sin(t*3.4)
	var scale:= (.102+fly*.275)*(1.-.22*exit)
	bee.basis=Basis.from_euler(Vector3(.023*sin(t*6)-by*.57,bee_yaw,-.12+.12*sin(t*5)))*Basis.from_scale(Vector3(-1,1,1)*scale)
	for i in stars.size():
		var phase:=i*.49+t*1.67
		var r:=6.3+.7*cos(phase*2)
		var star:=stars[i]
		star.position=Vector3(cos(phase)*r,-10.0+1.56*i+2.1*sin(t*1.81+i*.64),sin(phase)*r)
		star.rotation=Vector3(.07,t*2.7+i,-.12*sin(phase))
		star.scale=Vector3.ONE*(.85+.28*sin(i+t*4))*maxf(.001,far)
		star.visible=far>.01
		star.scale*=maxf(.001,smoothstep(2.29,3.6,absf(star.position.x)))
	for i in sparkle.size():
		var p:=i*.823+t*2.15
		var r:= (4.2+2.81*cos(i*.41))*(.4+far*.87)
		var point:=sparkle[i]
		point.position=Vector3(r*sin(p),-10+fposmod(4.1*t+i*2.13,20),r*cos(p))
		point.scale=Vector3.ONE*(.09+.114*far)*(.57+.43*sin(4*p))
		point.visible=point.position.z<camera.position.z-1.08 and absf(point.position.x)>1.14

func go() -> void:
	scape()
	var args:=OS.get_cmdline_user_args()
	var folder:=args[0]
	var step:=int(args[1])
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

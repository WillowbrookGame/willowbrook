extends Node3D
## Moving threats are sampled in physics time, so the visible hazard and
## the gameplay hit test use the same position even on slow displays.
const P := preload("paint.gd")
const Craft := preload("rides.gd")
var w: Node
var spheres: Array[Node3D]=[]
var pendulums: Array[Node3D]=[]
var warning: Node3D
var boss: Node3D
var reticle: Node3D
var shock: Node3D
var state := "sleep"
var target := Vector3.ZERO
var launch := Vector3.ZERO
var phase := 0.
var focus := -1
var cracked := 0
var stamina := 3
var rings: Array[Node3D]=[]
var eddy: Node3D

func build(level: Node) -> void:
	w=level
	match w.area:
		2: kitchen()
		3: bedroom()
		4: moth()
	if w.area in [2,3]:
		var sink: bool=w.area==2
		for i in 5:
			var paint:=P.new()
			var pt: Vector3=w.pads[7+i if sink else i]
			var r:=1.93 if sink else 2.06
			paint.hoop(Vector3.ZERO,r,.117,P.GOLD if sink else P.MINT,20)
			for j in 3:
				var l:=Vector3.UP.rotated(Vector3.BACK,j*TAU/3)*r
				paint.dot(l,.139,P.CREAM,5)
			var circle:=paint.put(self,"RaceHoop")
			circle.position=pt+Vector3.UP*1.88
			rings.append(circle)

func kitchen() -> void:
	for i in 3:
		var p:=P.new()
		p.dot(Vector3.ZERO,.62,Color("473780"),12)
		p.dot(Vector3(-.25,.31,.37),.158,Color("9986f6"),7)
		p.cone(Vector3.UP*.48,.25,.14,.27,Color("211951"),6)
		for s in [-1.,1.]:
			p.dot(Vector3(s*.22,.12,.549),.103,P.CREAM)
			p.dot(Vector3(s*.22,.12,.616),.065,P.INK)
		var berry:=p.put(self,"RollingBerry")
		spheres.append(berry)
	var whirl:=P.new()
	for i in 4:
		var prev:=Vector3.ZERO
		for j in 18:
			var d:=.47+j*.18
			var pt:=Vector3(d,.37-.063*j*.24,0).rotated(Vector3.UP,i*PI*.5+j*.146)
			if j: whirl.bar(prev,pt,.076+.079*j/17.,P.SNOW if i%2 else P.ICE)
			prev=pt
	eddy=whirl.put(self,"Undertow")
	eddy.position=Vector3(0,0,-42)

func bedroom() -> void:
	for i in 2:
		var p:=P.new()
		var at:=Vector3.DOWN*4.67
		p.bar(Vector3.ZERO,at,.071,P.NUT)
		p.dot(at,.96,P.ROSE if i==0 else P.BLUE,12)
		for j in 5:
			p.xf=Transform3D(Basis(Vector3.UP,.49*j)*Basis(Vector3.BACK,j*.34),at)
			p.hoop(Vector3.ZERO,.962,.076,P.CREAM if j%2 else P.GOLD,14)
		var thing:=p.put(self,"SwingingYarn")
		thing.position=Vector3(0,8.23+i*4.2,-35.16-i*9.48)
		pendulums.append(thing)
	var hoops:=P.new()
	hoops.hoop(Vector3.ZERO,2.69,.143,P.GOLD,26)
	hoops.hoop(Vector3.ZERO,2.38,.072,P.CREAM,26)
	var goal:=hoops.put(self,"Target")
	goal.position=Vector3(0,.22,-71)
	goal.rotation.x=PI*.5

func moth() -> void:
	boss=w.studio.actor(self,"Nocturne")
	boss.position=Vector3(0,3.46,-16)
	boss.rotation.y=PI
	boss.scale=Vector3.ONE*1.23
	var p:=P.new()
	p.hoop(Vector3.ZERO,2.28,.147,P.GOLD,24)
	for i in 4:
		var a:=Vector3.UP.rotated(Vector3.BACK,PI*.5*i)
		p.bar(1.6*a,2.51*a,.165,P.GOLD)
	reticle=p.put(self,"Aim")
	reticle.rotation.x=PI*.5
	p=P.new()
	p.hoop(Vector3.ZERO,2.35,.19,P.CORAL,26)
	p.hoop(Vector3.ZERO,2.11,.085,P.SNOW,26)
	for i in 8:
		var a:=Vector3.UP.rotated(Vector3.BACK,PI*.25*i)
		p.bar(.77*a,1.83*a,.173,P.CORAL)
	warning=p.put(self,"Evade")
	warning.rotation.x=PI*.5
	p=P.new()
	p.hoop(Vector3.ZERO,2.3,.137,P.ROSE,24)
	shock=p.put(self,"StarDust")
	shock.rotation.x=PI*.5
	restart()

func restart() -> void:
	if not boss: return
	state="gone" if cracked==7 else "sleep"
	if cracked==7: boss.hide()
	stamina=3
	phase=0.
	warning.hide()
	reticle.hide()
	shock.hide()

func runner(g: Node,p: Vector3,dt: float) -> void:
	var t: float=g.clock
	for i in rings.size():
		rings[i].visible=((g.surf if w.area==2 else g.gates)&(1<<i))==0 and p.z+3.>rings[i].position.z
		rings[i].rotation.z=t*1.53
	if w.area==2:
		eddy.rotation.y=-t*2.83
		for i in spheres.size():
			var loc: Vector3=w.pads[i+1]
			var x:=sin(t*2.61+i*1.86)*(2.58-i*.23)
			var n:=spheres[i]
			n.position=loc+Vector3(x,.76,1.09)
			n.rotation.z=-x/.62
			if not g.pancakes and g.grace<=0 and n.position.distance_to(p+Vector3.UP*.73)<1.:
				g.stumble("Blueberry!  Jump as it rolls past",1.21)
				g.player.position.z+=1.18
				g.launched=4.7
		if g.ride==4:
			var toward: Vector3=eddy.position-p
			var d:=toward.length()
			# Strong clockwise current. A burst lets you cross the centre.
			if d<6.5 and g.boost<=0.:
				g.player.velocity+=dt*34.*(1.-smoothstep(2.,6.5,d))*(toward.normalized()+toward.cross(Vector3.UP)*.32)
				if d<1.53:
					g.surf=0
					g.retry("Whirlpool!  Skirt it or burst across")
		return
	for i in 2:
		var arm:=pendulums[i]
		arm.rotation.z=1.04*sin(t*(1.71+i*.35)+i)
		var ball:=arm.to_global(Vector3.DOWN*4.67)
		if g.grace<=0. and p.z> -48. and ball.distance_to(p+Vector3.UP*.82)<1.31:
			g.stumble("Yarn swing!  Wait for an opening",1.6)
			g.player.position.z+=1.33
			g.launched=3.1

func colony(g: Node,p: Vector3) -> void:
	if g.grace>0. or p.y>.95 or g.finished: return
	for i in w.creatures.size():
		if p.distance_to(w.patrol(i,g.clock))>1.26: continue
		g.stumble("Jump over the marching ants!",1.68)
		g.launched=5.7
		if g.sugar:
			# Only the most recently collected cube is lost.
			var last: int=g.sugar_order.pop_back()
			g.sugar&=~(1<<last)
			w.gems[last].show()
			g.hud.flash("Sugar dropped!  Jump over the ants",1.58)
		return

func nearest(p: Vector3) -> int:
	var best:=-1
	var distance:=INF
	for i in 3:
		if cracked&(1<<i): continue
		var d:=p.distance_squared_to(w.pads[i])
		if d<distance:
			best=i
			distance=d
	return best

func duel(g: Node,p: Vector3,dt: float) -> void:
	var t: float=g.clock
	var hover:=Vector3(sin(t*1.12)*2.1,3.92+.41*sin(t*2.63),minf(-14.,p.z-9.4))
	Craft.insect(boss,t,.4)
	phase+=dt
	match state:
		"sleep":
			boss.position=hover
			if p.z<1.:
				state="track"
				phase=0.
				g.hud.flash("Nocturne!  Lure her onto a button",2.1)
		"track":
			boss.position=boss.position.lerp(hover,1.-exp(-4.*dt))
			boss.rotation.z=.14*sin(3.*t)
			reticle.show()
			reticle.position=Vector3(p.x,.394,p.z)
			reticle.rotation.y=t*2.2
			var duration: float=2.62-.37*g.lights
			reticle.scale=Vector3.ONE*(1.51-.5*clampf(phase/duration,0,1))
			if phase>=duration:
				target=Vector3(p.x,.394,p.z)
				focus=nearest(target)
				if focus>=0 and target.distance_to(w.pads[focus])<1.69:
					target=w.pads[focus]+Vector3.UP*.394
				else: focus=-1
				launch=boss.position
				warning.position=target
				reticle.hide()
				warning.show()
				phase=0.
				state="dive"
				g.fx.play("reset",target,P.CORAL)
		"dive":
			var length: float=1.18-.108*g.lights
			var u:=minf(1.,phase/length)
			boss.position=launch.lerp(target+Vector3.UP*.55,pow(u,3.4))+Vector3.UP*sin(PI*u)*1.91
			boss.rotation.z=0.
			warning.scale=Vector3.ONE*(1.+.08*sin(t*26.))
			if u>=1.:
				warning.hide()
				shock.position=target
				shock.show()
				phase=0.
				state="recoil"
				var gap:=Vector2(p.x-target.x,p.z-target.z).length()
				if gap<2.35:
					stamina-=1
					g.stumble("Get outside the red circle!",1.25)
					if stamina==0:
						g.retry("Take a breather.  Lit buttons stay on")
				elif focus>=0:
					cracked|=1<<focus
					g.lights+=1
					w.gems[focus].hide()
					g.fx.play("arrival",target,P.GOLD)
					g.hud.flash("Starlight!   %d / 3"%g.lights,1.23)
					g.spark=.69
				else:
					g.hud.flash("Stand on a button until the ring turns red",1.59)
		"recoil":
			shock.scale=Vector3.ONE*(1.+phase*1.72)
			shock.visible=phase<.42
			boss.rotation.z=.41*sin(phase*17.)
			boss.position.y=.9+phase*3.1
			if phase>1.02:
				state="gone" if g.lights==3 else "track"
				phase=0.
		"gone":
			boss.position.y+=dt*5.
			boss.rotation.y+=dt*3.
			if phase>1.8: boss.hide()

func goal(g: Node,p: Vector3) -> String:
	if state=="dive":
		return g._goal(p+(p-target).normalized()*5.,"DODGE!   Get out of red")
	var i:=nearest(p)
	if i<0: return ""
	return g._goal(w.pads[i],("Hold until RED" if p.distance_to(w.pads[i])<1.54 else "Lure her to a button")+"   %d / 3"%g.lights)

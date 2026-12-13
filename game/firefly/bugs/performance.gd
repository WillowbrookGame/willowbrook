extends RefCounted
## The same articulated mesh travels from forest to case to museum. Only the
## feeding phase comes over the wire. Local joints are evaluated from it.
const PAINT=preload("pigment.gdshader")
var k: int
var nodes := {}
var base := {}
var gifts: Array[Node3D]=[]
var mat := ShaderMaterial.new()
var flyer: bool
var seed_phase: float
var seconds := 0.
var trip := 0.
var episode := 0.
var flap := 0.


func setup(bug: Node3D, item: Dictionary, coat: Color, trim: Color, spot: Color) -> void:
	k=int(item.kind)
	flyer=bug.BOOK.data.species[k].flyer
	seed_phase=(int(item.seed)%65521)*.002
	mat.shader=PAINT
	mat.set_shader_parameter("coat",coat)
	mat.set_shader_parameter("trim",trim)
	mat.set_shader_parameter("spot",spot)
	mat.set_shader_parameter("gloss",.81 if k in [3,8,9,11,15,22,28] else .14)
	for part: MeshInstance3D in bug.body.get_children():
		nodes[part.name]=part
		bug.parts[part.name]=part
		part.material_override=mat
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.name.begins_with("Gift"):
			part.reparent(bug,false)
			gifts.append(part)
	gifts.sort_custom(func(a,b):return a.name<b.name)
	for key in ["FeelerL","FeelerR","Glow","Straw","Acorn"]:
		if not nodes.has(key): continue
		var p: Node3D=nodes[key]
		p.reparent(nodes.Face,false)
		p.position-=nodes.Face.position
	for name in nodes: base[name]=nodes[name].position


func _effects(bug: Node3D, home: RefCounted, weight: float, time: float) -> void:
	if gifts.is_empty(): return
	for j in gifts.size():
		var part := gifts[j]
		part.hide()
		if home:
			if weight<.04 or j>=home.gifts.size(): continue
			part.transform=bug.transform.affine_inverse()*home.gifts[j]
			part.scale*=weight
			part.show()
		elif bug.wild_clock>=0. and k in [7,9,13,19]:
			var u := fposmod(time*.82-j*.27,1.)
			var size := sin(PI*u)
			if size<.01: continue
			part.transform=Transform3D.IDENTITY
			if k==7:
				part.position=Vector3(0.,-bug.data.y/bug.scale.y+.028,-.31*u)
				part.scale=Vector3.ONE*(.3+1.94*u)*size
			elif k==9:
				part.position=Vector3(.084*cos(time*3.),.14+.34*u,-.16)
				part.scale=Vector3.ONE*size
			elif k==13:
				part.position=Vector3(.095*sin(j*4.),.045+.22*u,.19+.081*j)
				part.scale=Vector3.ONE*size*.67
			else:
				part.position=Vector3(0.,.12*u,-.11-.36*u)
				part.scale=Vector3.ONE*size*u*1.31
			part.show()


func _window(t: float, a: float, b: float, edge: float) -> float:
	return smoothstep(a,a+edge,t)*(1.-smoothstep(b-edge,b,t))


func pose(bug: Node3D, dt: float, exhibit: bool, home: RefCounted, weight: float) -> void:
	var body: Node3D=bug.body
	var face: Node3D=nodes.Face
	var danger: float=bug.alert
	var flight: float=bug.flight
	var in_woods: bool=bug.wild_clock>=0.
	var clock: float=bug.wild_clock if in_woods else bug.phase
	# Blend between network snapshots, including the ten minute wrap.
	if in_woods:
		seconds+=dt
		var gap := fposmod(clock-seconds+300.,600.)-300.
		seconds+=gap if absf(gap)>.26 else gap*minf(1.,dt*6.)
	else: seconds=clock
	var t := seconds+seed_phase
	if home: t=home.beat*2.+seed_phase
	var raw: float=bug.data.get("trip",0.)
	if raw>0.:
		trip=raw if raw<trip-.35 else lerpf(trip,raw,1.-exp(-27.*dt))
	elif trip>.78: trip=minf(1.,trip+dt*1.7)
	else: trip=0.
	var moving := trip>0. and trip<1.
	var cycle := fposmod(t*.33,1.)
	var prep := _window(cycle,.32,.78,.13)
	var pulse := .5+.5*cos(t*5.)
	var wag := sin(t*4.)
	var bob := sin(t*3.)
	var tap := maxf(0.,cos(11.*t))**5
	var action: float=home.gesture*weight if home else prep
	var extra: float=home.extension*weight if home else 0.
	var stride: float=home.stride*weight if home else (1. if moving else .13+.25*prep)
	var open := maxf(flight,danger*.35)
	var fold := 0.
	var rate := 11.
	var lift := .013*bob
	var lean := .045*wag
	var pitch := -.1*danger-.08*flight
	var look := .29*sin(t*2.)
	var nod := .1*bob-.34*danger
	var shine := 0.
	var feet := 1.
	var spin := 0.
	var side_turn := 0.
	var feel := .15
	var accent := 0.
	var fan := 0.
	var knee := 0.
	if flyer and not home: lift+=.057*sin(t*4.)
	face.position=base.Face
	face.scale=Vector3.ONE
	match k:
		3:
			open=maxf(open,absf(action)*.54)
			look+=action*.47
			accent=action
			if not home: pitch+=.17*tap
		4:
			rate=39.
			lean+=.24*wag*action
			if not home:
				nod+=.43*prep
				lift-=.11*prep
				side_turn=.19*sin(t*8.)*prep
		5:
			if home: spin=action
			elif moving: spin=smoothstep(.259,.674,trip)
			elif in_woods:
				pitch+=.24*prep
			knee=extra if home else prep
		6:
			rate=5.
			lean+=.17*bob
			fan=extra if home else .32*sin(t*2.)
			shine=.73*pulse
		7:
			if not home: stride=1. if moving else .19*prep
			lean+=.091*wag*stride
			feet=1.26
		8:
			rate=34.
			feel=.038
			lean+=.22*wag*flight
			if not home:
				pitch+=.29*_window(trip,.22,.54,.071)
				look=.48*sin(t*2.4)
		9:
			open=flight*.43
			feet=1.7
			if not home:
				pitch+=.32*sin(trip*TAU)
				lean+=.22*bob
				stride=.48+.4*prep
		10:
			rate=15.
			fold=.48*(1.-extra)
			if not home: pitch+=.21*sin(trip*TAU*3.)
			if home: lean+=.23*extra
		11:
			rate=21.
			fold=.82*(1.-flight) if not home else .17+.68*action
			shine=.77*tap
		12:
			var tuck := extra if home else (.91*prep if not moving else _window(trip,.17,.36,.037)+_window(trip,.52,.74,.04))
			face.position.z-=.173*tuck
			face.scale=Vector3.ONE*(1.-.43*tuck)
			feet=1.-.81*tuck
			nod+=.3*wag*stride
		13:
			if not home:
				nod=-.16-.18*wag
				pitch+=.14*sin(t*7.)
			knee=.64*(1.-flight)*pulse
			open=flight*.77
		14:
			open=.12+.49*flight
			if not home:
				pitch+=.19*tap
				side_turn=.27*wag*prep
				feel=.42
		15:
			rate=19.
			if not home: look=.77*sin(2.*t)
			shine=1.9*action
			nodes.Glow.scale=Vector3.ONE*(.83+.38*action)
		16:
			rate=7.5
			lean+=.28*sin(t*3.)
			fold=.18+.19*wag
			if not home: side_turn=.37*wag
		17:
			knee=extra if home else .88*(1.-flight)*prep
			open=flight
			if not home: side_turn=1.04*sin(PI*trip)
		18:
			var snatch := action if home else (_window(trip,.356,.65,.064) if moving else pow(pulse,9.))
			look=0. if home else sin(t)*.41
			if not home: pitch+=.31*snatch
			for arm in [nodes.ArmL,nodes.ArmR]:
				var sign_arm := 1. if arm==nodes.ArmL else -1.
				arm.rotation=Vector3(.93*snatch-.14,-sign_arm*.43*snatch,sign_arm*(.15-.63*extra+.29*danger))
		19:
			action=action if home else _window(cycle,.17,.34,.047)+_window(cycle,.42,.59,.047)
			open=maxf(flight,.47*action)
			shine=action
			for drum in [nodes.DrumL,nodes.DrumR]: drum.scale=Vector3.ONE*(.81+.65*action)
		20:
			if not home:
				nod=.32*prep+.14*sin(t*7.)
				look=.7*sin(t*2.)
			open=flight*.31
		21:
			# Carry against the jaws. The dropped acorn waits on the pile.
			var nut: Node3D=nodes.Acorn
			nut.position=base.Acorn
			if home:
				var pile: Vector3=home.pad+home.outward*.59+Vector3.UP*.87
				nut.position=nut.position.lerp(face.to_local(bug.get_parent().to_global(pile)),action)
			else:
				nut.position.y+=.021*prep
				nut.position.x+=.026*sin(t*1.5)
				nod-=.31*prep
				feel=.27
		22:
			feel=.31
			look=.33*sin(t*1.5)
			open=flight*.6
		23:
			rate=4.3
			fold=1.14*(1.-action) if home else (1.-maxf(flight,prep))*.93
			if not home: pitch-=.26*prep
		24:
			knee=.56*(1.-flight)*pulse
			open=flight
			if not home:
				pitch+=.26*tap
				lean=.14*sin(t*2.1)
		25:
			knee=extra if home else .94*(1.-flight)*pulse
			if not home: side_turn=TAU*smoothstep(.51,.963,trip)
		26:
			rate=8.3
			if not home:
				lean=.38*sin(trip*TAU*2.)+.15*bob
				side_turn=lean
		27:
			rate=43.
			var sip := extra if home else prep*(1.-flight)
			nodes.Straw.scale=Vector3.ONE*maxf(.004,sip)
			lean*=1.-sip
			lift*=1.-sip
			if not home: pitch-=.22*sin(PI*trip)
		28:
			var hide := 0. if home else maxf(danger,_window(trip,.22,.68,.098) if moving else prep)
			feet=1.-.81*hide
			face.position.z-=.142*hide
			face.scale=Vector3.ONE*(1.-.57*hide)
			open=maxf(flight,.22*action)*(1.-hide)
			shine=action
		29:
			rate=6.5
			fan=extra if home else smoothstep(.1,.91,prep)
			if not home: lean+=.31*bob*fan
	if home:
		nod=lerpf(nod,home.head,weight)
		lift*=1.-weight
		pitch*=1.-weight
		lean*=1.-weight
		if not flyer: stride*=1.-flight
	if exhibit:
		open=maxf(open,.18 if k in [3,9,20,28] and not home else .83)
		fold*=.36
		fan=maxf(fan,.84)
	mat.set_shader_parameter("gleam",shine)
	body.position.y=lift+.019*danger
	body.rotation=Vector3(pitch-TAU*spin,side_turn,lean)
	body.scale=Vector3(1.+.08*knee,1.-.18*knee,1.)
	face.rotation=Vector3(nod,look,.11*bob)
	var gait := t*(8. if k!=7 else 4.)
	for j in 2:
		var step: Node3D=nodes.StepA if j==0 else nodes.StepB
		var foot := gait+PI*j
		step.rotation.y=cos(foot)*stride*(.43 if k==7 else .24)
		step.position=Vector3(0.,.053*maxf(0.,sin(foot))*stride+.049*flight,.048*cos(foot)*stride)
		step.scale=Vector3.ONE*feet
		if k==3:
			var which := maxf(0.,accent*(1.-2.*j))
			step.rotation.z=which*(.53+.27*sin(t*14.))*(1.-2.*j)
	flap=fposmod(flap+dt*(rate+4.*danger),TAU)
	if home: flap=home.beat*roundf(rate*600./(TAU*home.cycles))+seed_phase
	for side in ["L","R"]:
		var a := 1. if side=="L" else -1.
		var whisker: Node3D=nodes["Feeler"+side]
		whisker.rotation=Vector3(feel*sin(t*5.+a)-.34*danger,a*feel*sin(t*3.+a),a*(.13*wag+.27*danger))
		if nodes.has("Knee"+side):
			nodes["Knee"+side].rotation=Vector3(.56*flight-.23*knee,a*.44*knee,a*.19*flight)
		if not nodes.has("Wing"+side):continue
		var wing: Node3D=nodes["Wing"+side]
		if nodes.has("Shell"+side):
			var shell: Node3D=nodes["Shell"+side]
			var spread := open
			if k==3: spread=maxf(spread*.67,maxf(accent*a,0.)*.79)
			shell.rotation=Vector3(.38*spread,-.77*a*spread,a*spread*.81)
			wing.visible=spread>.39
			wing.scale=Vector3.ONE*maxf(.008,smoothstep(.39,.87,spread))
			wing.rotation.z=a*(.21+.48*sin(flap*2.))
			continue
		var beat := sin(flap)
		var angle := .42+.45*beat
		if k in [4,8,11,27]: angle=.12+.33*beat
		if exhibit and not home: angle*=.47
		if not flyer: angle=.112+.12*absf(bob)+open*(.51+.36*beat)
		if k==23: angle=.19+.19*beat
		if k==29: angle=.1+.19*beat*fan
		var joint := a*(angle+fold+.1*danger)
		wing.rotation=Vector3(.09*bob,a*(.14*flight+.07*wag),joint)
		if nodes.has("Hind"+side):
			var hind: Node3D=nodes["Hind"+side]
			hind.rotation=Vector3(-.09+.17*wag,a*(.22+.13*beat),joint+a*.18*cos(flap))
			if k==6:
				var train: Node3D=nodes["Train"+side]
				train.position=hind.position+hind.basis*(base[train.name]-hind.position)
				train.basis=hind.basis*Basis.from_euler(Vector3(.32*bob-.83*fan,a*(.31*fan+.24*wag),0))
		if k==29:
			for j in range(1,6):
				nodes["Plume"+str(j)+side].rotation=Vector3(.045*wag*j,a*j*(.056+.216*fan),joint+.034*a*j)
	_effects(bug,home,weight,t)

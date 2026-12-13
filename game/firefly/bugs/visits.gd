extends Node3D
## Room-local view of temporary actions. Each actor can invite one resident.
## Only pose and timing are networked. The original rig follows the detour.
const POSE=preload("visit_pose.gd")
const LEAF=preload("leaf_boat.glb")
const PLAN=preload("res://game/network/browser/bug_catalog.json")
const TRAIL=preload("res://game/firefly/trail.gd")
const COLORS=[Color("78ffd7"),Color("ffd357"),Color("ff738b"),Color("a4dcff")]
var actors := {}
var guests := {}
var local := {}
var hall: Node3D
var lights: MultiMesh
var leaves: MultiMesh
var sparkle := 0
var confetti := 0
var applause := 0.
var focus := 0.
var glow := OmniLight3D.new()


func setup(room: Node3D) -> void:
	hall=room
	glow.light_color=Color("ffe3c1")
	glow.omni_range=2.4
	glow.light_energy=0.
	add_child(glow)
	lights=room._dots(16*14)
	leaves=room._dots(16*12,TRAIL.paint())
	var blade := LEAF.instantiate()
	leaves.mesh=blade.get_node("Leaf").mesh
	blade.free()


func sync(rows: Array, me: int) -> void:
	var keep := {}
	local={}
	for row in rows:
		var actor := int(row.actor)
		if row.op!="cheer" and not hall.residents.has(row.id): continue
		keep[actor]=true
		if actors.has(actor) and actors[actor].key!=row.key: _drop(actor)
		if not actors.has(actor):
			var v: Dictionary=row.duplicate()
			v.pose=null
			v.leaf=null
			v.sound=false
			v.end=PLAN.data.museum.actions[v.op]*.001
			actors[actor]=v
			if v.id!="":
				var resident: Dictionary=hall.residents[v.id]
				v.flyer=PLAN.data.species[int(resident.item.kind)].flyer
				v.color=resident.color
				guests[v.id]=v
				if not v.flyer:
					v.leaf=LEAF.instantiate()
					add_child(v.leaf)
					v.leaf.get_node("Leaf").material_override=TRAIL.paint()
					v.leaf.hide()
		var visit: Dictionary=actors[actor]
		if absf(visit.age-row.age)>.18: visit.age=row.age
		if actor==me: local=visit
	for actor in actors.keys():
		if not keep.has(actor): _drop(actor)


func _drop(actor: int) -> void:
	var v: Dictionary=actors[actor]
	if is_instance_valid(v.pose): v.pose.queue_free()
	if is_instance_valid(v.leaf): v.leaf.queue_free()
	if guests.get(v.id)==v: guests.erase(v.id)
	if local==v: local={}
	actors.erase(actor)


func _exit_tree() -> void:
	for actor in actors.keys(): _drop(actor)


func tick(world: Node, dt: float) -> void:
	sparkle=0
	confetti=0
	applause=0.
	focus=0.
	glow.light_energy=0.
	for actor in actors.keys():
		var v: Dictionary=actors[actor]
		v.age+=dt
		if v.age>=v.end:
			_drop(actor)
			continue
		var mine: bool=actor==world.bugs.me
		var model: Node3D=world.arena_avatar if mine else world._session.visitor_model(actor)
		if not is_instance_valid(model): continue
		if not is_instance_valid(v.pose) or not model.is_ancestor_of(v.pose):
			if is_instance_valid(v.pose): v.pose.queue_free()
			v.pose=POSE.new()
			v.pose.mount(model,v.op)
		var pose: POSE=v.pose
		var t: float=v.age
		pose.age=t
		if not v.sound and t>=({"place":1.19,"hand":2.31,"cheer":.54}[v.op]):
			v.sound=true
			if mine: world.sound.play({"place":[12,19,24],"hand":[16,19],"cheer":[21,24]}[v.op],.092)
		if v.op=="cheer":
			_cheer(pose,t,actor)
		elif mine:
			var start := .02 if v.op=="place" else .72
			var finish := 2.53 if v.op=="place" else 6.17
			focus=smoothstep(start,start+1.09,t)*(1.-smoothstep(finish,finish+1.33,t))
			glow.global_position=pose.rig.to_global(Vector3(-.24,.54,.49))
			glow.light_energy=focus*1.31
	lights.visible_instance_count=sparkle
	leaves.visible_instance_count=confetti


func _cheer(pose: POSE,t: float,actor: int) -> void:
	var start := to_local(pose.rig.to_global(Vector3(0,.474,.168)))
	var facing := pose.rig.global_basis.orthonormalized()
	var pulse := smoothstep(.51,.97,t)*(1.-smoothstep(1.02,1.8,t))
	applause=maxf(applause,pulse)
	for j in 12:
		var f := clampf((t-.49-.023*(j%4))*.79,0.,1.)
		if f<=0. or f>=1. or confetti>=leaves.instance_count: continue
		var a := j*2.4+actor
		var spread := 2.12*sin(a)*sqrt(f)
		var rise := (1.29+.52*cos(a))*sin(PI*f*.96)
		var p := start+facing*Vector3(spread,rise,(1.+.92*cos(a))*f)
		var basis := Basis.from_euler(Vector3(f*7.+a,f*6.+j,a+f*3.)).scaled(Vector3.ONE*.36*pow(sin(f*PI),.48))
		leaves.set_instance_transform(confetti,Transform3D(basis,p))
		var color: Color=COLORS[(actor+j)%COLORS.size()]
		leaves.set_instance_color(confetti,color.lightened(.54))
		confetti+=1
		_light(p+Vector3.UP*.078,.058*sin(f*PI),color)


func _light(p: Vector3,radius: float,color: Color) -> void:
	if sparkle>=lights.instance_count: return
	hall._dot(lights,sparkle,p,Vector3.ONE*radius,color)
	sparkle+=1


# Blend from the current route all the way back to the live route, including
# a bell performance started by a friend. Walkers ride a leaf between beds.
func detour(r: Dictionary, normal: Vector3) -> Vector3:
	var v: Dictionary=guests[r.item.id]
	if not is_instance_valid(v.pose): return normal
	var pose: POSE=v.pose
	var t: float=v.age
	var place: bool=v.op=="place"
	var arrival := 1. if place else smoothstep(.04,2.46,t)
	var departure := smoothstep(2.42,5.34,t) if place else smoothstep(6.2,8.36,t)
	var blend := arrival*(1.-departure)
	var arc := sin(PI*blend)
	var at := to_local(pose.rig.to_global(pose.palm))
	var basis := pose.rig.global_basis.orthonormalized()
	var k: int=r.item.kind
	var perch := .415 if k<3 else .343
	if not place: at+=Vector3.UP*(.068+perch*(.135 if k in [0,1,7,18,25] else .096))
	var settle := smoothstep(.84,1.,blend)
	var pause := smoothstep(2.24,2.82,t)*(1.-smoothstep(5.93,6.3,t)) if not place else 0.
	var foot := Vector3.ZERO
	var turn := -.54
	var nod := .0
	var beat := (t-2.28)*TAU/3.75
	if pause>0.:
		var trick := _greeting(k,beat)*pause
		foot=Vector3(trick.x,trick.y,0)
		turn+=trick.z
		nod=trick.w
	var landing := at+basis*foot
	var p := normal.lerp(landing,blend)
	var bend := .85 if not v.flyer else 1.37
	p+=arc*(basis.z*1.43+basis.x*bend*(1. if departure>0. else -1.)+Vector3.UP*(2.56 if v.flyer else 1.78))
	var unfold := smoothstep(1.09,1.51,t) if place else 1.
	v.size=lerpf(1.32,perch,smoothstep(.16,.96,blend))*maxf(.001,unfold)
	v.settle=settle
	v.yaw=atan2(basis.z.x,basis.z.z)+turn
	v.pitch=nod-.27*arc
	v.roll=.22*arc*sin(beat*2.)
	v.air=.82*arc if v.flyer else 0.
	v.blend=blend
	if not v.flyer:
		var boat: Node3D=v.leaf
		var w := smoothstep(.001,.13,blend)*(1.-smoothstep(.915,1.,blend))
		if place: w=maxf(w,smoothstep(1.62,2.04,t)*(1.-smoothstep(2.78,3.62,t)))
		boat.visible=w>.01
		boat.position=p-Vector3.UP*(v.size*.116+.014)
		boat.rotation=Vector3(v.pitch,v.yaw,v.roll)
		boat.scale=Vector3.ONE*maxf(.001,w*v.size*1.25)
	for j in 10:
		var f := fposmod(t*.7+j*.1,1.)
		var a := 2.4*j+t
		var d := .27+.19*f+.51*arc
		var mote := Vector3(sin(a)*d,.58*f-.19,cos(a)*d)
		_light(p+mote,(.011+.022*arc)*sin(PI*f)*blend*unfold,v.color.lightened(.64))
	lights.visible_instance_count=sparkle
	return p


# Side step, lift, turn and pitch in palm space. The small motions here
# complement the antennae, shell and wing mechanics of each species.
static func _greeting(k: int, a: float) -> Vector4:
	var wave := sin(a)
	var tap := pow(maxf(0.,sin(3.*a)),4.)
	var pop := pow(maxf(0.,-cos(a)),4.)
	match k:
		0: return Vector4(.033*wave,0.,.27*wave,-.27*tap)
		1: return Vector4(0.,.013*tap,.44*sin(a*2.),-.45*pop)
		2: return Vector4(.041*wave,.023*(1.-cos(a)),.43*wave,.09*wave)
		3: return Vector4(.023*wave,.032*tap,.18*cos(4.*a),.13*wave)
		4: return Vector4(.081*wave,.076+.05*sin(a*2.),.57*sin(5.*a),-.13)
		5: return Vector4(.018*wave,.18*pop,.33*wave,wrapf(-TAU*smoothstep(2.23,4.06,a),-PI,PI))
		6: return Vector4(.12*wave,.07*(1.-cos(a)),.6*wave,-.3*cos(a))
		7: return Vector4(.048*sin(2.*a),.0,.82*wave,.11*tap)
		8: return Vector4(.13*tap,.068+.039*wave,.2*wave,-.4*tap)
		9: return Vector4(.015*wave,.044*pop,.5*tap,-.4*pop)
		10: return Vector4(.055*wave,.124*tap,.33*cos(2.*a),-.11*wave)
		11: return Vector4(.096*wave*wave*wave,.113-.084*cos(a),.68*wave,.29*wave)
		12: return Vector4(.032*pop,0.,.24*tap,.33*pop)
		13: return Vector4(.024*wave,.088*tap,.14*wave,-.35*tap)
		14: return Vector4(0.,.013*tap,.37*wave,.41*tap)
		15: return Vector4(.049*wave,.043*pop,.8*sin(a*2.),.17*cos(3.*a))
		16: return Vector4(.102*wave,.04+.046*cos(3.*a),.33*wave,.19*tap)
		17: return Vector4(.05*wave,.077*absf(sin(a*2.)),.21*wave,-.2*wave)
		18: return Vector4(.012*wave,.0,.15*wave,-.51*pop+.17*tap)
		19: return Vector4(0.,.014*tap,.17*wave,-.29*tap)
		20: return Vector4(.022*sin(2.*a),0.,.5*wave,.39*tap)
		21: return Vector4(.04*wave,0.,.91*sin(a*2.),-.31*wave)
		22: return Vector4(.018*wave,0.,.66*sin(3.*a),-.13*wave)
		23: return Vector4(0.,.067*pop,.65*wave,-.42*pop)
		24: return Vector4(.013*wave,.032*pop,.17*sin(a*2.),.48*wave)
		25: return Vector4(.044*wave,.163*pop+.022*tap,.68*wave,-.32*pop)
		26: return Vector4(.105*wave,.058+.053*sin(2.*a),.43*wave,.18*pop)
		27: return Vector4(.059*wave,.114-.086*pop,.24*sin(a*2.),.38*pop)
		28: return Vector4(.017*wave,.011*tap,1.2*wave,-.18*wave)
		_: return Vector4(.031*wave,.112*pop,wrapf(TAU*smoothstep(1.,5.,a),-PI,PI),-.25*pop)

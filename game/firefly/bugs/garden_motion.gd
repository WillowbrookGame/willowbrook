extends RefCounted
## One shared-clock feeding routine per resident. Sampling is independent of
## visibility, joins and frame rate. The animations use the same contact times.
const RULES=preload("rules.gd")
var kind: int
var bed := -1
var slot := -1
var origin: Vector3
var outward: Vector3
var aside: Vector3
var cup: Vector3
var landing: Vector3
var offset: float
var cycles: int
var sign_x: float
var branch: bool
var point: Vector3
var nut: Vector3
var roll := 0.
var pitch := 0.
var lean := 0.
var head := 0.
var beat := 0.
var stride := 0.
var settle := 0.
var lift := 0.
var yaw := 0.
var show_wings := false
var gesture := 0.
var extension := 0.
var pad: Vector3
var gifts: Array[Transform3D]=[]


func assign(item: Dictionary, garden: int, seat: int) -> void:
	if bed==garden and slot==seat: return
	var plan: Dictionary=RULES.BOOK.data.museum
	kind=int(item.kind)
	bed=garden
	slot=seat
	var k := int(item.seed)
	origin=RULES.point(plan.gardens[bed])
	# Scatter consecutive arrivals. The second row works the outer edge.
	var j := (slot*3)%10
	var q: Array=plan.cups[j]
	var other: Array=plan.cups[(j+1)%10]
	cup=Vector3(q[0],q[1]+.163,q[2])
	landing=Vector3(other[0],other[1]+.163,other[2])
	outward=Vector3(q[0],0,q[2]).normalized()
	branch=kind==0 and bed==0 and j%2==0 and slot<10
	if slot>=10: outward=outward.rotated(Vector3.UP,-PI*.1)
	aside=Vector3(-outward.z,0,outward.x)
	sign_x=-1. if k%2==1 else 1.
	offset=fmod(k*.000237+slot*.381966,1.)
	cycles=31+(k%13)+(kind*7 if kind<3 else 10+kind%5)
	pad=origin+outward*(2.87 if slot<10 else 3.72)


static func _window(t: float, start: float, end: float, ease: float) -> float:
	return smoothstep(start,start+ease,t)*(1.-smoothstep(end-ease,end,t))


func sample(seconds: float) -> void:
	var t := fposmod(seconds*cycles/600.+offset,1.)
	beat=t*TAU
	match kind:
		0: _twig(t)
		1: _stag(t)
		2: _glass(t)
		_: _special(t)


func _twig(t: float) -> void:
	# Step, hesitate, reach the upper branch, rock like a leaf, then back down.
	var step := smoothstep(.03,.19,t)*.45+smoothstep(.24,.4,t)*.55
	var back := smoothstep(.65,.9,t)
	var travel := step-back
	var watching := _window(t,.36,.69,.06)
	stride=_window(t,.03,.19,.038)+_window(t,.24,.4,.041)+_window(t,.65,.9,.062)
	head=.36*watching*sin(beat*8.)+.17*sin(beat*3.)
	lean=(.052+.23*watching)*sin(beat*5.)
	if branch:
		point=origin+outward*lerpf(3.62,2.36,travel)+Vector3.UP*(.198+.63*travel)
		pitch=-.456+.05*watching*sin(beat*7.)
		yaw=atan2(-outward.x,-outward.z)
		lift=watching
	else:
		var right := sign_x*(travel-.5)*.98
		var radius := (3.65 if slot>=10 else 2.7)+.24*sin(PI*travel)
		point=origin+outward*radius+aside*right+Vector3.UP*.19
		var heading := aside*sign_x+outward*.68*cos(travel*PI)
		yaw=atan2(heading.x,heading.z)+PI*(smoothstep(.44,.6,t)-smoothstep(.91,.998,t))
		pitch=-.13*watching
		lift=watching


func _stag(t: float) -> void:
	# Brace against an acorn, lever it up with the antlers, follow its roll,
	# stretch the wing covers and make a short flight back to the starting spot.
	var shove := smoothstep(.14,.32,t)
	var hop := _window(t,.53,.82,.11)
	var retreat := smoothstep(.56,.8,t)
	var lean_in := _window(t,.09,.34,.06)
	var turn := smoothstep(.38,.57,t)-smoothstep(.79,.955,t)
	var radius := 2.49 if slot<10 else 3.27
	var forward := .18*smoothstep(.02,.12,t)+.62*shove-.8*retreat
	point=origin+outward*(radius+forward)+aside*(.38*sign_x*hop)+Vector3.UP*(.196+.84*hop)
	yaw=atan2(outward.x,outward.z)+PI*turn
	stride=_window(t,.02,.13,.035)+_window(t,.14,.33,.045)
	lean=.16*hop*sign_x
	head=.27*lean_in-.53*_window(t,.297,.4,.044)
	pitch=.095*lean_in-.15*hop
	lift=hop
	show_wings=t>.485 and t<.823
	roll=shove+.21*smoothstep(.315,.42,t)-1.21*smoothstep(.68,.97,t)
	nut=origin+outward*(radius+.797+.62*roll)+Vector3.UP*(.135+.29*_window(t,.31,.425,.053))


func _glass(t: float) -> void:
	# Climb into the air before banking away from a flower. Pause in a hover
	# above the next cup, then touch down and bow to the nectar.
	var depart := smoothstep(.115,.39,t)
	var home := smoothstep(.622,.91,t)
	var crossing := depart-home
	var up := _window(t,.086,.482,.09)+_window(t,.589,.982,.073)
	var wing := sin(crossing*PI)
	var high := 1.23 if slot>=10 else .64
	var curl := sin(beat*4.)*up
	var bend := outward*(.46*up+wing*(1.29+sign_x*.31+.19*curl))
	point=origin+cup.lerp(landing,crossing)+bend
	point.y+=up*(high+.15*curl)+wing*.72
	var facing := aside+outward*2.6*cos(crossing*PI)
	yaw=atan2(facing.x,facing.z)+PI*(smoothstep(.44,.59,t)-smoothstep(.907,.998,t))
	lean=.38*wing*(1.-2.*smoothstep(.46,.55,t))
	pitch=-.22*sin(beat*4.)*up
	settle=1.-up
	head=settle*(.24+.14*sin(beat*9.))
	lift=up
	stride=0.
	show_wings=settle>.5

# Paths use a local frame at each resident's own garden station. A prop's
# transform stays in the room frame while the insect turns, jumps or banks.
func _place(x: float, y: float, z: float, turn := 0.) -> void:
	point=pad+aside*x+Vector3.UP*y+outward*z
	yaw=atan2(outward.x,outward.z)-turn


func _prop(at: Vector3, size := 1., angle := 0.) -> void:
	var basis := Basis(Vector3.UP,atan2(outward.x,outward.z)-angle)
	gifts.append(Transform3D(basis.scaled_local(Vector3.ONE*maxf(.001,size)),at))


func _special(t: float) -> void:
	gifts.clear()
	pitch=0.
	lean=0.
	gesture=0.
	extension=0.
	head=0.
	var s := sin(beat)
	var c := cos(beat)
	var rest := _window(t,.23,.74,.115)
	var advance := smoothstep(.05,.39,t)-smoothstep(.61,.95,t)
	var jump := _window(t,.28,.73,.195)
	var base: float=RULES.BOOK.data.species[kind].height*1.06
	var flyer: bool=RULES.BOOK.data.species[kind].flyer
	var high := 1.65 if slot<10 else 2.23
	stride=0. if flyer else absf(s)
	lift=1. if flyer else 0.
	match kind:
		3: # Two feet polish the left and right elytron, then a skip.
			var hop := _window(t,.69,.95,.13)
			gesture=_window(t,.07,.31,.055)-_window(t,.36,.6,.055)
			lean=.39*gesture
			head=.28*absf(gesture)
			stride=hop
			lift=hop
			_place(.28*sign_x*hop,base+.42*hop,.16*hop,.54*gesture)
		4: # Bee dance, two wings of a figure eight with a waggle at each crossing.
			var waggle := pow(c,12.)
			_place(s*.68,high+.17*sin(beat*2.),.46*sin(beat*2.),atan2(c,1.3*cos(2.*beat)))
			lean=.43*s+waggle*.28*sin(beat*32.)
			gesture=waggle
		5: # Two full rotations. Keep the spin phase continuous across the landing.
			var air := clampf((t-.23)/.46,0.,1.)
			gesture=air*2.
			extension=_window(t,.1,.28,.054)
			lean=.36*_window(t,.67,.93,.074)*sin(beat*11.)
			lift=sin(PI*air)
			_place(.31*s,base+1.49*lift,-.23*c)
		6: # Tails fold under a rising crescent.
			var rise := .5-.5*c
			_place(.97*s,high-.36+1.47*rise,.32*sin(beat*2.),atan2(c,.38*cos(beat*2.)))
			extension=pow(rise,6.)
			pitch=-.35*s
			lean=.58*c
		7: # Push, coast, pivot on one foot at each corner.
			var path := [Vector2(-.52,-.28),Vector2(-.52,.39),Vector2(.52,.39),Vector2(.52,-.28)]
			var j := int(t*4.)
			var u := fmod(4.*t,1.)
			var pos: Vector2=path[j].lerp(path[(j+1)%4],smoothstep(.05,.65,u))
			_place(pos.x,base,pos.y,(j+smoothstep(.71,.98,u))*PI*.5)
			stride=_window(u,.01,.34,.1)
			gesture=u
			_prop(Vector3(pad.x,.037,pad.z)+aside*path[j].x+outward*path[j].y,2.05*u*(1.-smoothstep(.81,1.,u)))
		8: # Watch the path, drop to the centre of the flower, reverse out.
			var dive := _window(t,.34,.72,.093)
			point=(pad+Vector3.UP*(high+1.11)+aside*(.46*s)).lerp(origin+cup+Vector3.UP*.081,dive)
			pitch=.84*_window(t,.31,.46,.045)-.62*_window(t,.61,.78,.06)
			yaw=atan2(-outward.x,-outward.z)+.64*s*(1.-dive)
			head=.31*dive
			gesture=dive
		9: # Balance an air pearl on the upturned feet, then release it.
			lean=PI*rest
			_place(.28*s,base+.16*rest,.12*c)
			var release := smoothstep(.57,.95,t)
			_prop(point+Vector3.UP*(.32+release*1.36),1.24*_window(t,.19,.96,.133))
			gesture=rest
		10: # Two ascending turns, a still moment, a parachute descent.
			var climb := smoothstep(.04,.69,t)
			var up := climb-smoothstep(.76,.97,t)
			var spin := TAU*2.*climb
			_place(.49*sin(spin),high-.58+1.9*up,.46*cos(spin),PI*.5+spin)
			extension=_window(t,.71,.992,.09)
			pitch=-.42*up+.61*extension
		11: # Heart curve with a tiny rest at the cleft.
			var a := TAU*smoothstep(.06,.94,t)
			_place(.84*pow(sin(a),3.),high+.06*(13.*cos(a)-5.*cos(2.*a)-2.*cos(3.*a)-cos(4.*a)),.29*sin(2.*a),1.04*sin(a))
			lean=.64*sin(2.*a)
			gesture=1.-_window(t,.04,.96,.09)
		12: # Stack three pebbles, then withdraw as the pile settles.
			var hide := _window(t,.69,.98,.064)
			var reach := .5-.5*cos(beat*3.)
			_place(0.,base,.135*reach-.14*hide)
			for j in 3:
				var u := smoothstep(.07+j*.242,.22+j*.242,t)
				var stone := pad+outward*(.58+.048*j)+Vector3.UP*(.081+.113*j)
				_prop(stone+Vector3.UP*.29*sin(u*PI),u*(1.-smoothstep(.86,.99,t)))
			extension=hide
			head=.34*reach
		13: # Each bubble bursts a little earlier as the nose reaches the stack.
			var pop := _window(t,.49,.94,.21)
			_place(0.,base+.8*pop,.29*pop)
			for j in 3:
				var amount := _window(t,.022+j*.1,.58+j*.077,.057)
				_prop(pad+outward*.55+Vector3.UP*(.43+.237*j)+aside*.041*sin(beat*3.+j),amount)
			head=-.54*rest+.2*sin(beat*8.)*pop
			lift=pop
			gesture=pop
		14: # The call and response of a stonefly drummer.
			gesture=0.
			for q in [.13,.22,.31,.63,.74]: gesture+=_window(t,q-.042,q+.041,.038)
			pitch=-.35*gesture
			_place(.12*s,base+.031*gesture,0.,.67*(1.-2.*rest))
			stride=0.
		15: # The snout rekindles three stars on the way down.
			var down := smoothstep(.08,.69,t)-smoothstep(.79,.98,t)
			_place(.49*s,high+.74-1.25*down,.27*c)
			for j in 3:
				var step := .15+.189*j
				_prop(pad+aside*(.49*sin(TAU*step))+Vector3.UP*(high+.77-.5*j)+outward*.73,_window(t,step,.975,.076))
			gesture=pow(maxf(0.,cos((t-.15)*TAU/.189)),4.)
			head=.27*gesture
		16: # Three distinct petals of a polar rose.
			var r := .77*cos(3.*beat)
			_place(r*s,high+.37*sin(3.*beat),r*c,atan2(c*r-2.31*s*sin(3.*beat),-s*r-2.31*c*sin(3.*beat)))
			lean=.41*sin(3.*beat)
		17: # Hopscotch. Blossom centres are also the actual landing coordinates.
			var step := int(t*4.)
			var u := fmod(4.*t,1.)
			var x := [-1.,0.,1.,0.,-1.]
			var v := lerpf(x[step],x[step+1],smoothstep(.19,.8,u))
			lift=sin(PI*clampf((u-.19)/.61,0.,1.))
			_place(v*.54,base+.064+.63*lift,-.14*absf(v),PI*.5+PI*(smoothstep(.46,.53,t)-smoothstep(.954,.999,t)))
			for j in [-1,0,1]: _prop(pad+aside*.54*j-outward*.14*abs(j)+Vector3.UP*.034)
			extension=1.-lift
		18: # Catch a petal and let the breeze lift it away.
			_place(0.,base,0.)
			gesture=_window(t,.305,.69,.067)
			extension=rest
			var height := 1.-smoothstep(.0,.35,t)+smoothstep(.665,.999,t)
			var caught := point+outward*.37+Vector3.UP*.17
			_prop(caught+(Vector3.UP*1.55+aside*(s+.24*sin(beat*4.)))*height,_window(t,0.,1.,.062),.45*s)
			head=-.43*height
			stride=0.
		19: # Conductor lifts both wings before each bright sound ring.
			_place(0.,base+.037*sin(beat*6.),0.)
			for j in 3:
				var u := fposmod(t*2.-j/3.,1.)
				_prop(point+outward*(.31+u*.62)+Vector3.UP*.24*u,u*2.72*(1.-smoothstep(.64,1.,u)))
			gesture=pow(.5+.5*cos(beat*6.),4.)
			pitch=-.19*gesture
			stride=0.
		20: # Probe, water and watch the tiny sprout bloom.
			var plant := _window(t,.14,.46,.1)
			_place(.11*s,base,-.25*rest)
			head=.36*plant-.31*jump
			pitch=.065*plant
			_prop(pad+outward*.54+Vector3.UP*.032,_window(t,.32,1.,.245))
			gesture=plant
		21: # Walk backwards up a little ramp and set the prize on the pile.
			var carry := smoothstep(.11,.51,t)-smoothstep(.72,.97,t)
			var turn := smoothstep(.53,.68,t)-smoothstep(.91,1.,t)
			_place(0.,base+.106+.264*carry,-.48+.88*carry,PI*(1.-turn))
			_prop(pad+Vector3.UP*.051,1.22)
			pitch=.23*(1.-turn)
			extension=carry
			gesture=_window(t,.6,.91,.09)
		22: # Tarsal grip along the log continues around its underside.
			var roll := PI*_window(t,.21,.8,.177)
			var axis := .94*advance-.47
			var curved := .095*sin(advance*PI)
			_place(curved+.248*sin(roll),.42+.25*cos(roll),axis,PI*(smoothstep(.4,.55,t)-smoothstep(.94,1.,t)))
			_prop(pad+Vector3.UP*.42)
			lean=roll
			gesture=sin(roll)
		23: # Throw the false eyes wide, then float back down to the original bloom.
			var up := smoothstep(.14,.34,t)-smoothstep(.49,.973,t)
			point=origin+cup+Vector3.UP*(.05+1.52*up)+outward*1.12*up+aside*s*.41*up
			yaw=atan2(outward.x,outward.z)+.67*s
			lift=up
			gesture=_window(t,.262,.63,.051)
			pitch=-.37*gesture
		24: # Procession, bow, salute and a measured about-face.
			var bow := _window(t,.39,.58,.072)
			var salute := _window(t,.6,.79,.067)
			_place(0.,base+.12*salute,-.41+.84*advance,PI*(smoothstep(.68,.8,t)-smoothstep(.93,1.,t)))
			pitch=.51*bow-.47*salute
			head=.29*bow
			extension=salute
			stride=1.-rest
		25: # Vault the cap in both directions with folded knees at touchdown.
			var u := fmod(t*2.,1.)
			var air := smoothstep(.19,.76,u)
			var z := lerpf(-.65,.65,air)*(1. if t<.5 else -1.)
			lift=sin(PI*air)
			extension=_window(u,.04,.26,.075)+_window(u,.71,.93,.062)
			_place(.12*sin(beat*2.),base+1.16*lift,z,PI*(smoothstep(.41,.49,t)-smoothstep(.9,.995,t)))
			_prop(pad+Vector3.UP*.023,1.17)
			pitch=-.43*sin(air*TAU)
		26: # Bow tie with a pair of true flower contacts.
			var move := .5-.5*c
			var fly := sin(move*PI)
			point=origin+cup.lerp(landing,move)+outward*(.64*fly+.53*sin(beat*2.))+Vector3.UP*(1.16*fly)
			yaw=atan2(aside.x,aside.z)+PI*(smoothstep(.44,.56,t)-smoothstep(.91,.999,t))
			lean=.57*sin(beat*2.)
			lift=fly
			gesture=fly
		27: # Hover at a constant offset while the drinking straw reaches down.
			var rocket := _window(t,.63,.963,.124)
			point=origin+cup+outward*(.76+1.3*rocket)+Vector3.UP*(.71+.86*rocket)
			yaw=atan2(-outward.x,-outward.z)
			extension=_window(t,.07,.624,.135)
			head=.115*extension
			lean=.29*rocket
		28: # Aim a warm reflection at the path by tilting the shield.
			_place(0.,base,0.,.41*s)
			_prop(pad+aside*s*.72+outward*(.81+.21*sin(2.*beat))+Vector3.UP*.043,1.+.31*c,beat)
			lean=.27*s
			gesture=.5+.5*c
			stride=0.
		29: # A parasol turn, still at full extension, then fold to a T.
			var spin := TAU*2.*smoothstep(.22,.68,t)
			_place(.37*s,high-.34+1.09*rest,.26*c,spin)
			extension=rest
			lean=.24*sin(3.*beat)
	settle=1.-lift if flyer else 0.

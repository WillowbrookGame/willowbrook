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
	cycles=31+(k%13)+kind*7


static func _window(t: float, start: float, end: float, ease: float) -> float:
	return smoothstep(start,start+ease,t)*(1.-smoothstep(end-ease,end,t))


func sample(seconds: float) -> void:
	var t := fposmod(seconds*cycles/600.+offset,1.)
	beat=t*TAU
	match kind:
		0: _twig(t)
		1: _stag(t)
		2: _glass(t)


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

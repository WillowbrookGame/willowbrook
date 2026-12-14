extends "camper_pose.gd"
## One reversible overlay shared by the local walker and visiting campers.
const CASE=preload("bug_case.glb")
const TRAIL=preload("res://game/firefly/trail.gd")
var op: String
var age := 0.
var palm := Vector3(-.06,.35,.19)
var tray: Node3D
var lid: Node3D


func mount(model: Node3D, action: String) -> void:
	op=action
	rig=model.get_node("TrailWalker/Skeleton3D")
	rig.add_child(self)
	if op=="place":
		tray=CASE.instantiate()
		add_child(tray)
		tray.hide()
		lid=tray.get_node("Lid")
		lid.position=Vector3(0,.178,-.14)
		for part in tray.get_children(): part.material_override=TRAIL.paint()


func _process_modification() -> void:
	var breath := sin(age*3.85)
	if op=="cheer":
		var w := smoothstep(0.,.3,age)*(1.-smoothstep(1.1,1.72,age))
		var toss := smoothstep(.42,.85,age)
		_turn("torso",Vector3(.12-.28*toss,0.,0.)*w)
		_turn("head",Vector3(-.18,0.,.08*breath)*w)
		for s in [-1,1]:
			_hand("right" if s<0 else "left",Vector3(s*(.055+.162*toss),.275+.302*toss,.184-.076*toss),w,-s*.96)
		return
	if op=="place":
		_open_case()
		return
	var hold := smoothstep(.02,.98,age)*(1.-smoothstep(6.65,7.64,age))
	var lift := smoothstep(2.36,3.12,age)*(1.-smoothstep(5.78,6.4,age))
	var tilt := .086*lift+.028*breath
	_turn("torso",Vector3(-.162-tilt*.42,-.075,-.041)*hold)
	_turn("head",Vector3(.286-.034*breath,-.17,.098*sin(2.17*age))*hold)
	var goal := Vector3(-.119+.009*breath,.292+.016*lift+.004*breath,.25-.008*lift)
	palm=_hand("right",goal,hold,1.38)+Vector3(0,0,.022*hold)
	_hand("left",palm+Vector3(.079,-.028,-.019),hold,-1.26)


func _open_case() -> void:
	var reach := smoothstep(0.,.46,age)
	var present := smoothstep(.32,1.04,age)*(1.-smoothstep(3.79,4.58,age))
	var weight := reach*(1.-smoothstep(4.46,4.99,age))
	var angle := -1.88*(smoothstep(1.08,1.72,age)*(1.-smoothstep(3.18,3.74,age)))
	_turn("torso",Vector3(-.14,-.25+.16*present,.058)*weight)
	_turn("head",Vector3(.302-.021*sin(age*4.),-.03,.07)*weight)
	var goal := Vector3(.18,.247,-.083).lerp(Vector3(.18,.236,.12),smoothstep(0.,.45,present))
	goal=goal.lerp(Vector3(.047,.251+.004*sin(age*3.),.218),smoothstep(.36,1.,present))
	var left := _hand("left",goal,weight,-1.24)
	var size := smoothstep(.28,.63,age)*(1.-smoothstep(4.36,4.69,age))
	tray.visible=size>.001
	tray.scale=Vector3.ONE*maxf(.001,size*.4)
	tray.rotation=Vector3(.1-.094*present,-.55-1.021*present,-.22*(1.-present))
	tray.position=left+Vector3(-.043,.035,.061)*size
	lid.rotation.x=angle
	var grip := tray.transform*(lid.transform*Vector3(.115,0.,.276))
	var release := smoothstep(1.62,1.95,age)*(1.-smoothstep(2.91,3.26,age))
	var side := Vector3(-.166,.36,.138)
	_hand("right",grip.lerp(side,release),present,.52-.72*release)
	palm=tray.transform*Vector3(.0,.106+.173*smoothstep(1.23,1.99,age),.012+.12*smoothstep(1.58,2.36,age))

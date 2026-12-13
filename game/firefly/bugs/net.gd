extends SkeletonModifier3D
## Pose after locomotion. SkeletonModifier restores the source clip each frame.
## Local axes are the walker's, +Z forward and -X the carrying side.
const NET = preload("willow_net.glb")
const BUG = preload("insect.gd")
const BOOK = preload("res://game/network/browser/bug_catalog.json")
var prop: Node3D
var rig: Skeleton3D
var silk: Array[ShaderMaterial]=[]
var palm := Vector3.ZERO
var pace := 0.
var creep := 0.
var lean := 0.
var stride := 0.
var clock := 0.
var age := 0.
var selected := false
var hidden := false
var action := ""
var token := ""
var result := ""
var height := .42
var focus := false
var warning := false
var leaves := 3
var captive: Node3D
var charm: MeshInstance3D
var depth := .176
var reach := Vector3.ZERO
var _lag := Vector3.ZERO
var _last := Vector3.ZERO
var _drift := 0.
var _yaw := 0.
var _light := StandardMaterial3D.new()
var _raised := false
signal discovered(item: Dictionary)


static func dress(net: Node3D) -> Array[ShaderMaterial]:
	var cloth: Array[ShaderMaterial]=[]
	for piece: MeshInstance3D in net.get_children():
		for i in piece.mesh.get_surface_count():
			var mat := piece.mesh.surface_get_material(i) as StandardMaterial3D
			if piece.name=="Bag":
				var weave := ShaderMaterial.new()
				weave.shader=preload("fabric.gdshader")
				weave.set_shader_parameter("tint",mat.albedo_color)
				weave.set_shader_parameter("opacity",.14 if mat.resource_name=="Silk" else .72)
				piece.set_surface_override_material(i,weave)
				cloth.append(weave)
			else:
				var paint := mat.duplicate() as StandardMaterial3D
				paint.emission_enabled=true
				paint.emission=paint.albedo_color
				paint.emission_energy_multiplier=.87 if mat.resource_name=="Jade" else .42
				piece.set_surface_override_material(i,paint)
	return cloth


func mount(model: Node3D, pack: float) -> void:
	rig=model.get_node("TrailWalker/Skeleton3D")
	rig.add_child(self)
	depth=pack
	prop=NET.instantiate()
	rig.add_child(prop)
	silk=dress(prop)
	prop.hide()
	charm=MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius=.397
	torus.outer_radius=.429
	torus.rings=40
	torus.ring_segments=6
	charm.mesh=torus
	charm.rotation.x=PI*.5
	charm.position.y=1.028
	_light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.albedo_color=Color("fff986")
	charm.material_override=_light
	prop.add_child(charm)
	active=false


func start(kind: String, key: String, elapsed := 0., level := .42) -> void:
	if token==key: return
	token=key
	action=kind
	result=""
	age=elapsed
	height=level
	_raised=false
	if captive:
		captive.queue_free()
		captive=null


func outcome(key: String, verdict: String, item: Dictionary) -> void:
	if token!=key or action!="sweep" or result!="": return
	result=verdict
	if verdict=="caught" and selected:
		captive=BUG.new()
		prop.add_child(captive)
		captive.form(item)
		captive.hide()


func ready_to_swing() -> bool:
	return selected and not hidden and action==""


func step(dt: float, out: bool, paused: bool, speed: float, tiptoe: bool, gait: AnimationPlayer) -> void:
	selected=out
	hidden=paused
	clock+=dt
	age+=dt
	if hidden or not out and action!="stow":
		action=""
		if captive:
			captive.queue_free()
			captive=null
	if action=="sweep":
		if result=="" and age>.365: age=.365
		if captive:
			captive.visible=age>.39 and age<1.49
			captive.animate(dt,0.,.23,true)
			if age>.67 and not _raised:
				_raised=true
				discovered.emit(captive.data)
		if age>=(1.78 if captive else .91):
			action=""
			if captive:
				captive.queue_free()
				captive=null
	elif age>.87: action=""
	active=not hidden and (selected or action=="stow")
	prop.visible=active
	if not active:
		_last=Vector3.ZERO
		return
	var smooth := 1.-exp(-10.*dt)
	pace=lerpf(pace,smoothstep(1.6,6.8,speed),smooth)
	creep=lerpf(creep,1. if tiptoe else 0.,smooth)
	lean=lerpf(lean,clampf(speed/1.45,0.,1.),smooth)
	var phase := gait.current_animation_position if gait.is_playing() else 0.
	stride=sin(TAU*phase/maxf(.01,gait.current_animation_length)) if gait.is_playing() else 0.
	var yaw := rig.global_rotation.y
	_drift=lerpf(_drift,clampf(angle_difference(yaw,_yaw)*.85,-.29,.29),smooth)
	_yaw=yaw
	charm.visible=(focus or warning) and action==""
	var pulse := pow(maxf(0.,cos(clock*19.)),4.) if leaves==1 and fmod(clock,1.32)<.56 else 0.
	var tremble := sin(clock*39.) if warning else 0.
	charm.scale=Vector3.ONE*(1.+.14*pulse+.048*tremble)
	_light.albedo_color=Color("ff8952") if warning else Color("fff779").lerp(Color.WHITE,.5+.5*sin(clock*9.))
	for i in 3:
		var bud := prop.get_node("Bud"+str(i)) as Node3D
		bud.visible=i<leaves
		bud.rotation.z=.15*sin(clock*4.+i)+.22*stride*lean+.46*tremble+.38*pulse
		bud.scale=Vector3.ONE*(1.+.4*pulse+.2*absf(tremble))
		bud.rotation.x=.28*cos(clock*3.+i)


func _turn(bone: String, angles: Vector3) -> void:
	var id := rig.find_bone(bone)
	var t := rig.get_bone_global_pose(id)
	t.basis=Basis.from_euler(angles)*t.basis
	rig.set_bone_global_pose(id,t)


# Two segments plus 18 mm from wrist to centre of mitten. Preserve the
# sampled sleeve twist and solve the lower arm towards the grip each frame.
func _hand(side: String, goal: Vector3, weight: float, roll: float) -> Vector3:
	var arm := rig.find_bone("arm-"+side)
	var fore := rig.find_bone("elbow-"+side)
	var hand := rig.find_bone("wrist-"+side)
	var a := rig.get_bone_global_pose(arm)
	var b := rig.get_bone_global_pose(fore)
	var c := rig.get_bone_global_pose(hand)
	var u := b.origin-a.origin
	var v := c.origin-b.origin
	var length := u.length()
	var lower := v.length()+.018
	var d := (c.origin+v.normalized()*.018).lerp(goal,weight)-a.origin
	var dist := clampf(d.length(),.028,length+lower-.00035)
	d=d.normalized()
	var pole := Vector3(-.74 if side=="right" else .74,-.82,-.84)
	var bend := pole.slide(d).normalized()
	var along := (length*length-lower*lower+dist*dist)/(2.*dist)
	var elbow := d*along+bend*sqrt(maxf(0.,length*length-along*along))
	var forearm := (d*dist-elbow).normalized()
	var q := Basis(Quaternion(v.normalized(),forearm))
	a.basis=Basis(Quaternion(u.normalized(),elbow.normalized()))*a.basis
	b=Transform3D(q*b.basis,a.origin+elbow)
	c=Transform3D(Basis(forearm,roll)*q*c.basis,b.origin+forearm*v.length())
	rig.set_bone_global_pose(arm,a)
	rig.set_bone_global_pose(fore,b)
	rig.set_bone_global_pose(hand,c)
	return c*Vector3(0,.018,0)


func _process_modification() -> void:
	if not prop.visible: return
	var breath := sin(clock*2.67)
	var bob := .011*breath+.026*stride*lean
	var trail := pace*(1.-creep)
	var grip := Vector3(-.207,.198+bob,.079+.026*stride*lean)
	var axis := Vector3(-.52+_drift,.79+bob,.42)
	var normal := Vector3(0.,.1,-1.)
	var tilt := .03*breath+.14*creep
	var twist := .1
	var look := 0.
	var roll := .09
	var weight := 1.
	var support := 0.
	var shrink := 1.
	var open := 1.
	var load := 0.
	var flip := 0.
	var sweep := 0.
	var contact_point := Vector3.ZERO
	var crossing := 0.
	grip=grip.lerp(Vector3(-.201,.205+bob*.72,-.085+.054*stride),trail)
	axis=axis.lerp(Vector3(-.51+_drift,.39+bob,-.81),trail)
	grip=grip.lerp(Vector3(-.178,.204+bob*.25,.124),creep)
	axis=axis.lerp(Vector3(-.35,.32,.9),creep)
	if action in ["draw","pickup","stow"]:
		var t := .87-age if action=="stow" else age
		var reaching := smoothstep(0.,.27,t)
		var forward := smoothstep(.29,.68,t)
		var settle := smoothstep(.60,.87,t)
		var pickup := action=="pickup"
		weight=reaching
		twist+=(-.65 if not pickup else .49)*(reaching-settle)
		tilt+=.17*(reaching-settle)
		look=.24*(reaching-settle)
		var behind := Vector3(-.162,.306,-minf(depth,.161))
		var pickup_point := rig.to_local(reach)
		var start_at := Vector3(clampf(pickup_point.x,-.222,-.042),.263,.157) if pickup else behind
		var lift := Vector3(-.254,.335,.053)
		var arc := start_at.lerp(lift,forward)
		arc.y+=sin(forward*PI)*.047
		grip=arc.lerp(grip,settle)
		axis=Vector3(-.14,.94,-.32).lerp(Vector3(-.57,.79,.18),forward).lerp(axis,settle)
		roll+=.62*(reaching-settle)
		support=.82*(reaching-settle) if pickup else .51*(forward-settle)
		open=1. if pickup else smoothstep(.29,.65,t)
		shrink=1. if pickup else .21+.79*smoothstep(.22,.59,t)
		prop.visible=t>=.30 if pickup else t>.235
	elif action=="sweep":
		var wind := smoothstep(0.,.12,age)
		var contact := smoothstep(.1,.21,age)
		var across := smoothstep(.16,.36,age)
		var caught := captive!=null
		var miss := result=="miss"
		var follow := smoothstep(.36,.53,age)
		var lift := smoothstep(.46,.86,age) if caught else 0.
		var recovery := smoothstep(1.38,1.78,age) if caught else smoothstep(.57,.91,age)
		sweep=1.-recovery
		var lead := wind*.46+smoothstep(.09,.17,age)*.54
		twist=lerpf(twist,-.54*wind+.99*across-.18*follow-.44*lift,sweep)
		tilt+=sweep*(.19*contact+.11*follow-.17*lift)
		look=sweep*(.23*contact+.19*follow-.25*lift)
		roll+=sweep*(.43*wind-.9*across+.66*lift)
		var high := smoothstep(.35,1.32,height)
		var hand := Vector3(-.221,.277+.027*high,.003).lerp(Vector3(-.052,.165+.148*high,.163),contact)
		hand.x+=.071*across
		hand.y-=.027*follow
		hand.z-=.042*follow
		var aimed := Vector3(-.269,.274,.068).lerp(hand,lead)
		var index := clampf((age-.16)*20.,0.,3.999)
		var line: Array=BOOK.data.arc
		var a: Array=line[int(index)]
		var b: Array=line[int(index)+1]
		var rim := Vector3(lerpf(a[0],b[0],fmod(index,1.)),maxf(.403,height),lerpf(a[1],b[1],fmod(index,1.)))*.4
		if caught:
			rim=rim.lerp(Vector3(.23,.184+.14*high,.426),follow)
			load=sin(follow*PI)*.29+lift*.13
		else:
			rim=rim.lerp(Vector3(.48,.21,.16) if miss else Vector3(.35,.26,.31),follow)
			flip=sin(smoothstep(.39,.73,age)*PI) if miss else 0.
			if miss:
				_turn("arm-left",Vector3(.58,-.38,-.33)*follow*sweep)
				_turn("leg-left",Vector3(-.26,0.,.09)*follow*sweep)
		contact_point=rim
		crossing=smoothstep(.09,.16,age)*(1.-smoothstep(.36,.52,age))
		var cross_axis := Vector3(-.84,.44,.34).lerp((rim-aimed).normalized(),smoothstep(.085,.16,age))
		grip=grip.lerp(aimed.lerp(Vector3(-.043,.244,.114),lift),wind*sweep)
		axis=axis.lerp(cross_axis.lerp(Vector3(-.53,.75,.58),lift),wind*sweep)
		normal=normal.lerp(Vector3(-.86,-.16,lerpf(-.57,.68,across)-.31*follow).lerp(Vector3(.15,0.,-1.),lift),wind*sweep)
		support=lift*sweep
		if captive:
			var perch := Vector3(-.19,1.025-.31*lift,-.05-.04*sin(clock*17))
			captive.position=perch.lerp(Vector3(.02,.13,-.12),smoothstep(1.22,1.5,age))
			captive.rotation=Vector3(.24,PI+.18*sin(clock*5.),.08)
			captive.scale=Vector3.ONE*.91*maxf(.01,smoothstep(.38,.61,age)-smoothstep(1.26,1.52,age))
	if creep>.001:
		# Lower the chest inside the stride without moving the foot tracks.
		var spine := rig.find_bone("torso")
		var pose := rig.get_bone_global_pose(spine)
		pose.origin.y-=.024*creep
		rig.set_bone_global_pose(spine,pose)
	_turn("torso",Vector3(tilt,twist,.09*creep+.068*sweep)*weight)
	_turn("head",Vector3(look-.46*tilt,-.61*twist,.062*support)*weight)
	palm=_hand("right",grip,weight,roll)
	var y := axis.normalized()
	if crossing>0.:
		# The IK reach clamps for different strides. Aim from the actual hand.
		y=y.slerp((contact_point-palm).normalized(),crossing)
	var x := y.cross(normal).normalized()
	if x.length_squared()<.5: x=Vector3.RIGHT.slide(y).normalized()
	var frame := Basis(x,y,x.cross(y))
	prop.transform=Transform3D(frame.scaled(Vector3.ONE*.4*shrink),palm)
	if support>.001:
		_hand("left",palm+y*.046+Vector3(.043,0.,0.),support,-.22*support)
	prop.get_node("Hoop").scale=Vector3(.09+.91*open,1.-.09*load,1.)
	prop.get_node("Bag").scale=Vector3(.09+.91*open,1.,.08+.92*open)
	var rim_pos := palm+y*.411*shrink
	var slip := Vector3.ZERO if _last==Vector3.ZERO else (_last-rim_pos).limit_length(.1)
	_last=rim_pos
	_lag=_lag.lerp(slip,.32)
	var sag := y.dot(Vector3.UP)
	var pull := frame.inverse()*(_lag*2.2+Vector3.DOWN*(.14+.16*absf(sag)))
	pull.z-=flip*.9
	for mat in silk:
		mat.set_shader_parameter("pull",pull)
		mat.set_shader_parameter("flex",load+.055*sin(clock*23.)*support)

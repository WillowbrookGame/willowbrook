extends Node3D
const BUG = preload("insect.gd")
const GEO = preload("res://game/zone_geometry.gd")
const TRAIL = preload("res://game/firefly/trail.gd")
const CENTRE := Vector3(172,0,0)
const GOLD := Color("ffbf58")
const WOOD := Color("895054")
const BLUE := Color("205062")
var residents := {}
var _roster: Array=[]
var title: Label3D


const ART=preload("glasshouse.gd")
const HALL=preload("conservatory.glb")
const PAINT=preload("conservatory.gdshader")
const ROUTINE=preload("garden_motion.gd")
const RULES=preload("rules.gd")
const EXIT=Vector3(0,0,17.54)
const ENTRANCE=Vector3(0,.07,11.5)
const DETAIL_LIMIT=18
const LIGHT_DETAIL=6
var _bank := 0
var detail_limit := DETAIL_LIMIT
var _slow := 0.
var _fast := 0.
const GARDENS=["Hollow Log","Honey Garden","Pink Willow","Mushroom Grove","Reed Garden","Crystal Falls"]
var plan: Dictionary=BUG.BOOK.data.museum
var bell := RULES.point(plan.bell)
var finish := 0.
var tracking := ""
var time := -1.
var detail := {}
var points := {}
var paint: Array[ShaderMaterial]=[]
var visits := preload("visits.gd").new()
var silk: MultiMesh
var stars: MultiMesh
var jewels: MultiMesh
var ribbon: MultiMesh
var shadows: MultiMesh
var acorns: MultiMesh
var bell_light := OmniLight3D.new()
var chime := false
var phases := {}


func _dots(total: int, override: Material=null) -> MultiMesh:
	var sphere := SphereMesh.new()
	sphere.radius=1.
	sphere.height=2.
	sphere.radial_segments=6
	sphere.rings=3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material=mat
	var set_of_points := MultiMesh.new()
	set_of_points.transform_format=MultiMesh.TRANSFORM_3D
	set_of_points.use_colors=true
	set_of_points.mesh=sphere
	set_of_points.instance_count=total
	set_of_points.visible_instance_count=0
	var node := MultiMeshInstance3D.new()
	node.multimesh=set_of_points
	node.material_override=override
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return set_of_points


func _petals(source: MeshInstance3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=39157
	var petals := MultiMesh.new()
	petals.transform_format=MultiMesh.TRANSFORM_3D
	petals.use_custom_data=true
	petals.mesh=source.mesh
	petals.instance_count=108
	for i in petals.instance_count:
		var a := rng.randf_range(0.,TAU)
		var point := RULES.point(plan.gardens[2])+Vector3(sin(a),0,cos(a))*rng.randf_range(1.4,5.3)
		var basis := Basis(Vector3.UP,a).scaled(Vector3.ONE*rng.randf_range(.74,1.33))
		petals.set_instance_transform(i,Transform3D(basis,point))
		petals.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1.))
	var node := MultiMeshInstance3D.new()
	node.multimesh=petals
	node.material_override=source.material_override
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb=AABB(RULES.point(plan.gardens[2])-Vector3(6.5,.25,6.5),Vector3(13.,7.5,13.))
	source.hide()
	add_child(node)


# All border prototypes use metres, with their painted side facing +Z.
# Instances of each design share a single draw across all the window bays.
func _borders(hall: Node3D) -> void:
	var rows := {}
	for name in ["Border0","Border1","Border2","Border3","Border4","Border5","Wisteria","Pendant","Urn"]:
		rows[name]=[]
	var rng := RandomNumberGenerator.new()
	rng.seed=4631
	var choices := [0,1,4,2,3,0,5,1,2,4,0,3,5,2,1,0,4]
	for s in [-1,1]:
		var side := Basis(Vector3.UP,-s*PI*.5)
		for j in 17:
			var at := Vector3(s*18.72,.46,j*2.-16.)
			var kind: int=choices[j if s>0 else (j+6)%17]
			var size := Vector3(1.,rng.randf_range(.84,1.18),.96)
			rows["Border"+str(kind)].append(Transform3D(side.scaled_local(size),at))
			if j%4==1:
				rows.Pendant.append(Transform3D(side,at+side.z*.54))
		for z in [-16.,-10.,-2.,6.,14.]:
			var vine := side.scaled_local(Vector3(rng.randf_range(.78,1.18),rng.randf_range(.88,1.05),1.))
			rows.Wisteria.append(Transform3D(vine,Vector3(s*19.33,.48,z*s)))
		for direction in [-1,1]:
			var face := Basis(Vector3.UP,PI if direction==1 else 0.)
			var start := 3 if direction==1 else 6
			var count := 6 if direction==1 else 4
			for j in count:
				var at := Vector3(s*(start+2.*j),.46,direction*16.62)
				var kind: int=choices[(j+direction*2+s*3+8)%17]
				var size := Vector3(1.,rng.randf_range(.88,1.13),.94)
				rows["Border"+str(kind)].append(Transform3D(face.scaled_local(size),at))
				if j==0 or j==count-1:
					rows.Pendant.append(Transform3D(face,at+face.z*.49))
			rows.Wisteria.append(Transform3D(face,Vector3(s*8.,.48,direction*17.28)))
			var corner := Vector3(s*15.83,0,direction*16.96)
			rows.Urn.append(Transform3D(face,corner))
			rows.Wisteria.append(Transform3D(face.scaled_local(Vector3(.89,.86,1.)),corner+Vector3.UP*.89))
			TRAIL.solid(self,corner+Vector3.UP*.98,Vector3(1.14,2.,1.14))
		var arch := Basis(Vector3.UP,PI).scaled_local(Vector3(.66,.9,.85))
		rows.Wisteria.append(Transform3D(arch,Vector3(s*3.68,.52,17.12)))
	var material := ShaderMaterial.new()
	material.shader=PAINT
	material.set_shader_parameter("batch",7)
	paint.append(material)
	# Give the pots and brasswork the same lighting, with no breeze.
	var still := material.duplicate() as ShaderMaterial
	still.set_shader_parameter("batch",8)
	paint.append(still)
	for name in rows:
		var source: MeshInstance3D=hall.get_node(name)
		source.hide()
		var variants: Array=rows[name]
		var batch := MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=source.mesh
		batch.instance_count=variants.size()
		for i in variants.size(): batch.set_instance_transform(i,variants[i])
		var bed := MultiMeshInstance3D.new()
		bed.name=name
		bed.multimesh=batch
		bed.material_override=still if name in ["Urn","Pendant"] else material
		bed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bed)


func build() -> void:
	position=CENTRE
	var hall := HALL.instantiate()
	add_child(hall)
	for batch in ["Gallery","Opal","Garden","Brook","Falls","Lights","Petals"]:
		var mesh: MeshInstance3D=hall.get_node(batch)
		var material := ShaderMaterial.new()
		material.shader=PAINT
		material.set_shader_parameter("batch",paint.size())
		paint.append(material)
		mesh.material_override=material
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if batch=="Petals": _petals(mesh)
	_borders(hall)
	TRAIL.solid(self,Vector3(0,-.18,0),Vector3(40,.36,36))
	for side in [-1,1]:
		# Keep campers and their camera boom on the path side of the window beds.
		TRAIL.solid(self,Vector3(side*18.85,3.,0),Vector3(2.28,6,36))
		TRAIL.solid(self,Vector3(side*8.,1.75,16.7),Vector3(12.,3.5,2.16))
		TRAIL.solid(self,Vector3(side*9.,1.75,-16.7),Vector3(8.,3.5,2.16))
		TRAIL.solid(self,Vector3(0,3.,side*17.8),Vector3(40,6,.5))
	TRAIL.solid(self,Vector3(0,1.8,-16.7),Vector3(10,3.6,2.4))
	TRAIL.solid(self,bell+Vector3.UP*.65,Vector3(.63,1.3,.63))
	for pt in plan.gardens:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var stem := CylinderShape3D.new()
		stem.radius=1.94
		stem.height=3.
		collider.shape=stem
		body.add_child(collider)
		add_child(body)
		body.position=RULES.point(pt)+Vector3.UP*1.5
	var doorway := ART.new()
	add_child(doorway)
	doorway.position=EXIT
	doorway.rotation.y=PI
	title=doorway.build_gate()
	bell_light.position=bell+Vector3.UP*2.16
	bell_light.omni_range=8.
	bell_light.light_color=Color("ffd6a2")
	bell_light.light_energy=.86
	add_child(bell_light)
	stars=_dots(144)
	silk=_dots(112)
	add_child(visits)
	visits.setup(self)
	jewels=_dots(int(plan.capacity)*3)
	ribbon=_dots(38)
	shadows=_dots(int(plan.capacity))
	acorns=_dots(int(plan.capacity)*3)
	var shade := shadows.mesh.material as StandardMaterial3D
	shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color=Color("19203362")


func update(data: Dictionary) -> void:
	var now: float=data.clock*.001
	var offset := fposmod(now-time+300.,600.)-300.
	if time<0 or absf(offset)>.38: time=now
	elif absf(offset)>.08: time+=offset*.2
	var left: float=data.get("showMs",0)*.001
	if left>0. and finish<=0.: chime=true
	if left==0. or absf(left-finish)>.23: finish=left
	# Web snapshots skip the list after acknowledgement. Solo keeps the
	# same array until a transfer replaces it. Timing and visits still tick.
	if not data.has("residents") or is_same(_roster,data.residents): return
	_roster=data.residents
	var n := _roster.size()
	var words: String=data.owner+"   •   "+str(n)+(" resident" if n==1 else " residents")
	if title.text!=words: ART.fit(title,words,2.4,.004)
	# Route assignment is based only on the shared roster, in save order.
	# Visitors with different frame rates see the same colors at the same beds.
	var count := [0,0,0,0,0,0]
	var soloists := [0,0]
	var keep := {}
	for item in data.residents:
		var key: String=item.id
		var bed: int=BUG.BOOK.data.species[int(item.kind)].garden
		# Overflow is useful when testing all 120 places with the initial rigs.
		for i in 6:
			if count[bed]<20: break
			bed=(bed+1)%6
		keep[key]=true
		if not residents.has(key):
			residents[key]={"item":item,"color":BUG.paint(item),"trim":BUG.paint(item,2),"motion":ROUTINE.new()}
		var r: Dictionary=residents[key]
		r.far_slot=-1
		r.bed=bed
		r.slot=count[bed]
		r.motion.assign(item,bed,r.slot)
		count[bed]+=1
		# A lead group performs by the bell. The rest dance in their gardens.
		var group := int(BUG.BOOK.data.species[int(item.kind)].flyer)
		r.order=soloists[group]
		soloists[group]+=1
	for key in keep:
		var r: Dictionary=residents[key]
		r.group_size=mini(12,soloists[int(BUG.BOOK.data.species[int(r.item.kind)].flyer)])
	for key in residents.keys():
		if keep.has(key): continue
		residents.erase(key)
		points.erase(key)
		phases.erase(key)
		_drop(key)
		if tracking==key: tracking=""


func _drop(key: String) -> void:
	if detail.has(key):
		detail[key].queue_free()
		detail.erase(key)


func _dot(set_of_points: MultiMesh, i: int, at: Vector3, size: Vector3, color: Color, yaw := 0.) -> void:
	set_of_points.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),at))
	set_of_points.set_instance_color(i,color)


# Trace two scalloped wings along a continuous closed path. The curve folds
# in depth to the beat and carries the real lead flyers through both loops.
const WING=[
	Vector2(.0,3.82),Vector2(.84,5.23),Vector2(2.66,6.42),Vector2(4.53,6.94),
	Vector2(5.08,6.36),Vector2(4.68,5.06),Vector2(3.62,4.14),Vector2(2.44,3.81),
	Vector2(3.51,3.13),Vector2(3.58,2.12),Vector2(2.82,1.23),Vector2(1.97,1.35),
	Vector2(1.09,2.21),Vector2(.0,3.82)]
var flutter := 0.


func _wing(t: float) -> Vector3:
	var u := fposmod(t,1.)*2.
	var side := 1. if u<1. else -1.
	var step := fposmod(u,1.)*(WING.size()-1)
	var i := int(step)
	var p: Vector2=WING[i].cubic_interpolate(WING[i+1],WING[maxi(i-1,0)],WING[mini(i+2,WING.size()-1)],step-i)
	return Vector3(side*p.x*cos(flutter),p.y,-3.35+p.x*sin(flutter))


func _show(progress: float, strength: float) -> void:
	stars.visible_instance_count=144 if strength>0. else 0
	silk.visible_instance_count=112 if strength>0. else 0
	if strength<=0.: return
	flutter=.23+.24*sin(progress*TAU*4.)+.2*visits.applause
	var keys := residents.keys()
	for i in 144:
		var u := i/144.
		var k := int(u*maxi(1,keys.size()))
		var col: Color=residents[keys[k]].color if keys.size() else Color("79ffe5").lerp(GOLD,.5+.5*sin(u*TAU*4.))
		var pulse := pow(.5+.5*cos(TAU*(u*8.-progress*6.)),4.)
		var radius := (.063+.064*pulse+.054*visits.applause)*strength
		_dot(stars,i,_wing(u),Vector3.ONE*radius,col.lightened(.29+.38*pulse))
	# Gold body, two curling antennae and a reflected loop for the walkers.
	for j in 8:
		_dot(silk,j,Vector3(0,2.77+j*.26,-3.35),Vector3.ONE*(.113+.014*j)*strength,GOLD)
	for s in [-1,1]:
		for j in 8:
			var a := j*.284
			var p := Vector3(s*(.12+.63*(1.-cos(a))),4.61+.81*sin(a),-3.35)
			_dot(silk,8+(8 if s>0 else 0)+j,p,Vector3.ONE*(.143 if j==7 else .058)*strength,Color("fff4ba"))
	for j in 88:
		var u := j/88.
		var p := _reflection(u)
		var pulse := pow(.5+.5*cos(TAU*(u*6.-progress*7.)),5.)
		_dot(silk,j+24,p,Vector3.ONE*(.041+.055*pulse)*strength,Color("6cffe1").lerp(GOLD,pulse))


func _reflection(u: float) -> Vector3:
	return Vector3(4.62*cos(u*TAU),.138,2.03+1.48*sin(u*TAU*2.))


func _guide(eye: Vector3) -> void:
	ribbon.visible_instance_count=0
	if not points.has(tracking) or visits.guests.has(tracking): return
	var target: Vector3=points[tracking]
	var start := Vector3(eye.x,.13,eye.z)
	var trail := clampi(int(start.distance_to(target)*2.),1,24)
	for j in trail:
		var f := (j+fmod(time*1.9,1.))/trail
		var p := start.lerp(target,f)+Vector3.UP*(.15+.3*sin(f*PI))
		_dot(ribbon,j,p,Vector3.ONE*.055,GOLD)
	for j in 14:
		var t := j*TAU/14.+time
		var p := target+Vector3(.53*cos(t),.76+.08*cos(t*3.),.53*sin(t))
		_dot(ribbon,trail+j,p,Vector3.ONE*.052,Color("fffac4"))
	ribbon.visible_instance_count=trail+14


# Ignore isolated loading stalls. Restoring detail needs sustained headroom,
# so walking along the edge of a bed does not keep rebuilding the same rigs.
func frame_budget(delta: float) -> void:
	var sample := minf(.1,delta)
	if detail_limit==DETAIL_LIMIT:
		_slow=maxf(0.,_slow+(sample if delta>.031 else -sample))
		if _slow>=.75:
			detail_limit=LIGHT_DETAIL
			_slow=0.
	else:
		_fast=maxf(0.,_fast+(sample if delta<.020 else -sample*2.))
		if _fast>=4.:
			detail_limit=DETAIL_LIMIT
			_fast=0.


func wander(dt: float, eye: Vector3) -> void:
	time=fposmod(time+dt,600.)
	finish=maxf(0.,finish-dt)
	var progress: float=1.-finish*1000./plan.showMs
	var strength := smoothstep(.02,.26,progress)*(1.-smoothstep(.76,1.,progress))
	for mat in paint: mat.set_shader_parameter("concert",strength)
	bell_light.light_energy=.83+.14*cos(time*2.)+strength*.56
	_show(progress,strength)
	var close := []
	var index := 0
	var nuts := 0
	_bank=1-_bank
	shadows.visible_instance_count=residents.size()
	for key in residents:
		var r: Dictionary=residents[key]
		var motion: ROUTINE=r.motion
		# Update alternate distant silhouettes on a slow display. Sample the
		# absolute room clock on the next frame so the route never drifts.
		# Acorns, performers, tracked bugs and hand visits always run live.
		r.rest=detail_limit==LIGHT_DETAIL and index%2==_bank and r.far_slot>=0 and motion.kind!=1 \
			and not visits.guests.has(key) and tracking!=key and (strength<=0. or r.order>=r.group_size) \
			and eye.distance_squared_to(points[key])>144.
		if r.rest:
			index+=1
			continue
		var flyer: bool=BUG.BOOK.data.species[int(r.item.kind)].flyer
		motion.sample(time)
		var at := motion.point
		if motion.kind==1 and not visits.guests.has(key) and strength<.1:
			var tilt := Vector3.UP.rotated(motion.aside,motion.roll*4.72)
			_dot(acorns,nuts,motion.nut,Vector3.ONE*.136,Color("f9b65c"))
			_dot(acorns,nuts+1,motion.nut+tilt*.071,Vector3.ONE*.115,Color("884238"))
			_dot(acorns,nuts+2,motion.nut+tilt*.192,Vector3.ONE*.034,Color("c77c46"))
			nuts+=3
		if strength>0.:
			var u: float=r.order/float(r.group_size)+progress
			if r.order<r.group_size:
				var stage := _wing(u)
				if not flyer:
					stage=_reflection(u)+Vector3.UP*.06
				at=at.lerp(stage,strength)
				at.y+=sin(strength*PI)*(2.15 if flyer else .25)
			else:
				at.y+=strength*(.7 if flyer else .14)*pow(maxf(0.,sin(11.*time+float(r.order))),3.)
		var invited := visits.guests.has(key)
		if invited: at=visits.detour(r,at)
		_dot(shadows,index,Vector3(at.x,.024,at.z),Vector3(.26,.006,.17),Color.WHITE)
		var prev: Vector3=points.get(key,at)
		var bearing := motion.yaw
		if (invited or strength>.1 and r.order<r.group_size) and prev.distance_squared_to(at)>.0000001:
			bearing=atan2(at.x-prev.x,at.z-prev.z)
		if invited:
			var visit: Dictionary=visits.guests[key]
			if visit.has("yaw"): bearing=lerp_angle(bearing,visit.yaw,visit.settle)
		points[key]=at
		phases[key]=lerp_angle(phases.get(key,bearing),bearing,1.-exp(-8.*dt))
		var d := at.distance_squared_to(eye)
		if invited or d<144. or key==tracking or residents.size()<=12:
			r.priority=-1000. if tracking==key else d-(6. if detail.has(key) else 0.)
			if strength>.5 and r.order<r.group_size: r.priority-=70.
			if invited: r.priority=-3000. if visits.local.get("id")==key else -2000.+d*.1
			close.append(key)
		index+=1
	acorns.visible_instance_count=nuts
	close.sort_custom(func(a,b):return residents[a].priority<residents[b].priority)
	# Keep hand visits and the finder's target in full detail even on slow displays.
	var priority_count := visits.guests.size()+int(tracking!="" and not visits.guests.has(tracking))
	var limit := clampi(priority_count,detail_limit,DETAIL_LIMIT)
	if close.size()>limit: close.resize(limit)
	for key in detail.keys():
		if key not in close: _drop(key)
	var far_count := 0
	for key in residents:
		var r: Dictionary=residents[key]
		if r.rest and r.far_slot==far_count:
			far_count+=3
			continue
		var at: Vector3=points[key]
		var yaw: float=phases[key]
		var flyer: bool=BUG.BOOK.data.species[int(r.item.kind)].flyer
		if key not in close:
			r.far_slot=far_count
			# One draw for distant residents. Keep individual colors and a
			# flapping silhouette instead of animating hundreds of tiny joints.
			_dot(jewels,far_count,at,Vector3(.13,.122,.29),r.color,yaw)
			far_count+=1
			for s in [-1,1]:
				var side: float=.237*s if flyer else .086*s
				var lift: float= .13+.08*r.motion.lift*cos(time*10.+r.slot) if flyer else .06
				_dot(jewels,far_count,at+Vector3(side,lift,0).rotated(Vector3.UP,yaw),Vector3(absf(side),.062,.19),r.trim,yaw)
				far_count+=1
			continue
		r.far_slot=-1
		if not detail.has(key):
			var model := BUG.new()
			add_child(model)
			model.form(r.item)
			detail[key]=model
		var bug: BUG=detail[key]
		var motion: ROUTINE=r.motion
		bug.position=at
		bug.rotation=Vector3(motion.pitch*(1.-strength),yaw,motion.lean*(1.-strength))
		var airborne := 0. if motion.kind==0 else lerpf(motion.lift,.68 if flyer else 0.,strength)
		var v: Dictionary=visits.guests.get(key,{})
		bug.scale=Vector3.ONE*v.get("size",1.32)
		if v.has("blend"):
			bug.rotation.x=lerpf(bug.rotation.x,v.pitch,smoothstep(0.,.4,v.blend))
			bug.rotation.z=lerpf(bug.rotation.z,v.roll,smoothstep(0.,.4,v.blend))
			airborne=lerpf(airborne,v.air,smoothstep(0.,.35,v.blend))
		var weight := (1.-strength)*(1.-smoothstep(.0,.4,v.get("blend",0.)))
		bug.animate(dt,0.,airborne,strength>.2 or motion.show_wings or v.get("settle",0.)>.7,motion,weight)
	jewels.visible_instance_count=far_count
	_guide(eye)

extends Node3D
const BUG = preload("insect.gd")
const GEO = preload("res://game/zone_geometry.gd")
const TRAIL = preload("res://game/firefly/trail.gd")
const CENTRE := Vector3(172,0,0)
const GOLD := Color("ffbf58")
const WOOD := Color("895054")
const BLUE := Color("205062")
var residents := {}
var title: Label3D


static func pebble(parent: Node3D, at: Vector3, radii: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var gem := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments=9
	shape.rings=5
	shape.radius=1.
	shape.height=2.
	gem.mesh=shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mat.emission_enabled=glow
	mat.emission=color
	gem.material_override=mat
	gem.scale=radii
	gem.position=at
	parent.add_child(gem)
	return gem


static func arch(parent: Node3D, at: Vector3, text: String) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.position=at
	GEO.box(root,"Panels",Vector3(0,1.1,0),Vector3(1.72,2.2,.18),BLUE)
	for side in [-1,1]:
		GEO.box(root,"Frame",Vector3(side*.92,1.23,0),Vector3(.17,2.46,.34),WOOD)
		GEO.box(root,"Inlay",Vector3(side*.08,1.07,.105),Vector3(.034,2.14,.035),GOLD)
		pebble(root,Vector3(side*.24,.98,.18),Vector3.ONE*.096,GOLD,true)
		for k in 2:
			pebble(root,Vector3(side*.226,1.66+.31*k,.121),Vector3(.17+.05*k,.105+.033*k,.054),
				Color("ffac73") if k else Color("59e2ba"),true).rotation.z=side*(.62 if k else -.43)
		var truss := Node3D.new()
		root.add_child(truss)
		truss.position=Vector3(side*.56,2.75,0)
		truss.rotation.z=-.48*side
		GEO.box(truss,"Eave",Vector3.ZERO,Vector3(1.39,.15,.47),Color("309a94"))
		pebble(root,Vector3(side*.93,2.13,.24),Vector3(.094,.17,.094),GOLD,true)
	GEO.box(root,"Sign",Vector3(0,2.38,.13),Vector3(2.14,.45,.19),WOOD)
	TRAIL.sign_at(root,Vector3(0,2.37,.24),text,.0044)


const HALL=preload("conservatory.glb")
const PAINT=preload("conservatory.gdshader")
const ROUTINE=preload("garden_motion.gd")
const RULES=preload("rules.gd")
const EXIT=Vector3(0,0,17.54)
const ENTRANCE=Vector3(0,.07,11.5)
const DETAIL_LIMIT=18
const GARDENS=["Hollow Log","Honey Garden","Pink Willow","Mushroom Grove","Reed Garden","Crystal Falls"]
var plan: Dictionary=BUG.BOOK.data.museum
var bell := RULES.point(plan.bell)
var finish := 0.
var tracking := ""
var time := -1.
var detail := {}
var points := {}
var paint: Array[ShaderMaterial]=[]
var stars: MultiMesh
var jewels: MultiMesh
var ribbon: MultiMesh
var shadows: MultiMesh
var acorns: MultiMesh
var bell_light := OmniLight3D.new()
var chime := false
var phases := {}


func _dots(total: int) -> MultiMesh:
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
	var doorway := Node3D.new()
	add_child(doorway)
	doorway.position=EXIT
	doorway.rotation.y=PI
	arch(doorway,Vector3.ZERO,"Back to Woods")
	title=TRAIL.sign_at(doorway,Vector3(0,3.62,.33),"",.0059)
	bell_light.position=bell+Vector3.UP*2.16
	bell_light.omni_range=8.
	bell_light.light_color=Color("ffd6a2")
	bell_light.light_energy=.86
	add_child(bell_light)
	stars=_dots(144)
	jewels=_dots(int(plan.capacity)*3)
	ribbon=_dots(38)
	shadows=_dots(int(plan.capacity))
	acorns=_dots(int(plan.capacity)*3)
	var shade := shadows.mesh.material as StandardMaterial3D
	shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color=Color("19203362")


func update(data: Dictionary) -> void:
	var n: int=data.residents.size()
	var words: String=data.owner+"   •   "+str(n)+(" resident" if n==1 else " residents")
	if title.text!=words: title.text=words
	var now: float=data.clock*.001
	var offset := fposmod(now-time+300.,600.)-300.
	if time<0 or absf(offset)>.38: time=now
	elif absf(offset)>.08: time+=offset*.2
	var left: float=data.get("showMs",0)*.001
	if left>0. and finish<=0.: chime=true
	if left==0. or absf(left-finish)>.23: finish=left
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


# Four loops meet at the body. The live specimens lead their own colors
# around the arch. Even a single resident can illuminate the whole outline.
func _wing(t: float) -> Vector3:
	var a := TAU*t
	return Vector3(5.36*sin(a)*(.69+.31*cos(a)),4.26+2.37*sin(2.*a)*sin(a)*1.45,-3.35+.48*sin(3.*a))


func _show(progress: float, strength: float) -> void:
	stars.visible_instance_count=144 if strength>0. else 0
	if strength<=0.: return
	var keys := residents.keys()
	for i in 144:
		var u := i/144.
		var k := int(u*maxi(1,keys.size()))
		var col: Color=residents[keys[k]].color if keys.size() else Color("79ffe5").lerp(GOLD,.5+.5*sin(u*TAU*4.))
		var pulse := pow(.5+.5*cos(TAU*(u*8.-progress*6.)),4.)
		var radius := (.046+.058*pulse)*strength
		_dot(stars,i,_wing(u),Vector3.ONE*radius,col.lightened(.29+.38*pulse))


func _guide(eye: Vector3) -> void:
	ribbon.visible_instance_count=0
	if not points.has(tracking): return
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
	shadows.visible_instance_count=residents.size()
	for key in residents:
		var r: Dictionary=residents[key]
		var flyer: bool=BUG.BOOK.data.species[int(r.item.kind)].flyer
		var motion: ROUTINE=r.motion
		motion.sample(time)
		var at := motion.point
		if motion.kind==1:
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
					stage=Vector3(4.92*cos(u*TAU),.195,2.68+1.23*sin(u*TAU))
				at=at.lerp(stage,strength)
				at.y+=sin(strength*PI)*(2.15 if flyer else .25)
			else:
				at.y+=strength*(.7 if flyer else .14)*pow(maxf(0.,sin(11.*time+float(r.order))),3.)
		_dot(shadows,index,Vector3(at.x,.024,at.z),Vector3(.26,.006,.17),Color.WHITE)
		var prev: Vector3=points.get(key,at)
		var bearing := motion.yaw
		if strength>.1 and r.order<r.group_size and prev.distance_squared_to(at)>.0000001:
			bearing=atan2(at.x-prev.x,at.z-prev.z)
		points[key]=at
		phases[key]=lerp_angle(phases.get(key,bearing),bearing,1.-exp(-8.*dt))
		var d := at.distance_squared_to(eye)
		if d<144. or key==tracking or residents.size()<=12:
			r.priority=-1000. if tracking==key else d-(6. if detail.has(key) else 0.)
			if strength>.5 and r.order<r.group_size: r.priority-=70.
			close.append(key)
		index+=1
	acorns.visible_instance_count=nuts
	close.sort_custom(func(a,b):return residents[a].priority<residents[b].priority)
	if close.size()>DETAIL_LIMIT: close.resize(DETAIL_LIMIT)
	for key in detail.keys():
		if key not in close: _drop(key)
	var far_count := 0
	for key in residents:
		var r: Dictionary=residents[key]
		var at: Vector3=points[key]
		var yaw: float=phases[key]
		var flyer: bool=BUG.BOOK.data.species[int(r.item.kind)].flyer
		if key not in close:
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
		if not detail.has(key):
			var model := BUG.new()
			add_child(model)
			model.form(r.item)
			model.scale=Vector3.ONE*1.32
			detail[key]=model
		var bug: BUG=detail[key]
		var motion: ROUTINE=r.motion
		bug.position=at
		bug.rotation=Vector3(motion.pitch*(1.-strength),yaw,motion.lean*(1.-strength))
		var airborne := 0. if motion.kind==0 else lerpf(motion.lift,.68 if flyer else 0.,strength)
		bug.animate(dt,0.,airborne,strength>.2 or motion.show_wings,motion,1.-strength)
	jewels.visible_instance_count=far_count
	_guide(eye)

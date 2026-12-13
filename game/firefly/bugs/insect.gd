extends Node3D
## The same instance builder paints the trail, net, specimen viewer and conservatory.
const BOOK = preload("res://game/network/browser/bug_catalog.json")
const MODELS = [
	preload("twig.glb"),preload("stag.glb"),preload("glass.glb"),
	preload("species/button.glb"),preload("species/honeycap.glb"),preload("species/popcorn.glb"),
	preload("species/moonveil.glb"),preload("species/ripple.glb"),preload("species/reedtail.glb"),
	preload("species/mirror.glb"),preload("species/ribbon.glb"),preload("species/jewel.glb"),
	preload("species/pebble.glb"),preload("species/foam.glb"),preload("species/slate.glb"),
	preload("species/lantern.glb"),preload("species/rose.glb"),preload("species/petal.glb"),
	preload("species/orchid.glb"),preload("species/harp.glb"),preload("species/velvet.glb"),
	preload("species/acorn.glb"),preload("species/bark.glb"),preload("species/atlas.glb"),
	preload("species/royal.glb"),preload("species/pogo.glb"),preload("species/patchwork.glb"),
	preload("species/comet.glb"),preload("species/sunshield.glb"),preload("species/plume.glb"),
]
const PERFORMANCE=preload("performance.gd")
const COLORS = [
	["Peach blossom","fb857b","ffdb74","c02c84"],
	["Kingfisher","208ee3","ffcc53","7df8fa"],
	["Apple mint","55efb2","fff27c","16869d"],
	["Mulberry","9950df","ffad72","ef53ad"],
	["Sun drop","ffc137","ff7d41","774069"],
	["Bluebell","5f77ff","ffbaff","34eaca"],
	["Watermelon","ff557f","89ffbe","713994"],
	["Icy plum","97f5ff","ea92ff","424ac8"]]
var data: Dictionary
var kind: int
var body: Node3D
var parts := {}
var phase := 0.0
var alert := 0.
var flight := 0.
var span := 0.
var _flutter := 0.
var wild_clock := -1.
var rig: PERFORMANCE


static func title(item: Dictionary) -> String:
	return BOOK.data.species[int(item.kind)].name


static func color_name(item: Dictionary) -> String:
	return COLORS[int(item.seed)%COLORS.size()][0]


static func paint(item: Dictionary, channel := 1) -> Color:
	var seed_id := int(item.seed)
	var base := Color(COLORS[seed_id%COLORS.size()][channel])
	return Color.from_hsv(fposmod(base.h+float((seed_id>>4)%21-10)/360.,1.),base.s,base.v)


func form(item: Dictionary) -> void:
	data=item
	kind=int(item.kind)
	phase=(int(item.seed)%113)*.13
	body=MODELS[kind].instantiate()
	add_child(body)
	if kind>=3:
		rig=PERFORMANCE.new()
		rig.setup(self,item,paint(item),paint(item,2),paint(item,3))
		animate(0.,0.,0.)
		return
	var masks := {"Body":paint(item),"Trim":paint(item,2),"Spot":paint(item,3)}
	var materials := {}
	for part: MeshInstance3D in body.get_children():
		parts[part.name]=part
		for i in part.mesh.get_surface_count():
			var source: Material=part.mesh.surface_get_material(i)
			var key := source.resource_name
			if not materials.has(key):
				if key=="Glass":
					var pane := ShaderMaterial.new()
					pane.shader=preload("glass.gdshader")
					pane.set_shader_parameter("pane",paint(item).lightened(.21))
					materials[key]=pane
				else:
					var mat := source.duplicate() as StandardMaterial3D
					mat.albedo_color=masks.get(key,mat.albedo_color)
					mat.emission_enabled=true
					mat.emission=mat.albedo_color
					mat.emission_energy_multiplier=1.6 if key=="Light" else (.62 if key in masks else .43)
					mat.roughness=.28 if kind==1 else .61
					materials[key]=mat
			part.set_surface_override_material(i,materials[key])
	animate(0.,0.,0.)


func animate(delta: float, warning: float, airborne: float, show := false,
		routine: RefCounted=null, weight := 0.) -> void:
	phase+=delta
	var t: float=phase if not routine else routine.beat*4.
	alert=lerpf(alert,warning,1.-exp(-13.*delta))
	flight=move_toward(flight,airborne,delta*4.8)
	if rig:
		rig.pose(self,delta,show,routine,weight)
		return
	var twitch := pow(maxf(0.,cos(11.*t)),6.)*alert
	var inspecting := .5+.5*sin(2.4*t)
	var fans := .5+.5*cos(3.5*t)
	# Separate cover hinges. Delay the flight feathers until clear of the shell.
	span=move_toward(span,maxf(flight,(.8+.2*fans) if show else .26*alert),delta*5.)
	_flutter+=delta*(5.5+flight*24.)
	body.position.y=.009*sin(t*4.)+.022*alert+(.07*sin(t*3.) if kind==2 else 0.)
	body.rotation.z=.075*sin(3.*t) if kind==0 else .04*cos(t*4.)
	body.rotation.x=-.08*alert-.14*flight
	parts.Face.rotation=Vector3(-.18*inspecting-.35*alert-.19*twitch,.31*sin(1.75*t),.15*cos(2.1*t))
	if routine:
		body.position.y*=1.-weight*routine.settle
		parts.Face.rotation.x=lerp_angle(parts.Face.rotation.x,routine.head,weight)
	for side in ["L","R"]:
		var s := 1. if side=="L" else -1.
		var whisker: Node3D=parts["Feeler"+side]
		whisker.position=parts.Face.position+parts.Face.basis*Vector3(s*.037,-.0+.089,.073)
		whisker.basis=parts.Face.basis*Basis.from_euler(Vector3(.22*sin(5.*t+s)-.23*alert,0,s*(.22*alert+.16*cos(4.*t+s)+.3*twitch)))
		for j in 3:
			var leg: Node3D=parts["Leg"+side+str(j)]
			var step := t*(6. if kind==0 else 9.)+PI*(j+(1 if s>0 else 0))
			var stride := (.26+.74*pow(maxf(0.,sin(1.64*t)),2.)) if not show else .75
			if routine: stride=lerpf(stride,routine.stride*.84,weight)
			leg.rotation.z=s*(maxf(0.,sin(step))*.36*stride+flight*.5+(.32*alert if j==0 else 0.))
			leg.rotation.y=s*(stride*.28*cos(step)+.34*flight)
			if routine and j==0 and kind==0:
				leg.rotation.z+=s*weight*routine.lift*(.32+.16*sin(2.*t+s))
		if kind==0: continue
		var wing: Node3D=parts["Wing"+side]
		if kind==1:
			parts["Shell"+side].rotation=Vector3(.48*span,-.79*s*span,s*span*.54)
			wing.visible=span>.42
			wing.scale=Vector3.ONE*maxf(.01,smoothstep(.42,.94,span))
			wing.rotation.z=s*(.28+.46*sin(_flutter))
		else:
			wing.rotation.z=s*(.56+.5*sin(_flutter)+.17*alert)*(.62 if show else 1.)
			if routine: wing.rotation.z=lerpf(wing.rotation.z,s*(1.18+.22*cos(t)),weight*routine.settle)
			wing.rotation.x=-.09+.09*sin(t*3.)
			wing.rotation.y=s*(.19*flight-.05*sin(t))

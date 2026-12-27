extends Node3D
## The wreck has one shark. On the last haul it follows the shared cargo
## snapshot, including divers who have joined halfway through a chase.
const Shape := preload("res://game/scuba/turtle_art.gd").Shape
const UI := preload("res://game/scuba/dive_style.gd")
const ROUND := preload("res://game/scuba/cargo_round.gd")
var meter := preload("res://game/scuba/turtle_hint.gd").new()
var button := Button.new()
var plume := MultiMeshInstance3D.new()
var kelp: StandardMaterial3D
var cargo: Node3D
var rules: Dictionary = ROUND.RULES.data.shark
var _return_time := 0.0
var _lit := false
var _s := 1.0

func setup(owner_cargo: Node3D) -> void:
	cargo = owner_cargo
	name = "MailboatCover"
	cargo.add_child(self)
	cargo.reef.hud.add_child(meter)
	button.name = "BubbleDecoy"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(distract)
	cargo.reef.hud.add_child(button)
	button.hide()
	cargo.reef.wildlife.build_bubbles(plume,self)
	_kelp()

func _kelp() -> void:
	# Sloping beds with an open core. No solid colliders to snag a loose tube.
	var blades := Shape.new()
	var stones := Shape.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 379
	for patch in rules.kelp:
		for i in 54:
			var a := i*TAU/54
			var outward := Vector3(cos(a),0,sin(a))
			var root := Vector3(patch[0],0,patch[1])+outward*rng.randf_range(1.29,rules.radius)
			root.y = cargo.reef.art.floor_at(root)-.15
			var height := rng.randf_range(2.1,rules.height)
			var side := outward.rotated(Vector3.UP,rng.randf_range(-1.1,1.1))
			var edge := side*.14
			var base := root
			if i%3==0:
				stones.oval(root,Vector3(.57,.54,.64),Color("#245975"),7)
			for j in 7:
				var t := (j+1)/7.0
				var tip := root + Vector3.UP*t*height + outward*(.26*sin(t*6+a)+.23*t)
				var rim := side*(.08+.15*sin(t*PI))*(1-smoothstep(.72,1,t))
				var tint := Color("#04776b").lerp(Color("#a6ff99"),t*t)
				blades.tri(base-edge,base+edge,tip+rim,tint)
				blades.tri(base-edge,tip+rim,tip-rim,tint)
				base = tip
				edge = rim
	stones.build(self,"StoneBeds")
	kelp = blades.build(self,"MintKelp",.26).material_override as StandardMaterial3D
	kelp.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	kelp.distance_fade_min_distance = 1.75
	kelp.distance_fade_max_distance = 4.6

func layout(s: float, area: Vector2, row: float, touch: bool) -> void:
	_s = s
	meter.layout(s,area)
	UI.button(button,s,_lit)
	button.size = Vector2(135,44)*s
	button.position = Vector2(12,row+100)*s
	if touch or area.x<600:
		button.position = Vector2((area.x-135)*.5,area.y-72 if area.x>=440 else 264)*s

func nearby() -> bool:
	return cargo.state.has("guard") and cargo.local.guard.nearby(cargo.reef.diver.position)

func distract() -> void:
	if not nearby() or not cargo.reef.swim_controls_active() or cargo.state.guard.cool>0: return
	if cargo._online: cargo.reef._presence.cargo_action("decoy",int(cargo.state.round))
	else: cargo.local.request(1,cargo.reef.diver.position,"decoy",int(cargo.state.round))

func update(dt: float, blocked: bool, shark: Node3D, previous: Transform3D) -> void:
	meter.hide()
	var g: Dictionary = cargo.state.get("guard",{})
	button.visible = not blocked and nearby()
	plume.visible = g.get("mode")=="bubbles"
	if g.is_empty():
		if _return_time>0:
			shark.transform = previous.interpolate_with(shark.transform,minf(1,dt/_return_time))
			_return_time = maxf(0,_return_time-dt)
		return
	_return_time = 2.5
	var front := ROUND.point(g.front).normalized()
	if front.is_zero_approx(): front = Vector3.BACK
	var up := Vector3.RIGHT if absf(front.y)>.99 else Vector3.UP
	var body := Basis.looking_at(front,up,true)
	var at := ROUND.point(g.at)
	# Limit the first approach when switching from the wider wildlife circuit.
	var next := previous.origin.lerp(at,1-exp(-14*dt))
	shark.position = previous.origin.move_toward(next,dt*13)
	body = previous.basis.orthonormalized().slerp(body,1-exp(-8*dt))
	shark.basis = body.scaled(Vector3.ONE*4.65)
	if g.mode=="bubbles": _spray(ROUND.point(g.bait),rules.bubbles-g.left)
	if blocked: return
	var active: bool = cargo.towing or (cargo.tracking and cargo.reef.diver.position.distance_to(cargo._target)<8)
	if not button.visible and not active: return
	var delay := float(g.cool)
	if g.mode=="bump": delay = maxf(delay,g.left)
	button.disabled = delay>0
	var prefix := "" if cargo._touch else ("X   " if cargo.reef._pad_hint else "E   ")
	button.text = "Bubbles  %ds" % ceili(delay) if delay>0 else prefix+"Bubbles"
	var lit: bool = not button.disabled and g.mode in ["warning","chase"]
	if _lit!=lit:
		_lit = lit
		UI.button(button,_s,lit)
	var gap := at.distance_to(cargo._target)
	var danger := clampf(1-gap/rules.watch,0,1)
	var escape := "Drop bubbles or hide in kelp" if button.visible and not button.disabled else "Swim low into the green kelp"
	match g.mode:
		"watch": meter.display("Shark watching","Wait for a turn or drop bubbles",danger,true)
		"clear":
			if cargo.towing: meter.display("Out of sight","Keep low in the green kelp",1-danger,false)
			else: meter.display("Shark looking away","Good time to grab the tube",1-danger,false)
		"warning": meter.display("Spotted!",escape,1-g.left/rules.warning,true)
		"chase": meter.display("Shark chasing  ·  %d m" % ceili(gap),escape,danger,true)
		"cover": meter.display("Hidden","Slip away toward the net",1,false)
		"escape": meter.display("Out of sight","Head for the net",g.left/rules.hide,false)
		"bubbles": meter.display("Shark distracted","Move away from the bubbles",g.left/rules.bubbles,false)
		"bump":
			if cargo.state.lead: meter.display("Tube saved!","Swim for the net",g.left/rules.grace,false)
			else: meter.display("Bump!  Tube loose","Swim close and catch it",g.left/rules.grace,true)
		"safe":
			if button.visible: meter.display("Past the shark","Swim up to the net",1,false)

func _spray(at: Vector3, age: float) -> void:
	plume.position = at
	for i in plume.multimesh.instance_count:
		var t := fposmod(age*.56+i*.618,1.0)
		var a := 1.78*i+t*3.6
		var p := Vector3(cos(a)*(.35+t),4.2*t,sin(a)*(.35+t))
		var size := (.19+.09*sin(i*3.7))*smoothstep(0,.2,age)*(1-smoothstep(.78,1,t))
		plume.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*maxf(.001,size)),p))

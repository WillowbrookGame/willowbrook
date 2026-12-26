extends "res://game/balloon_climb/hud.gd"
## A plan view keeps steering screen-relative even as the lens swings
## behind the canopy. Its outer circle is the current ring's hit radius.
var flight: Node3D

func _process(dt: float) -> void:
	tick+=dt
	ttl-=dt
	if tick>=.03:
		queue_redraw()
		tick = 0

func _draw() -> void:
	if not is_instance_valid(flight): return
	var s := maxf(factor,minf(size.x/1120,size.y/680))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*s)
	var view := size/s
	var mid := view.x*.5
	var small := view.x<650
	if flight.warming: return
	var pad: bool = flight.town._gamepad.device>=0
	var touch: bool = flight.stick.visible and not pad
	if flight.landed:
		_tag(flight.result,mid,view.y*.16,14 if small else 20,GOLD)
		var earned: int = flight.climb_stars+flight.ring_stars+flight.landing_stars
		var summary := "Climb %d   •   Rings %d   •   Total %d Stars"%[flight.climb_stars,flight.ring_stars,earned]
		_tag("Some Stars could not be saved" if flight.save_failed else summary,mid,view.y*.16+43,14,MINT)
		return
	if not flight.launched:
		_box(Vector2(14,14),182,72,INK,15)
		_label("ORBIT    /    400 km",28,39,14,MINT)
		_label("Skydive home",28,70,21,GOLD)
		var text := "Steer with WASD or arrows"
		if pad: text = "Steer with the left stick"
		elif flight.Fit.touch_available(): text = "Steer with your thumbstick"
		_tag(text,mid,view.y-178,16,WHITE)
		_tag("Fly through the rings. Land on the bullseye.",mid,view.y-139,14 if small else 16,MINT)
		return
	var p: Vector3 = flight.player.position
	var h := maxf(0,p.y)
	var total: int = flight.GATES.size()
	var n: int = flight.next
	var final := n==total
	if h>179 and h<235:
		draw_rect(Rect2(Vector2.ZERO,view),Color(.88,.97,1,1-smoothstep(1,28,absf(h-207))))
	if not flight.chute:
		# Streaks live at the edge of the frame so they never obscure a gate.
		for i in 24:
			var ray := Vector2.UP.rotated(i*2.4)
			var t := fposmod(flight.elapsed*1.3+i*.34,1.0)
			var v := Vector2(ray.x*view.x,ray.y*view.y)
			var a := view*.5+v*(.31+.34*t)
			draw_line(a,a+v*(.035*t),Color(1,1,1,.45*t),1.8)
	var goal: Vector3 = flight.FIELD
	var radius := float(flight.Stars.pad.edge)
	if not final:
		var gate: Vector4 = flight.GATES[n]
		goal = Vector3(gate.x,gate.y,gate.z)
		radius = gate.w
	var offset := Vector2(goal.x-p.x,goal.z-p.z)
	var gold: float = flight.FORKS.get(n,0.0)
	var col := GOLD if final else MINT
	# Draw the projected vertical footpoint even as the avatar banks.
	var at: Vector2 = flight.camera.unproject_position(Vector3(p.x,goal.y,p.z))/s
	if Rect2(Vector2.ZERO,view).has_point(at):
		draw_circle(at,7.5,INK,false,4)
		draw_circle(at,7.5,WHITE,false,1.7)
		draw_circle(at,2.5,GOLD)
	var w := 154 if small else 205
	_box(Vector2(14,14),w,82,INK,15)
	var mode := "GLIDE" if flight.chute else ("REENTRY" if h>320 else "FREEFALL")
	_label(mode,27,36,13,MINT)
	_label(Course.altitude(h),w-65,37,15,WHITE,72)
	_star(Vector2(34,58),10)
	_label("%d / 100"%flight.ring_stars,49,64,14 if small else 18,GOLD)
	_label("%d / %d"%[flight.hits,total],w-61,63,15,WHITE,70)
	for i in total:
		var width := (w-22.0)/total
		_box(Vector2(26+i*width,76),width-2,6,flight.marks[i] if i<n else GOLD if i==n else BLUE,2)
	if flight.chain>1: _tag("%d in a row"%flight.chain,14+w*.5,103,14,GOLD)
	var scope := Vector2(view.x-83,83)
	var k := 27/radius
	draw_circle(scope,69,INK)
	draw_circle(scope,63,BLUE,false,2)
	var start_h: float = flight.GATES[n-1].y if n>0 else flight.START.y
	var portion := clampf((h-goal.y)/(start_h-goal.y),0,1)
	if portion>.002: draw_arc(scope,64,-PI*.5,TAU*portion-PI*.5,56,col,3,true)
	var mark := scope+(offset*k).limit_length(40)
	draw_line(scope,mark,WHITE,1.6)
	if gold!=0:
		var sun := scope+((offset+Vector2(gold,0))*k).limit_length(40)
		draw_circle(sun,float(flight.Stars.RULES.data.goldRadius)*k,GOLD,false,3)
		_star(sun,6)
	draw_circle(mark,27,col,false,3)
	draw_circle(mark,10,col,false,1.2)
	draw_circle(scope,6,INK)
	draw_circle(scope,4.3,WHITE)
	var label := "+%d Stars"%flight.Stars.landing(offset.length()) if final else "Ring %d  •  +%d"%[n+1,flight.Stars.ring(n,false)]
	_tag(label,scope.x,139,13,col)
	var note := ""
	if flight.blocked_edge: note = "Edge of the drop zone   •   Turn back"
	elif ttl>0: _tag(flash_text,mid,103 if small else 22,16,tint)
	elif final: note = "Hold to flare just above the ground" if touch else ("Hold A to flare" if pad else "Hold Space to flare")
	elif flight.chute: note = "Steer through the low rings"
	elif h<=flight.EARLY_OPEN and not pad: note = "Pull now or auto-open" if touch else "E to open early"
	elif gold!=0: note = "Gold ring   •   10 Stars"
	elif n<2: note = "Steer the white dot inside the ring"
	elif n<4: note = "Hold BRAKE to slow down" if touch else ("Hold A to brake" if pad else "Hold Space to brake")
	if note!="":
		if small: _tag(note,mid,view.y-175,13,WHITE)
		else: _tag(note,mid,20,16,WHITE)
	if flight.chute:
		var x := mid-77
		_box(Vector2(x,view.y-64),154,47,INK)
		_label("FLARE   A" if pad else "FLARE",x,view.y-43,13,WHITE,154)
		_box(Vector2(x+12,view.y-35),130,7,BLUE,3)
		_box(Vector2(x+12,view.y-35),maxf(1,130*flight.flare/flight.FLARE_TIME),7,GOLD if flight.braking else MINT,3)
	elif pad and h<=flight.EARLY_OPEN: _tag("X   Open parachute",mid,view.y-66,15,GOLD)
	elif flight.braking: _tag("Air brake",mid,view.y-66,15,GOLD)

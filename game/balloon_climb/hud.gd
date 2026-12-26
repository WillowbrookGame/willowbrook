extends Control
const Course := preload("res://game/balloon_climb/course.gd")
const INK := Color("#172b49")
const BLUE := Color("#274567")
const GOLD := Color("#ffcf50")
const WHITE := Color("#fffdf4")
const MINT := Color("#66efd8")
var climb: Node
var factor := 1.0
var flash_text := ""
var tint := WHITE
var ttl := 0.0
var font := ThemeDB.fallback_font
var tile := StyleBoxFlat.new()
var tick := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func skin(primary: bool,hover: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = (WHITE if hover else GOLD) if primary else (BLUE if hover else INK)
	box.set_corner_radius_all(14)
	box.border_width_bottom = 4
	box.border_color = Color("#e5922f") if primary else Color("#0d1e38")
	box.content_margin_left = 4
	box.content_margin_right = 4
	return box

func flash(message: String, color: Color, duration: float) -> void:
	ttl = duration
	tint = color
	flash_text = message

func _process(dt: float) -> void:
	if ttl>0: ttl -= dt
	tick += dt
	if tick>.047:
		tick = 0
		queue_redraw()

static func clock_text(t: float) -> String:
	var tenths := floori(t*10)
	return "%d:%02d.%d" % [tenths/600,(tenths%600)/10,tenths%10]

func _box(p: Vector2, w: float, h: float, col: Color, r := 12) -> void:
	tile.bg_color = col
	tile.set_corner_radius_all(r)
	draw_style_box(tile,Rect2(p,Vector2(w,h)))

func _label(s: String,x: float,y: float,px: int,c:=WHITE,w:=-1.0) -> void:
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT if w<0 else HORIZONTAL_ALIGNMENT_CENTER,w,px,c)

func _tag(s: String,x: float,y: float,px: int,c: Color) -> void:
	var w := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+28
	_box(Vector2(x-w/2,y),w,px+18,INK,13)
	_label(s,x-w/2,y+px+4,px,c,w)

func _star(p: Vector2,r: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(p+Vector2.UP.rotated(i*PI/5)*r*(1.0 if i%2==0 else .48))
	draw_colored_polygon(points,GOLD)

func _draw() -> void:
	if climb==null or not is_instance_valid(climb.player): return
	var s := maxf(factor,minf(size.x/1120,size.y/690))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*s)
	var view := size/s
	var compact := view.x<630
	var mid := view.x*.5
	var w := minf(306,view.x-158)
	var h := clampf(climb.player.position.y+.03,0,Course.HEIGHT)
	var stage := Course.stage(climb.checkpoint)
	var pb: float = climb.best
	var text: String = Course.NAMES[stage] if not climb.finished else "In orbit!"
	var section_start := stage*12 if stage<3 else 36+(stage-3)*72
	var progress := clampf((h-section_start)/(12.0 if stage<3 else 72.0),0,1)
	var stops := 1 if stage<3 else 4
	var status := "RACING" if climb.racing else "CLIMB"
	var g := Course.pull(climb.surface)
	var save := Course.leg(climb.anchor)+1
	_box(Vector2(14,14),w,78,INK,16)
	_label("%.2f g"%g,28,36,14,MINT)
	_label("FALL > %02d"%save if climb.rescue<0 else "BALLOON",87,35,12,GOLD)
	if w>=244: _label("%s  %02d/51"%[status,Course.leg(climb.checkpoint)+1],w-105,35,12,MINT,109)
	_label(text,29,62,14 if w<265 else 19)
	if w>=244:
		_label(Course.altitude(h),w-92,60,17,GOLD,94)
	_box(Vector2(30,73),w-32,6,BLUE,3)
	_box(Vector2(30,73),maxf(5,(w-32)*progress),6,MINT,3)
	for i in stops+1:
		draw_circle(Vector2(30+(w-32)*i/stops,76),4.5,WHITE if progress*stops>=i else Color("#6991ab"))
	_box(Vector2(14,99),185,38,INK)
	_star(Vector2(34,118),11)
	_label("%d/%d" % [climb.pins,Course.PIN_COUNT],49,124,14,GOLD)
	_label(clock_text(climb.elapsed),118,124,14)
	if not compact:
		_box(Vector2(206,99),114,38,INK)
		_label("Boost ready" if climb.boost else "Boost used",206,124,15,MINT if climb.boost else WHITE,114)
	if pb>0 and not compact and view.y>=505: _label("Best  "+clock_text(pb),26,158,14,INK)
	if climb.chain>=3 and climb.resting<1.75 and not climb.finished and not compact:
		_tag("%d in a row!"%climb.chain,mid,24,17,GOLD)
	var others: Dictionary = climb.session.rows if is_instance_valid(climb.session) else {}
	if not others.is_empty():
		var x := view.x-22
		var y := 158.0 if compact else 132.0
		var length := minf(240,maxf(72,view.y-292))
		draw_line(Vector2(x,y),Vector2(x,y+length),INK,4)
		var nearest := []
		for key: int in others:
			var row: Dictionary = others[key]
			var alt := clampf(row.position.y,0,Course.HEIGHT)
			var yy := y+length*(1-alt/Course.HEIGHT)
			draw_circle(Vector2(x,yy),5,GOLD)
			nearest.append([absf(alt-h),row.alias,alt])
		draw_circle(Vector2(x,y+length*(1-h/Course.HEIGHT)),7,INK)
		draw_circle(Vector2(x,y+length*(1-h/Course.HEIGHT)),4,MINT)
		nearest.sort_custom(func(a,b):return a[0]<b[0])
		for i in mini(3,nearest.size()):
			var who: String = str(nearest[i][1]).left(10)
			var label := "%s   %s"%[who,Course.altitude(nearest[i][2]+.03)]
			var line := y+i*29
			_box(Vector2(x-147,line),135,25,INK,8)
			_label(label,x-147,line+17,13,WHITE,135)
	var info_y := view.y-115 if view.x>=540 or not climb.stick.visible else view.y-226
	if climb.waiting:
		var prompt := "Waiting for a friend" if climb.countdown<0 else "Ready    "+str(climb.countdown)
		_tag(prompt,mid,view.y*.27,21,GOLD)
	elif climb.course.breaking.has(climb.surface) and climb.player.is_on_floor():
		var left: float = climb.course.break_time(climb.surface)+climb.course.breaking[climb.surface]-climb.course.phase
		_tag("Jump!   %.1f"%maxf(0,left),mid,info_y,17,GOLD)
	elif Course.kind(Course.next(climb.surface))=="pulse" and climb.player.is_on_floor():
		var delay: float = climb.course.launch_window(climb.surface)
		_tag("JUMP NOW" if delay==0 else "Wait   %.1f"%delay,mid,info_y,17,MINT if delay==0 else GOLD)
	elif Course.kind(climb.surface)=="pulse" and climb.player.is_on_floor():
		_tag("Hop off the green tile!",mid,info_y,15,MINT)
	elif Course.kind(climb.surface)=="boost" and climb.boost:
		_tag("Tap again at the top of your jump",mid,info_y,15,MINT)
	elif climb.boost_pop>0:
		_tag("Pop!",mid,view.y*.28,20,GOLD)
	elif ttl>0:
		_tag(flash_text,mid,minf(view.y*.23,144),16,tint)
	elif climb.looking_back:
		_tag("Move to face the course",mid,info_y,15,WHITE)
	elif climb.finished:
		var together := false
		for row: Dictionary in others.values():
			if Course.on_deck(row.position,Course.TOP) and row.position.y>=Course.HEIGHT-.1: together=true
		_tag("In orbit together!" if together else "Welcome to orbit!",mid,12,19,GOLD)
		_tag("%d falls   •   %d best streak"%[climb.falls,climb.high_chain],mid,view.y*.31,14,WHITE)
	elif climb.surface==0 and not climb.started:
		var hint := "WASD to move     •     Space to jump or hold to hop"
		if climb.pad.device>=0: hint = "Left stick to move    •    A to hop    •    X to retry"
		if climb.stick.visible: hint = "Move with the stick   •   Hold JUMP to hop"
		if climb.resume.visible and int(climb.resting/4)%2==0:
			hint = "[   ] to pick a flag   •   C to continue"
			if climb.pad.device>=0: hint = "D-pad left / right to pick   •   Up to continue"
			if climb.stick.visible: hint = "Choose a flag   •   Tap its number to continue"
		_tag(hint,mid,info_y,13 if compact else 16,WHITE)
	elif Course.kind(climb.surface)=="lunar":
		_tag("Moon gravity   •   Steer as you float",mid,info_y,15,MINT)
	elif Course.kind(climb.surface)=="wind":
		_tag("Wind pushes right   •   Steer left" if Course.side(climb.surface)>0 else "Wind pushes left   •   Steer right",mid,info_y,15,MINT)
	elif Course.kind(climb.surface)=="sweep":
		_tag("Hop over the red beam",mid,info_y,15,GOLD)
	elif climb.surface in [4,14,21] and climb.resting>.4:
		_tag("Pink pads spring you up!",mid,info_y,15,WHITE)
	elif climb.surface in [2,9,18] and climb.resting>.6:
		_tag("Gold arrows lead to shortcuts",mid,info_y,15,GOLD)
	elif climb.surface==1 and climb.boost:
		_tag("Jump again in midair to boost",mid,info_y,15,MINT)
	elif climb.surface>=27:
		match Course.kind(Course.next(climb.surface)):
			"drifter": _tag("Moving tile   •   Jump before it breaks",mid,info_y,15,GOLD)
			"gate": _tag("Aim for either green lane",mid,info_y,15,MINT)
			"pendulum": _tag("Jump as the weight swings past",mid,info_y,15,GOLD)
			"rotor": _tag("Land between the arms   •   Hop again",mid,info_y,15,GOLD)
			"belt": _tag("Belt ahead   •   Keep moving",mid,info_y,15,WHITE)
			"wind": _tag("Fan ahead   •   Steer into the wind",mid,info_y,15,WHITE)
			"peg": _tag("Tiny pads   •   Release to stop",mid,info_y,15,GOLD)
			"shuttle": _tag("Blue shuttles slide   •   Aim ahead",mid,info_y,15,WHITE)
			"sweep": _tag("Land on the clear side of the beam",mid,info_y,15,GOLD)
			"crumble": _tag("Orange cracks   •   Keep hopping",mid,info_y,15,GOLD)
			"boost": _tag("Mint refills your air boost",mid,info_y,15,MINT)
			"lunar": _tag("Purple gives you a long, floaty jump",mid,info_y,15,WHITE)
			"rocket": _tag("Rocket pad   •   Ride through the rings!",mid,info_y,15,GOLD)
			"beam","bar": _tag("Aim for the middle of the beam",mid,info_y,15,WHITE)
			_:
				if climb.surface==climb.checkpoint and climb.resting<7 and not climb.reward_spent:
					_tag("Four stars earn one rescue" if save>=32 else "Two stars earn one rescue",mid,info_y,15,GOLD)

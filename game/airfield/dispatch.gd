extends Control
## Draw a single light 2D overlay for flight school and island trips.
const Flight := preload("res://game/airfield/flight.gd")
const NAMES := ["Beacon Bay","Blossom Mill","Frost Peak","Free flight","Snowbell Island","Dino Island"]
const JOBS := ["A scarf for Skipper, the lighthouse keeper", "Seeds for the flower festival", "Mittens for a snowman", "Find all twelve sky stars","Fly to the island for a kart race!","Drive a jeep and rescue dinosaurs!"]
const THANKS := ["Skipper loves the new scarf!", "Bumble can plant a rainbow!", "My very first mittens!"]
const COURSES := ["1   Guided flight","2   You steer","3   Solo test","Free flight"]
const LESSONS := ["Let go for help with turns and height","You turn • We help with height","Fly solo and return low for your license","Your wings • Your controls"]
const INK := Color("#153454")
const PAPER := Color("#fff6da")
const GOLD := Color("#ffcb3e")
const RED := Color("#ee4a40")
const GREEN := Color("#12806d")
const SKY := [Color("#58c7ed"),Color("#6bd5c5"),Color("#92adfa"),Color("#ff9570")]
var flight: Flight
var board := false
var selected := 0
var passed := 0
var free_stars := false
var letters := 0
var pad := false
var touch := false
var target := Vector2.ZERO
var behind := false
var notice := ""
var ttl := 0.0
var tickets: Array[Rect2] = []
var close := Rect2()
var view_scale := 1.0
var _font := ThemeDB.fallback_font
var _style := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_style.set_corner_radius_all(12)


func say(msg: String, duration := 3.0) -> void:
	notice = msg
	ttl = duration


func _label(s: String, at: Vector2, px: int, ink := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT, span := -1.0) -> void:
	draw_string(_font,at,s,align,span,px,ink)


func _card(rect: Rect2, color: Color, radius := 12) -> void:
	_style.set_corner_radius_all(radius)
	_style.bg_color = color
	draw_style_box(_style,rect)


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.UP.rotated(i*PI/5)*radius*(1.0 if i%2 == 0 else .48))
	draw_colored_polygon(points,color)


func _envelope(at: Vector2) -> void:
	_card(Rect2(at-Vector2(15,10),Vector2(30,21)),PAPER,3)
	draw_polyline(PackedVector2Array([at+Vector2(-14,-9),at+Vector2(0,1),at+Vector2(14,-9)]),INK,2,true)
	draw_circle(at+Vector2(0,1),3.5,RED)


func _draw() -> void:
	if not is_visible_in_tree() or not flight: return
	if board:
		_draw_board()
		return
	var scale_hud := minf(view_scale,size.x/510)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_hud)
	var viewport := size/scale_hud
	var ground := flight.phase == Flight.Phase.PARKED
	var head := "Willowbrook Airfield"
	var hint := "Air Mail • Snowbell • Dino Island"
	if ground:
		if letters == 5: hint = "Rainbow trails ready!"
		elif letters > 0: hint = "Find the lost letters"
		if passed == Flight.Lesson.WINGS: hint = "Licensed pilot • Free flight"
	else:
		head = NAMES[flight.trip]
		hint = "Follow the stars"
		if flight.lesson == Flight.Lesson.STEER: hint = "You steer • We help you climb"
		if flight.solo(): hint = "You fly • Follow the stars"
		if flight.trip == Flight.FREE: hint = "Explore the islands"
		if flight.assist: hint = "Copilot is steering"
		if flight.delivered:
			head = "Back to the runway"
			hint = "Fly to the flag"
			if flight.solo():
				hint = "Fly low to the flag"
				if flight.pos.y > Flight.LAND_HEIGHT:
					hint = "Stick down to descend" if pad or touch else "Hold S to descend"
		elif flight.trip != Flight.FREE and flight.cursor >= flight.rings.size():
			hint = "Fly through the clouds" if flight.trip>=Flight.RALLY else "Fly to the envelope"
		match flight.phase:
			Flight.Phase.ROLL:
				head = "Taking off!"
				hint = "Steer with the left stick" if touch or pad else "A / D steer     W / S rise & dive"
				if flight.solo():
					head = "Ready for takeoff?"
					hint = "Push left stick up to fly" if touch or pad else "Hold W to take off"
			Flight.Phase.DROP:
				head = "Special delivery!"
				hint = NAMES[flight.trip]
			Flight.Phase.APPROACH:
				head = "Coming in to land"
				hint = "Wheels down!"
	var rect := Rect2(13,13,292,66)
	_card(rect.grow(2),PAPER)
	_card(rect,INK)
	draw_circle(Vector2(46,46),22,GOLD)
	_envelope(Vector2(46,46))
	_label(head,Vector2(78,41),18)
	_label(hint,Vector2(78,63),14,Color("#a4f3e3"))
	if ground:
		for i in 5:
			var x := 31+i*28
			draw_circle(Vector2(x,96),12,INK)
			_star(Vector2(x,96),9,GOLD if letters>i else Color("#849ba7"))
		_card(Rect2(166,84,131,25),INK,9)
		_label("Mail routes  %d / 3" % passed,Vector2(174,102),14)
	elif flight.phase == Flight.Phase.CRUISE:
		_card(Rect2(13,84,87,28),INK,9)
		_star(Vector2(30,98),10,GOLD)
		_label("%d / %d" % [flight.hits.size(),flight.rings.size()],Vector2(45,103),15)
		if flight.solo() and flight.delivered:
			_card(Rect2(105,84,162,28),GREEN if flight.pos.y <= Flight.LAND_HEIGHT else INK,9)
			_label("Height %d  •  Aim for %d" % [ceili(flight.pos.y),int(Flight.LAND_HEIGHT)],Vector2(114,103),14)
		_pointer(viewport,target/scale_hud)
	if ttl > 0:
		var w := minf(viewport.x-30,_font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+40)
		var y := 123.0 if viewport.y>480 else 118.0
		_card(Rect2((viewport.x-w)/2,y,w,36),GREEN,18)
		_label(notice,Vector2((viewport.x-w)/2,y+24),17,PAPER,HORIZONTAL_ALIGNMENT_CENTER,w)
	if flight.cloud_alpha() > 0:
		draw_rect(Rect2(Vector2.ZERO,viewport),Color(1,.99,.94,flight.cloud_alpha()))


func _pointer(view: Vector2, p: Vector2) -> void:
	var safe := Rect2(44,120,view.x-88,maxf(25,view.y-255))
	if safe.has_point(p) and not behind:
		if flight.trip == Flight.FREE or (not flight.delivered and flight.cursor < flight.rings.size()): return
		draw_circle(p,21,INK)
		if flight.delivered or flight.trip>=Flight.RALLY:
			draw_line(p+Vector2(-7,-12),p+Vector2(-7,12),PAPER,3)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-5,-12),p+Vector2(14,-6),p+Vector2(-5,1)]),GOLD)
		else:
			_envelope(p)
		return
	var at := p.clamp(safe.position,safe.end)
	if behind: at = Vector2(44 if p.x>view.x*.5 else view.x-44,view.y*.5)
	var dir := (p-at).normalized()
	if behind: dir = Vector2.LEFT if at.x<view.x*.5 else Vector2.RIGHT
	draw_circle(at,20,INK)
	draw_colored_polygon(PackedVector2Array([at+dir*14,at-dir*9+dir.orthogonal()*10,at-dir*5,at-dir*9-dir.orthogonal()*10]),GOLD)


func _draw_board() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.035,.115,.23,.64))
	var compact := size.x/size.y < 1.16
	var page := Vector2(416,677) if compact else Vector2(800,447)
	var s := minf(minf((size.x-22)/page.x,(size.y-22)/page.y),1.35*view_scale)
	var origin := (size-page*s)*.5
	draw_set_transform(origin,0,Vector2.ONE*s)
	_card(Rect2(Vector2(0,7),page),INK,19)
	_card(Rect2(Vector2.ZERO,page),PAPER,19)
	for i in int((page.x-33)/22):
		draw_line(Vector2(21+i*22,8), Vector2(15+i*22,16),RED if i%2 else Color("#218ab2"),6)
	_label("Willowbrook Air Mail",Vector2(23,54),26,INK)
	_label("Pilot license • Free flight unlocked" if passed==Flight.FREE else "Pilot license   •   %d of 3 stamps" % passed,Vector2(24,78),16,GREEN)
	close = Rect2(origin+Vector2(page.x-63,22)*s,Vector2(48,48)*s)
	var c := Vector2(page.x-39,46)
	draw_circle(c,20,INK)
	for side in [-1,1]:
		var arm := Vector2(7,side*7)
		draw_line(c-arm,c+arm,PAPER,3,true)
	tickets.clear()
	for i in 4:
		var pos := Vector2(23+i*191,98) if not compact else Vector2(23+(i%2)*191,98+floorf(i/2.0)*202)
		tickets.append(Rect2(origin+pos*s,Vector2(180,182)*s))
		draw_set_transform(origin+pos*s,0,Vector2.ONE*s)
		if selected == i: _card(Rect2(-5,-5,190,192),GOLD,15)
		_card(Rect2(0,0,180,182),INK if i==selected else Color("#dae6e4"))
		_stamp(i)
		var ink := PAPER if i==selected else INK
		_label(NAMES[i],Vector2(0,147),18,ink,HORIZONTAL_ALIGNMENT_CENTER,180)
		var postmark: String = COURSES[i]
		if i>passed: postmark = "Locked"
		elif passed==Flight.FREE: postmark = "All stars!" if i==Flight.FREE and free_stars else "You fly"
		elif i<passed: postmark = "Practice"
		_label(postmark,Vector2(0,169),14,GOLD if i==selected else GREEN,HORIZONTAL_ALIGNMENT_CENTER,180)
	draw_set_transform(origin,0,Vector2.ONE*s)
	var race := Rect2(23,page.y-149,(page.x-58)*.5,55)
	tickets.append(Rect2(origin+race.position*s,race.size*s))
	if selected==Flight.RALLY: _card(race.grow(5),GOLD,15)
	_card(race,INK if selected==Flight.RALLY else GREEN)
	for j in 3:
		for k in 4:
			_card(Rect2(42+k*9,race.position.y+14+j*9,9,9),PAPER if (j+k)%2 else INK,0)
	_label("Snowbell Island",Vector2(87,race.position.y+34),14 if compact else 20,PAPER)
	race.position.x += race.size.x+12
	tickets.append(Rect2(origin+race.position*s,race.size*s))
	if selected==Flight.DINO:_card(race.grow(5),GOLD,15)
	_card(race,INK if selected==Flight.DINO else Color("ac4221"))
	_star(race.position+Vector2(31,27),17,GOLD)
	_label("Dino Island",race.position+Vector2(58,34),17 if compact else 20,PAPER)
	var instruction: String = LESSONS[mini(selected,passed)]
	if selected>=Flight.RALLY: instruction = "Guided flight   •   No license needed"
	elif selected>passed: instruction = "Finish " + NAMES[passed] + " next"
	elif passed == Flight.FREE: instruction = LESSONS[3]
	_label(JOBS[selected],Vector2(0,page.y-65),16,INK,HORIZONTAL_ALIGNMENT_CENTER,page.x)
	_label(instruction,Vector2(0,page.y-42),16,INK,HORIZONTAL_ALIGNMENT_CENTER,page.x)
	var bindings := "A / D   Choose      E   Take off      Esc   Back"
	if pad: bindings = "Stick   Choose      X   Take off      B   Back"
	elif touch: bindings = "Tap a ticket to take off"
	_label(bindings,Vector2(0,page.y-17),15,GREEN,HORIZONTAL_ALIGNMENT_CENTER,page.x)


func _stamp(i: int) -> void:
	_card(Rect2(8,8,164,115),SKY[i],7)
	draw_circle(Vector2(46,40),19,GOLD)
	for x in [102,116,132]:
		draw_circle(Vector2(x,33 if x==116 else 40),13,PAPER)
	if i == 3:
		for k in 4:
			draw_line(Vector2(8,94+k*4),Vector2(126,64+k*4),[RED,GOLD,PAPER,GREEN][k],4)
		draw_colored_polygon(PackedVector2Array([Vector2(53,66),Vector2(149,49),Vector2(93,103),Vector2(88,78)]),PAPER)
		draw_colored_polygon(PackedVector2Array([Vector2(88,78),Vector2(149,49),Vector2(83,87)]),INK)
	elif i == 2:
		for x in [52,118]:
			draw_colored_polygon(PackedVector2Array([Vector2(x-43,116),Vector2(x,47),Vector2(x+46,116)]),INK)
			draw_colored_polygon(PackedVector2Array([Vector2(x-21,81),Vector2(x,46),Vector2(x+23,81),Vector2(x+8,74),Vector2(x,87),Vector2(x-8,74)]),PAPER)
		draw_circle(Vector2(87,100),20,PAPER)
		draw_circle(Vector2(87,76),14,PAPER)
		for x in [82,92]: draw_circle(Vector2(x,74),2,INK)
		draw_rect(Rect2(72,86,30,6),RED)
	else:
		draw_rect(Rect2(8,94,164,23),GREEN if i else Color("#2688bd"))
		draw_colored_polygon(PackedVector2Array([Vector2(69,106),Vector2(82,50),Vector2(102,50),Vector2(114,106)]),PAPER)
		if i == 0:
			draw_rect(Rect2(74,80,35,12),RED)
			draw_rect(Rect2(78,60,27,10),RED)
			draw_rect(Rect2(79,37,26,15),INK)
			draw_rect(Rect2(84,40,16,9),GOLD)
			draw_colored_polygon(PackedVector2Array([Vector2(73,37),Vector2(92,23),Vector2(111,37)]),RED)
		else:
			for k in 4:
				var hub := Vector2(92,61)
				draw_line(hub,hub+Vector2(32,24).rotated(k*PI*.5),INK,8,true)
			draw_circle(Vector2(92,61),7,RED)
			for x in [26,44,135,150]: _star(Vector2(x,102),8,Color("#ffa6d2"))
	if i>passed:
		_card(Rect2(8,8,164,115),Color(INK,.34),7)
		var lock := Vector2(144,33)
		draw_circle(lock,19,INK)
		draw_arc(lock+Vector2(0,-3),6,PI,TAU,12,PAPER,3,true)
		_card(Rect2(lock+Vector2(-9,-3),Vector2(18,13)),GOLD,3)
		draw_circle(lock+Vector2(0,3),2,INK)
	elif i<passed or (i==Flight.FREE and free_stars):
		draw_circle(Vector2(145,32),18,GREEN)
		_star(Vector2(145,32),14,GOLD)

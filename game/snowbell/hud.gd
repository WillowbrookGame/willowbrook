extends Control
const Race := preload("res://game/snowbell/race.gd")
const Kart := preload("res://game/snowbell/kart.gd")
const INK := Color("#132140")
const NAVY := Color("#22345b")
const YELLOW := Color("#ffda52")
const MINT := Color("#59f6d7")
const PINK := Color("#ed315e")
const WHITE := Color("#fff9ea")
const SOFT := Color("#bddefb")
const MEDALS := ["1st","2nd","3rd","4th","5th"]
const INTRO := ["Chase the gold bells!","Dodge the rolling snowballs!","Ride the mint arrows!"]
var font := ThemeDB.fallback_font
var style := StyleBoxFlat.new()
var boxes := {}
var mode := "land"
var touch := false
var pad := false
var race: Race
var me := 0
var choice := 0
var online := false
var queue: Array = []
var message := ""
var seconds := 0.0
var fade := 0.0
var scaling := 1.0
var view := Vector2.ZERO
var fingers := {}
var track: Race.Course
var quit_prompt := false
var muted := false
var walk_home := false
var can_start := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(delta: float) -> void:
	seconds += delta
	queue_redraw()

func _box(rect: Rect2, color: Color, radius:=13) -> void:
	style.set_corner_radius_all(radius)
	style.bg_color = color
	draw_style_box(style,rect)

func _text(text: String, p: Vector2, px: int, color:=WHITE, w := -1.0, outline:=0) -> void:
	var align := HORIZONTAL_ALIGNMENT_LEFT if w<0 else HORIZONTAL_ALIGNMENT_CENTER
	if outline: draw_string_outline(font,p,text,align,w,px,outline,INK)
	draw_string(font,p,text,align,w,px,color)

func _checks(p: Vector2,n: int,s: float) -> void:
	for j in 2:
		for i in n:
			draw_rect(Rect2(p+Vector2(i,j)*s,Vector2.ONE*s),INK if (i+j)%2 else WHITE)

func _button(id: String,rect: Rect2,title: String,active: bool,px:=19) -> void:
	boxes[id] = Rect2(rect.position*scaling,rect.size*scaling)
	_box(rect.grow(2),INK)
	_box(rect,YELLOW if active else NAVY)
	_text(title,rect.position+Vector2(0,rect.size.y*.5+px*.36),px,INK if active else WHITE,rect.size.x)

func hit(p: Vector2) -> String:
	for id: String in boxes:
		if boxes[id].has_point(p): return id
	return ""

func _draw() -> void:
	boxes.clear()
	scaling = clampf(minf(size.x/720,size.y/485),.45,1.55)
	if mode=="race" and not touch: scaling *= .9
	if size.x<size.y: scaling = minf(size.x/449,size.y/570)
	view = size/scaling
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scaling)
	match mode:
		"land","depart":
			_title("Snowbell Island","Landing at Snowbell Field" if mode=="land" else "Flying back to Willowbrook")
		"walk":
			_title("Snowbell Island","Go to the plane to fly home" if walk_home else "Follow the red carpet to race")
		"menu","lobby","results":
			_menu()
		"race":
			_race()
	if fade>0: draw_rect(Rect2(Vector2.ZERO,view),Color(WHITE,fade))

func _title(title: String, sub: String) -> void:
	_box(Rect2(13,13,301,72),INK)
	_checks(Vector2(28,29),4,10)
	_text(title,Vector2(80,46),22,YELLOW)
	_text(sub,Vector2(29,72),16)

func _selector(p: Vector2) -> void:
	var accent: Color = [MINT,Color("#72e8ff"),Color("#ffae5f"),Color("#fe83ea")][track.id]
	_box(Rect2(p+Vector2(48,0),Vector2(249,67)),NAVY)
	_button("prev",Rect2(p,Vector2(43,67)),"‹",false,34)
	_button("next",Rect2(p+Vector2(302,0),Vector2(43,67)),"›",false,34)
	draw_set_transform((p+Vector2(82,33))*scaling,0,Vector2.ONE*scaling*.365)
	draw_polyline(track.outline,INK,17,true)
	draw_polyline(track.outline,accent,8,true)
	draw_circle(track.outline[0],9,YELLOW)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scaling)
	_text(track.NAMES[track.id],p+Vector2(118,29),20,WHITE)
	_text("%d/4   %s"%[track.id+1,track.FEATURES[track.id]],p+Vector2(118,51),15,accent)

func _menu() -> void:
	var result := mode=="results"
	var waiting := mode=="lobby"
	var h := 462 if result else (366 if waiting else 420)
	var p := Vector2(26 if view.x>650 else (view.x-387)*.5, (view.y-h)*.5)
	if view.x<650: p.y = maxf(9,view.y-h-35)
	_box(Rect2(p+Vector2(0,6),Vector2(387,h)),PINK,22)
	_box(Rect2(p,Vector2(387,h)),INK,22)
	_checks(p+Vector2(24,20),8,9)
	_text("SNOWBELL   /   ISLAND CUP",p+Vector2(112,35),16,MINT)
	if result:
		var d := race.grid[me]
		_text("You won!" if d.rank==1 else "You came "+MEDALS[d.rank-1]+"!",p+Vector2(22,81),34,YELLOW)
		for i in 5:
			var row := race.order[i]
			var y := 94+i*36
			if row==d: _box(Rect2(p+Vector2(15,y),Vector2(356,34)),NAVY,8)
			draw_circle(p+Vector2(33,y+17),7,Kart.COLORS[row.slot])
			_text(MEDALS[i],p+Vector2(49,y+24),17,SOFT)
			_text("You" if row==d else row.name.left(15),p+Vector2(108,y+24),17,YELLOW if row==d else WHITE)
			_text("%.2f s" % row.finish if row.finish>0 else "—",p+Vector2(275,y+24),17)
		_selector(p+Vector2(21,278))
		_button("again",Rect2(p+Vector2(21,354),Vector2(345,45)),"Race again",choice==0)
		_button("back",Rect2(p+Vector2(21,405),Vector2(345,45)),"Leave the track",choice==1)
		return
	_text("Friends on the grid" if waiting else "Choose a track",p+Vector2(21,83),32 if waiting else 37,YELLOW)
	if waiting:
		_text(track.NAMES[track.id]+"   •   Join at the gate",p+Vector2(24,116),17)
		for i in 5:
			draw_circle(p+Vector2(35,142+i*25),7,Kart.COLORS[i])
			_text(str(queue[i].alias) if i<queue.size() else Race.NAMES[i]+"   •   CPU",p+Vector2(53,148+i*25),16,WHITE if i<queue.size() else SOFT)
		if can_start:
			_button("start",Rect2(p+Vector2(21,263),Vector2(345,48)),"Start race",true)
		else:
			_text("Waiting for the host…",p+Vector2(23,296),18,MINT)
	else:
		_selector(p+Vector2(21,102))
		_text("3 laps   •   5 racers   •   Auto-drive is on",p+Vector2(23,199),16,SOFT)
		_text("Stick steers    A drifts    X uses a power" if pad else ("Tap to steer, drift or use a power." if touch else "A / D steer   Space drifts   E uses a power"),p+Vector2(23,226),16,MINT)
		_button("solo",Rect2(p+Vector2(21,248),Vector2(345,49)),"Race solo    •    4 CPU pals",choice==0)
		_button("friends",Rect2(p+Vector2(21,307),Vector2(345,49)),"Race with friends" if online else "Multiplayer setup",choice==1)
	_text(message if message else ("B   Back" if pad else ("Go back" if touch else "Esc   Back")),p+Vector2(0,h-24),16,SOFT,387)
	boxes.back = Rect2((p+Vector2(10,h-52))*scaling,Vector2(367,49)*scaling)

func _map(d: Race.Driver) -> void:
	var p := Vector2(view.x-93,105)
	var track_map := race.course.outline
	draw_set_transform(p*scaling,0,Vector2.ONE*scaling)
	draw_polyline(track_map,INK,10,true)
	draw_polyline(track_map,WHITE,4,true)
	for row in race.grid+[d]:
		var v := race.course.frame(row.meters).origin
		var at := race.course.map_position(v)
		draw_circle(at,10 if row==d else 7,INK)
		draw_circle(at,7 if row==d else 5,YELLOW if row==d else Kart.COLORS[row.slot])
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scaling)

func _gift(d: Race.Driver,compact: bool) -> void:
	var age := race.tick-d.gift_tick
	# A short spray of wrapping paper follows the kart at any speed.
	if age<36:
		var t := age/36.0
		var origin := view*Vector2(.5,.63)
		for i in 24:
			var ray := Vector2.RIGHT.rotated(i*2.39996)
			var at := origin+ray*view.y*(.095+(.26+.07*(i%4))*t)+Vector2.DOWN*view.y*t*t*.21
			var color: Color = [YELLOW,PINK,MINT,WHITE][i%4]
			draw_line(at,at+ray.rotated(t*7+i)*13,Color(color,1-t*t),5)
	var p := Vector2(view.x*.5-118,188 if compact else 22)
	var remaining := d.gift_ticks()-age
	_box(Rect2(p,Vector2(236,77)),INK,18)
	var c := p+Vector2(34,33)
	match d.item:
		Race.DISCO:
			for j in 3:
				draw_arc(c,8+5*j,0,TAU,24,[YELLOW,PINK,MINT][j],3)
			draw_circle(c,4,WHITE)
		Race.MINI:
			for j in 4:
				var dir := Vector2.RIGHT.rotated(PI*.5*j)
				var end := c+dir*6
				draw_line(end,c+dir*20,YELLOW,4)
				for side in [-1,1]:
					draw_line(end,end+dir.rotated(.72*side)*9,YELLOW,3)
			draw_circle(c,3,MINT)
		Race.MAGNET:
			draw_arc(c,13,0,PI,16,PINK,8)
			for side in [-1,1]:
				var leg := c+Vector2(13*side,0)
				draw_line(leg,leg+Vector2.UP*11,PINK,8)
				draw_line(leg+Vector2.UP*11,leg+Vector2.UP*18,WHITE,8)
		Race.DUCKS:
			draw_circle(c+Vector2(3,-7),11,YELLOW)
			draw_circle(c+Vector2(7,-10),2,INK)
			_box(Rect2(c+Vector2(10,-6),Vector2(11,5)),Color("#ff8124"),3)
			_box(Rect2(c+Vector2(-17,0),Vector2(32,16)),YELLOW,8)
			_box(Rect2(c+Vector2(-14,2),Vector2(17,9)),Color("#ffb928"),5)
		Race.GUM:
			for offset: Vector2 in [Vector2(10,-11),Vector2(-10,7),Vector2(6,7)]:
				draw_circle(c+offset,10,Color("#ff58aa"))
				draw_circle(c+offset-Vector2(3,3),3,WHITE)
		Race.GLOBE:
			draw_circle(c,18,MINT,false,3)
			for i in 6:
				draw_line(c,c+Vector2.UP.rotated(i*PI/3)*12,WHITE,3)
		Race.COMET:
			for i in 3:
				draw_line(c+Vector2(-18,5+i*6),c+Vector2(5,-9+i*6),PINK,4)
			draw_circle(c+Vector2(5,-6),13,YELLOW)
		Race.GLIDER:
			for side in [-1,1]:
				draw_colored_polygon([c+Vector2.UP*15,c+Vector2(22*side,9),c+Vector2(0,4)],YELLOW if side==1 else PINK)
				draw_line(c+Vector2(15*side,6),c+Vector2.DOWN*17,WHITE,2)
	_text(Race.ITEMS[d.item],p+Vector2(63,29),21,YELLOW)
	_text("%ds"%ceili(remaining*Race.DT),p+Vector2(193,28),16,MINT)
	var hint: String = Race.HINTS[d.item]
	if d.item==Race.MAGNET and race.magnet_target(d): hint = "Boost in reach!"
	_text(hint,p+Vector2(63,52),17)
	_box(Rect2(p+Vector2(15,62),Vector2(206,6)),NAVY,3)
	_box(Rect2(p+Vector2(15,62),Vector2(206.0*remaining/d.gift_ticks(),6)),MINT,3)

func _race() -> void:
	var d := race.grid[me]
	var compact := view.x<690
	var t := race.tick*Race.DT
	_flurries(d)
	_box(Rect2(15,15,198,77),INK,18)
	_text(MEDALS[d.rank-1],Vector2(15,69),40,YELLOW,95)
	_text("LAP  %d / 3" % [d.lap+1],Vector2(111,48),19)
	_text("%02d:%05.2f"%[maxi(0,int(t)/60),fposmod(maxf(0,t),60)],Vector2(111,75),16,MINT)
	_map(d)
	var y := view.y-55
	var center := view.x*.5
	var fill := clampf(maxf(d.boost/1.8,d.drift/1.6),0,1)
	if compact:
		_box(Rect2(center-40,y-37,75,69),INK)
		_text(str(roundi(d.speed*3.6)),Vector2(center-40,y-8),23,YELLOW,75)
		_text("km/h",Vector2(center-40,y+15),15,WHITE,75)
		_box(Rect2(center-30,y+21,55*fill,6),MINT,3)
	else:
		_box(Rect2(center-85,y,170,40),INK)
		_text("%d km/h"%roundi(d.speed*3.6),Vector2(center-84,y+27),19,WHITE,107)
		for i in 5:
			_box(Rect2(center+20+i*11,y+10,8,21),YELLOW if i<fill*5 else NAVY,3)
		_text("Up for gas   •   Down to brake" if pad else ("W   Gas     S   Brake     Space   Drift" if not touch else "Hold a turn + drift"),Vector2(19,y+27 if not touch else y-61),16,WHITE,-1,6)
	var gas := "RT" if pad else "W"
	var note := ""
	if d.finish>0:
		note = "Finished!   "+MEDALS[d.rank-1]
	elif t < 0:
		var num := ceili(-t)
		note = ("Hold "+gas+" on 1 for a boost!") if not touch else "Hold GAS on 1 for a boost!"
		var radius := 51.0+7*fposmod(-t,1)
		draw_circle(Vector2(center,view.y*.36),radius+4,INK)
		draw_circle(Vector2(center,view.y*.36),radius,YELLOW)
		_text(str(num),Vector2(0,view.y*.36+26),75,INK,view.x)
	elif t<.78:
		_text("GO!",Vector2(0,view.y*.4),68,YELLOW,view.x,14)
	elif d.item:
		_gift(d,compact)
	elif d.showing_power and d.flash>0:
		note = d.note
	elif race.delivery.claimed_by<0 and race.delivery.m-d.meters>5 and race.delivery.m-d.meters<81:
		note = "Catch the winged gift!" if track.id==0 else "Catch the winged cube!"
	elif d.flash>0:
		note = d.note
	elif fposmod(d.meters,race.course.length_m)<95:
		note = INTRO[race.events[d.lap]]
		if track.id!=0:
			match race.events[d.lap]:
				0: note = "Chase the gold rings!"
				1: note = ["","Dodge beach balls!","Dodge the boulders!","Dodge the plasma orbs!"][track.id]
	if note:
		var notice_y := (192.0 if compact else 76.0)
		if t<0: notice_y = view.y*.36-74
		_text(note, Vector2(0,notice_y),23,YELLOW,view.x,9)
	if d.finish>0:
		_text("Waiting for the pack   •   %d / 5" % race.order.filter(func(row): return row.finish>0).size(),Vector2(0,view.y*.83),20,WHITE,view.x,6)
	var item := "Use now!" if d.item else ("Gift" if track.id==0 else "Power")
	if d.item==Race.DUCKS: item = "Send ducks!"
	if d.item==Race.GUM: item = "Drop gum!"
	if d.item==Race.DISCO: item = "Dance!"
	if d.item==Race.MINI: item = "Shrink!"
	if d.item==Race.MAGNET: item = "Magnet!"
	var hint := "" if touch else ("X   " if pad else "E   ")
	if touch:
		for i in 2:
			var id := "left" if i==0 else "right"
			_button(id,Rect2(12+84*i,y-46,78,86),"‹" if i==0 else "›",id in fingers.values(),46)
		_button("drift",Rect2(view.x-102,y-46,90,86),"Drift",d.slide,20)
		_button("gas",Rect2(view.x-185,y-46,76,86),"Gas","gas" in fingers.values(),19)
		_button("item",Rect2(view.x-171,y-109,159,55),item,d.item>0,18)
	else:
		_button("item",Rect2(view.x-190,y-23,171,62),hint+item,d.item>0,20)
	_button("exit",Rect2(15,103,89,39),"B   Exit" if pad else "Exit",false,15)
	_button("music",Rect2(112,103,101,39),"Music off" if muted else "Music on",false,15)
	if quit_prompt:
		boxes.clear()
		_box(Rect2(center-191,view.y*.5-81,382,172),INK)
		_text("Leave this race?",Vector2(0,view.y*.5-26),27,WHITE,view.x)
		_button("resume",Rect2(center-170,view.y*.5+7,162,55),"Keep racing",choice==0)
		_button("leave",Rect2(center+8,view.y*.5+7,162,55),"Leave",choice==1)

func _flurries(d: Race.Driver) -> void:
	# Quiet in the central driving area. Boost turns the flakes into streaks.
	var fast := d.boost>0 and d.finish<=0
	if not fast and track.id!=0: return
	for i in 30:
		var t := fposmod(i*.613+seconds*(1.53 if fast else .42),1.0)
		var ray := Vector2.RIGHT.rotated(i*2.39996)*view
		var at := view*.5+ray*(.29+.42*t)
		if fast:
			draw_line(at,at+ray*(.024+.067*t),Color(WHITE,.52*t),2.2)
		else:
			draw_circle(at,1.0+1.9*t,Color(WHITE,.8*t))

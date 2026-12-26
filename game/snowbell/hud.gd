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
const Club := preload("res://game/snowbell/club.gd")
var club: Club
var practice := false
var watching := ""
var countdown := 0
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
var panel_time := 0.0
var fade := 0.0
var scaling := 1.0
var view := Vector2.ZERO
var fingers := {}
var track: Race.Course
var quit_prompt := false
var walk_home := false
var can_start := false
var lobby_level := 1

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(delta: float) -> void:
	seconds += delta
	panel_time += delta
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
			_title("Snowbell Island","Go to the plane to fly home" if walk_home else "Race, practice or visit the garage")
		"menu","lobby","results","interval","workshop","hall":
			if mode=="results" and (club.active or race.grid[me].rank<=3) and panel_time<4:
				_celebrate()
			_menu()
		"race":
			_race()
	if fade>0: draw_rect(Rect2(Vector2.ZERO,view),Color(WHITE,fade))

func _celebrate() -> void:
	for i in 80:
		var age := panel_time-.046*(i%14)
		if age<=0: continue
		var side := 1 if i%2 else -1
		var p := Vector2(view.x*(.5+.49*side),view.y*.7)
		p.x -= side*age*(75+posmod(i*79,250))
		p.y += age*(238*age-428-posmod(i*97,243))
		var v := Vector2.RIGHT.rotated(age*(4+i%7)+i*3.71)
		draw_line(p,p+v*(4+i%9),[PINK,YELLOW,MINT,WHITE][i%4],3.3)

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
	var result := mode in ["results","interval"]
	var waiting := mode=="lobby"
	var h := 367 if waiting else 457
	var p := Vector2(22 if view.x>650 else (view.x-387)*.5, (view.y-h)*.5)
	if view.x<650: p.y = maxf(9,view.y-h-18)
	_box(Rect2(p+Vector2(0,6),Vector2(387,h)),PINK,22)
	_box(Rect2(p,Vector2(387,h)),INK,22)
	_checks(p+Vector2(21,18),8,9)
	if mode=="menu":
		_text("SNOWBELL",p+Vector2(108,33),16,MINT)
		_button("music",Rect2(p+Vector2(208,10),Vector2(82,38)),"Music off" if club.music_off else "Music on",choice==8,14)
		_button("effects",Rect2(p+Vector2(297,10),Vector2(69,38)),"FX off" if club.fx_off else "FX on",choice==9,14)
	else:_text("SNOWBELL    /    MOTOR CLUB",p+Vector2(107,33),15,MINT)
	if result:
		_results(p)
		return
	if mode=="workshop" or mode=="hall":
		_collection(p)
		return
	_text("Friends on the grid" if waiting else ("Island Cup" if club.active else "Quick race"),p+Vector2(21,78),31 if waiting else 36,YELLOW)
	if waiting:
		_text(track.NAMES[track.id]+"   /   "+("Cup" if club.active else "Race")+"   /   "+Race.LEVELS[lobby_level],p+Vector2(24,115),17)
		for i in 5:
			draw_circle(p+Vector2(35,142+i*25),7,Kart.COLORS[i])
			_text(str(queue[i].alias).left(20) if i<queue.size() else Race.NAMES[i]+"   •   CPU",p+Vector2(53,148+i*25),16,WHITE if i<queue.size() else SOFT)
		if can_start:
			_button("start",Rect2(p+Vector2(21,263),Vector2(345,48)),"Start Cup" if club.active else "Start race",true)
		else:
			_text("Waiting for the host…",p+Vector2(23,296),18,MINT)
	else:
		_selector(p+Vector2(21,92))
		_text("4 tracks   /   Points carry over" if club.active else "3 laps   /   5 racers   /   Auto-drive",p+Vector2(22,182),16,SOFT)
		for k in 8:
			var id: String = ["solo","friends","cup","level","garage","practice","hall","gas_mode"][k]
			var title: String = ["Solo Cup" if club.active else "Race solo","With friends" if online else "Multiplayer","Quick race" if club.active else "Island Cup", "CPU   "+Race.LEVELS[club.level],"My garage","Practice lap","Trophy hall","Auto gas   "+("On" if club.auto_gas else "Off")][k]
			_button(id,Rect2(p+Vector2(21+176*(k%2),196+51*(k/2)),Vector2(169,44)),title,choice==k,17)
		_text("Steer + drift   /   Tap drift in the air to spin" if touch else ("Stick steers    A drifts    X uses a power" if pad else "A / D steer   Space drifts   E uses a power"),p+Vector2(21,418),15,MINT)
	_text(message if message else ("B   Back" if pad else ("Go back" if touch else "Esc   Back")),p+Vector2(0,h-12),15,SOFT,387)
	boxes.back = Rect2((p+Vector2(10,h-(48 if waiting else 39)))*scaling,Vector2(367,39)*scaling)

func _collection(p: Vector2) -> void:
	var workshop := mode=="workshop"
	_text("My garage" if workshop else "Trophy hall",p+Vector2(21,82),33,YELLOW)
	if workshop:
		_text("Pick a part to change it. Same speed!",p+Vector2(21,111),16,SOFT)
		for i in 4:
			var y := 125+i*66
			_button(["body","wheels","wing","trail"][i],Rect2(p+Vector2(21,y),Vector2(345,38)),club.LABELS[i]+"     /     "+club.PARTS[i][club.part(i)]+"    ›",choice==i,18)
			_text("All unlocked" if club.badges&(1<<i) else club.GOALS[i]+" for "+club.PARTS[i][2],p+Vector2(27,y+56),14,MINT)
	else:
		_text("Island Cups    /    %d finished"%club.cups,p+Vector2(22,122),20)
		for i in 3:
			var at := p+Vector2(66+127*i,164)
			draw_circle(at,26,[YELLOW,SOFT,Color("#ff9861")][i])
			_text(str(club.medals[i]),at+Vector2(-25,8),22,INK,50)
			_text(["Gold","Silver","Bronze"][i],at+Vector2(-46,47),15,WHITE,92)
		_text("PERSONAL BEST LAPS",p+Vector2(22,249),16,MINT)
		for i in 4:
			_text(track.NAMES[i],p+Vector2(24,280+i*30),18)
			_text("%.2f s"%club.records[i] if club.records[i] else "—",p+Vector2(269,280+i*30),18,YELLOW)
	_button("back",Rect2(p+Vector2(21,399),Vector2(345,43)),"Back to the grid",choice==4 or not workshop)

func _results(p: Vector2) -> void:
	var d := race.grid[me]
	var final := club.active and club.round_id==4
	var rank := club.standings.find(me)+1 if final else d.rank
	var heading: String = ("Cup   /   " if final else "")+("You won!" if rank==1 else "You came "+MEDALS[rank-1]+"!")
	if practice: heading = "Practice lap"
	elif not d.finish and not final: heading = "Time’s up!"
	_text(heading,p+Vector2(21,77),29,YELLOW)
	if practice:
		_text("Time    %.2f s"%d.finish,p+Vector2(22,130),25)
		_text("Drift boosts    %d"%d.drift_count,p+Vector2(22,185),22,MINT)
		_text("Stunts landed    %d"%d.stunts,p+Vector2(22,225),22,MINT)
		_text("Shortcuts    %d"%d.shortcuts,p+Vector2(22,265),22,MINT)
		_text("Release on mint for a drift boost.",p+Vector2(22,319),17)
	else:
		for i in 5:
			var row := race.grid[club.standings[i]] if club.active else race.order[i]
			var y := 87+i*29
			if row==d: _box(Rect2(p+Vector2(15,y),Vector2(356,28)),NAVY,8)
			draw_circle(p+Vector2(32,y+14),6,Kart.COLORS[row.slot])
			_text(MEDALS[i],p+Vector2(47,y+20),16,SOFT)
			_text("You" if row==d else row.name.left(13),p+Vector2(91,y+20),16,YELLOW if row==d else WHITE)
			_text("%.2f s"%row.finish if row.finish>0 else "—",p+Vector2(212,y+20),15)
			if club.active: _text("%d pts"%club.total[row.slot],p+Vector2(306,y+20),15,MINT)
		_text("Best   %.2f s"%d.best_lap,p+Vector2(22,255),16,MINT)
		_text(club.reward,p+Vector2(152,255),15,YELLOW)
		if club.active:
			_text("Championship podium" if final else "Next   /   "+track.NAMES[(race.course.id+1)%4],p+Vector2(22,295),20)
			var gap: int = club.total[club.standings[0]]-club.total[me]
			var status := "You lead!" if club.standings[0]==me else ("%d points to the lead"%gap if gap else "Tied for the lead!")
			_text("4 races   /   %d points"%club.total[me] if final else "Round %d / 4     •     "%club.round_id+status,p+Vector2(22,323),16,SOFT)
		else: _selector(p+Vector2(21,267))
	if mode=="interval":
		_text("Next race in %d"%countdown,p+Vector2(22,376),24,MINT)
	else:
		var again := "Race again"
		if club.active: again = "New Cup" if final else "Next race"
		elif practice: again = "Practice again"
		_button("again",Rect2(p+Vector2(21,346),Vector2(345,45)),again,choice==0)
		_button("menu",Rect2(p+Vector2(197,399),Vector2(169,43)),"Race menu",choice==2)
	_button("back",Rect2(p+Vector2(21,399),Vector2(169,43)),"Leave track",choice==1)

func _map(d: Race.Driver) -> void:
	var p := Vector2(view.x-93,105)
	var track_map := race.course.outline
	draw_set_transform(p*scaling,0,Vector2.ONE*scaling)
	draw_polyline(track_map,INK,10,true)
	draw_polyline(track_map,WHITE,4,true)
	for row in race.grid+[d]:
		var v := race.course.fork_frame(row.meters,row.express).origin
		var at := race.course.map_position(v)
		draw_circle(at,10 if row==d else 7,INK)
		draw_circle(at,7 if row==d else 5,YELLOW if row==d else Kart.COLORS[row.slot])
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scaling)

func _gift_rect(item_button: Rect2,compact: bool) -> Rect2:
	# Leave the top center for family voice. Portrait has room below the map.
	var card := Vector2(236,77)
	if compact:
		return Rect2(Vector2((view.x-card.x)*.5,198),card)
	return Rect2(Vector2(item_button.end.x,item_button.position.y-12)-card,card)

func _gift(d: Race.Driver,panel: Rect2) -> void:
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
	var p := panel.position
	var remaining := d.gift_ticks()-age
	_box(panel,INK,18)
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
	for other in race.grid:
		if other.cheers>0 and race.tick-other.cheer_tick<60:
			_text(other.name.left(14)+" cheers!",Vector2(0,view.y*.4+other.slot*23),19,MINT,view.x,6)
	if watching!="":
		_title("Finished   /   "+MEDALS[d.rank-1],"Watching "+watching.left(16))
		_button("watch",Rect2(16,view.y-80,172,62),"Next driver",false)
		_button("cheer",Rect2(view.x-188,view.y-80,172,62),"Cheer!",true)
		_button("back",Rect2(15,103,89,39),"Exit",false,15)
		return
	_box(Rect2(15,15,198,77),INK,18)
	_text(MEDALS[d.rank-1],Vector2(15,69),40,YELLOW,95)
	_text("LAP  1 / 1" if practice else "LAP  %d / 3" % [d.lap+1],Vector2(111,48),19)
	_text("%02d:%05.2f"%[maxi(0,int(t)/60),fposmod(maxf(0,t),60)],Vector2(111,75),16,MINT)
	_map(d)
	if practice or club.active:
		_text("Practice" if practice else "Cup   %d / 4"%(club.round_id+1),Vector2(20,167),17,WHITE,-1,6)
	var fork := track.branch_m(d.meters)
	if t>0 and fork<0 and fork>-75:
		var label: String = "Right   ›   "+track.SHORTCUT[track.id]
		_text(label,Vector2(0,view.y*.68),18,MINT,view.x,6)
	elif d.draft>.1:
		_text("Slipstream   %d%%"%int(100*d.draft),Vector2(0,view.y*.68),17,MINT,view.x,6)
	var y := view.y-55
	var center := view.x*.5
	var fill := clampf(d.boost/1.8,0,1)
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
	if d.slide or (d.jump>.32 and not d.stunt):
		var ready := d.drift>=Race.DRIFT_READY
		var label := ("Release!" if ready else "Charging")
		if d.jump>0: label = "Tap drift to spin"
		var at := Vector2(center,y-(86 if compact else 43))
		_box(Rect2(at-Vector2(76,18),Vector2(152,39)),INK)
		_text(label,at+Vector2(-76,4),16,MINT if ready else YELLOW,152)
		if d.slide:
			_box(Rect2(at+Vector2(-64,10),Vector2(128*minf(1,d.drift/Race.DRIFT_READY),5)),MINT if ready else YELLOW,3)
	var gas := "RT" if pad else "W"
	var item_button := Rect2(view.x-171,y-109,159,55) if touch else Rect2(view.x-190,y-23,171,62)
	var gift_panel := _gift_rect(item_button,compact)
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
		_gift(d,gift_panel)
	elif d.showing_power and d.flash>0:
		var px := 16 if font.get_string_size(d.note,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>gift_panel.size.x else 18
		_text(d.note,gift_panel.position+Vector2(0,47),px,YELLOW,gift_panel.size.x,7)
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
		_button("drift",Rect2(view.x-102,y-46,90,86),"Spin" if d.jump>.32 else "Drift",d.slide,20)
		var coast := club.auto_gas and t>=0 and "gas" not in fingers.values()
		var pedal := "coast" if coast else "gas"
		_button(pedal,Rect2(view.x-185,y-46,76,86),"Coast" if coast else "Gas",pedal in fingers.values(),19)
		_button("item",item_button,item,d.item>0,18)
	else:
		_button("item",item_button,hint+item,d.item>0,20)
	_button("exit",Rect2(15,103,54,39),"B Exit" if pad else "Exit",false,14)
	_button("music",Rect2(75,103,75,39),"Music off" if club.music_off else "Music on",false,14)
	_button("effects",Rect2(156,103,57,39),"FX off" if club.fx_off else "FX on",false,14)
	if quit_prompt:
		boxes.clear()
		_box(Rect2(center-191,view.y*.5-81,382,172),INK)
		_text("Leave this race?",Vector2(0,view.y*.5-26),27,WHITE,view.x)
		_button("resume",Rect2(center-170,view.y*.5+7,162,55),"Keep racing",choice==0)
		_button("leave",Rect2(center+8,view.y*.5+7,162,55),"Leave",choice==1)

func _flurries(d: Race.Driver) -> void:
	# Quiet in the central driving area. Boost turns the flakes into streaks.
	var fast := d.boost>0 and d.finish<=0
	var storm := race.events[d.lap]==1
	if not fast and not storm and track.id!=0: return
	for i in (48 if storm else 27):
		var t := fposmod(i*.613+seconds*(1.53 if fast else .42),1.0)
		var ray := Vector2.RIGHT.rotated(i*2.39996)*view
		var at := view*.5+ray*(.29+.42*t)
		if fast:
			draw_line(at,at+ray*(.024+.067*t),Color(WHITE,.52*t),2.2)
		elif track.id==0:
			draw_circle(at,1.0+1.9*t,Color(WHITE,.8*t))
		else:
			var streak: Vector2 = [Vector2.ZERO,Vector2(-3,12),Vector2(14,3),Vector2(-2,17)][track.id]
			var tint: Color = [WHITE,SOFT,Color("#ffd181"),MINT][track.id]
			draw_line(at,at+streak,Color(tint,.66*t),1.7)

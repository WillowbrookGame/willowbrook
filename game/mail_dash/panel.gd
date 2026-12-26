extends Control
const Route := preload("res://game/mail_dash/route.gd")
const INK := Color("193352")
const FOG := Color("c7dfef")
const CREAM := Color("fff8e4")
const GOLD := Color("ffca43")
const MINT := Color("55edc4")
const BLUE := Color("2467a4")
const RED := Color("ef5145")
const GLASS := Color("152b49ed")
const SOFT := Color("2a4769")
var game: Node
var factor:=1.0
var font:=FontVariation.new()
var heavy:=FontVariation.new()
var rects: Dictionary={}
var boxes: Dictionary={}
var view:=Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	font.base_font=ThemeDB.fallback_font
	font.variation_embolden=.42
	heavy.base_font=ThemeDB.fallback_font
	heavy.variation_embolden=1.12
	heavy.variation_transform=Transform2D(Vector2(1,0),Vector2(-.14,1),Vector2.ZERO)

func hit(at: Vector2) -> String:
	for key in rects:
		if rects[key].has_point(at/factor): return key
	return ""

func box(x: float,y: float,w: float,h: float,c: Color=GLASS,r:=15) -> void:
	var k:=str(c)+str(r)
	if not boxes.has(k):
		var b:=StyleBoxFlat.new()
		b.bg_color=c
		b.set_corner_radius_all(r)
		boxes[k]=b
	draw_style_box(boxes[k],Rect2(x,y,w,h))

func say(x: float,y: float,word: String,s:=20,c:=CREAM,centre:=false,title:=false) -> void:
	var f:=heavy if title else font
	var pos:=Vector2(x,y)
	if centre: pos.x-=f.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x*.5
	draw_string(f,pos,word,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)

func button(key: String,label: String,x: float,y: float,w: float,h: float,c:=SOFT,s:=20) -> void:
	rects[key]=Rect2(x,y,w,h)
	box(x,y+4,w,h,c.darkened(.34),15)
	box(x,y,w,h,c,15)
	say(x+w*.5,y+h*.5+s*.34,label,s,INK if c in [MINT,GOLD,CREAM] else CREAM,true)

func envelope(x: float,y: float,a: float) -> void:
	box(x-a*.5,y-a*.32,a,a*.65,GOLD,4)
	draw_polyline(PackedVector2Array([Vector2(x-a*.48,y-a*.25),Vector2(x,y+a*.06),Vector2(x+a*.48,y-a*.25)]),INK,a*.07,true)
	draw_circle(Vector2(x,y+a*.04),a*.108,RED,true,-1,true)

func star(x: float,y: float,r: float,c:=GOLD) -> void:
	var pts:=PackedVector2Array()
	for i in 10: pts.append(Vector2(x,y)+Vector2.UP.rotated(i*PI/5)*r*(.5 if i%2 else 1.0))
	draw_colored_polygon(pts,c)

func _draw() -> void:
	if not game or not game.is_node_ready(): return
	factor=minf(size.x/1040,size.y/648)
	if factor<=0: return
	view=size/factor
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
	rects.clear()
	var w:=view.x
	var h:=view.y
	var r: Route=game.run
	var state: String=game.state
	if state in ["ready","wait"]:
		_title(w,h,state=="wait")
	elif state=="card": _card(w,h)
	elif state in ["over","paused"]:
		var done:=state=="over"
		draw_rect(Rect2(0,0,w,h),Color("09213d70"))
		var x:=w/2-238
		var y:=h/2-225
		box(x,y,476,450,GLASS,30)
		_stripes(x+28,y+20,420)
		say(x+238,y+69,("ROUTE COMPLETE" if done else "TAKE A BREAK"),33,CREAM,true,true)
		say(x+238,y+144,"%d m"%r.distance(),58,GOLD,true,true)
		say(x+238,y+183,"%d points    /    %d deliveries    /    %d letters"%[r.score(),r.drops,r.letters],18,FOG,true)
		var status:="Best distance   %d m"%int(game.info.best)
		if done and int(r.distance())>game.previous: status="New personal best!"
		if game.winner!="": status=game.winner+" wins the race!"
		if game.network_issue: status="Offline   •   Some progress may be unsaved"
		say(x+238,y+224,status,20,MINT,true)
		if game.web: say(x+238,y+264,"+%d Stars this run"%game.earned,23,GOLD,true)
		else: say(x+238,y+264,"Practice run",20,CREAM,true)
		button("go","Run again" if done else "Keep running",x+28,y+294,420,61,GOLD,24)
		button("menu","Depot",x+28,y+372,201,50)
		button("exit","Back to Town",x+247,y+372,201,50)
	else:
		_run(w,h,r)
		if state=="count":
			box(w*.5-130,h*.32-50,260,82,GLASS,22)
			if game.waiting_race and game.wait_left>1:
				say(w*.5,h*.32-12,"Family race   %d"%ceili(game.wait_left),24,CREAM,true)
				say(w*.5,h*.32+14,"Best score after 3 gates",17,GOLD,true)
			else: say(w*.5,h*.32+4,"Ready!" if game.wait_left>.4 else "GO!",44,GOLD,true,true)
	if game.notice>0 and state not in ["over","paused","card"]:
		var msg: String=game.message
		var width:=font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+48
		var y:=156.0 if state=="playing" else h-64
		box((w-width)*.5,y,width,45,GLASS,22)
		say(w*.5,y+30,msg,21,GOLD,true)

func _stripes(x: float,y: float,w: float) -> void:
	for i in int(w/22):
		var a:=x+i*22
		draw_colored_polygon(PackedVector2Array([Vector2(a,y+7),Vector2(a+5,y),Vector2(a+21,y),Vector2(a+16,y+7)]),RED if i%2 else Color("55b6eb"))

func _title(w: float,h: float,waiting: bool) -> void:
	var x:=w*.07
	var y:=h*.5-266
	box(x+6,y+8,427,532,Color("0b284975"),26)
	box(x,y,427,532,CREAM,26)
	_stripes(x+18,y+14,395)
	envelope(x+45,y+57,42)
	say(x+80,y+63,"W I L L O W B R O O K    •    P O S T",16,BLUE)
	say(x+27,y+127,"AIR MAIL",61,INK,false,true)
	say(x+24,y+205,"DASH",90,RED,false,true)
	for i in 3: box(x+292,y+153+i*14,104-21*i,8,GOLD,4)
	say(x+29,y+242,"Best   %d m"%int(game.info.best),19,INK)
	envelope(x+278,y+235,25)
	say(x+301,y+242,str(int(game.info.letters)),19,INK)
	button("mode",["Endless run   ›","Family race   ›","Weekly ghost   ›","Team delivery   ›"][game.mode],x+25,y+262,377,49,BLUE)
	var hint: String=["Pick up a parcel. Find the striped gate.","Join within 8 seconds. Race for 3 gates.","Chase this week's best delivery route.","Deliver 10 parcels together in one outing."][game.mode]
	say(x+214,y+343,hint,16,INK,true)
	button("go","Sorting mail…" if waiting else "Start running",x+25,y+364,377,67,GOLD,27)
	button("card","Stamp book",x+25,y+451,181,53,INK,18)
	button("ride",["Coral board","Sky board","Mint board","Berry board"][game.style],x+218,y+451,184,53,INK,18)
	button("exit","Town",22,7,98,43,GLASS)
	button("mute","Sound off" if game.muted else "Sound on",132,7,122,43,GLASS,17)
	var a:=minf(w-206,w*.79)
	if game.mode>0 and not game.leaders.is_empty():
		box(a-165,111,330,68+game.leaders.size()*37,GLASS,20)
		say(a,150,"Weekly family records",21,GOLD,true)
		for i in game.leaders.size():
			say(a,191+i*37,"%s    •    %d m"%[game.leaders[i][0],game.leaders[i][1]],18,CREAM,true)
	box(a-195,h-113,390,83,GLASS,20)
	say(a,h-79,"Swipe or use arrow keys",21,CREAM,true)
	say(a,h-47,"Double tap or press B for your board",17,MINT,true)
	if not game.web or game.network_issue:
		say(x+214,y+555,"Practice   •   Stars require an account",16,CREAM,true)

func _card(w: float,h: float) -> void:
	draw_rect(Rect2(0,0,w,h),Color("112c47a8"))
	var x:=w*.5-436
	var y:=h*.5-262
	box(x,y,872,524,CREAM,26)
	_stripes(x+25,y+16,826)
	say(x+31,y+68,"STAMP BOOK",35,INK,false,true)
	button("menu","Done",x+719,y+36,122,46,BLUE)
	var data: Dictionary=game.info
	var second: String=["2 in one run","2 clean in a row","2 with 32 letters"][int(data.day)%3]
	var daily:=["First delivery",second,"4 in one run","6 in one run"]
	var full:=int(data.daily)==15
	say(x+32,y+113,"All today's mail delivered!" if full else "Daily deliveries",23,BLUE)
	say(x+452,y+113,"Lifetime achievements",23,BLUE)
	for i in 10:
		var dx:=x+(32 if i<4 else 450)
		var dy:=y+133+(i if i<4 else i-4)*50
		var done: bool=bool(int(data.daily)&(1<<i)) if i<4 else bool(int(data.once)&(1<<(i-4)))
		box(dx,dy,386,42,Color("b4efd4") if done else Color("eddfc8"),10)
		var name: String=daily[i] if i<4 else ["Run 1 km","Run 5 km","Run 10 km","10 clean deliveries","Visit all 8 districts","100 career deliveries"][i-4]
		say(dx+14,dy+28,name,18,INK)
		say(dx+301,dy+28,("Saved" if done else "+"+str([3,5,7,10,5,10,20,15,20,50][i])),17,INK)
		star(dx+365,dy+20,11,BLUE if done else Color("f29626"))
	say(x+33,y+372,"%d career deliveries   •   %d letters"%[data.total,data.letters],18,INK)
	say(x+33,y+408,"Boards unlock at 75, 250 and 600 letters.",17,INK)
	say(w*.5,y+480,"Weekly best   %d m      /      Best score   %d      /      Up to 25 daily Stars"%[data.weekly,data.score],19,BLUE,true)

func _run(w: float,h: float,r: Route) -> void:
	button("pause","II",19,18,58,57,GLASS,27)
	box(87,18,229,80)
	say(105,50,"%d m"%r.distance(),27,CREAM,false,true)
	say(105,81,str(r.score())+" pts",18,FOG)
	envelope(227,68,24)
	say(246,75,str(r.letters),18,GOLD)
	var mid:=w*.5
	box(mid-177,18,354,77)
	say(mid,48,Route.DISTRICTS[r.district()]+"    /    "+str(r.drops)+" delivered",19,CREAM,true)
	box(mid-144,69,288,6,SOFT,3)
	var t:=fmod(r.distance(),192)/192
	box(mid-144,69,maxf(5,288*t),6,MINT,3)
	envelope(mid+36,72,21)
	draw_circle(Vector2(mid+108,72),8,MINT,true,-1,true)
	draw_circle(Vector2(mid-144+288*t,72),6,CREAM,true,-1,true)
	var tip:=""
	if r.row<2: tip="Swipe up to jump"
	elif r.row<4: tip="Swipe down to slide"
	elif r.row==4: tip="Dodge left or right!"
	elif r.row%16 in [8,9]: tip="Grab the winged parcel"
	elif r.parcel: tip="Run through the mail gate!"
	elif r.row%16==6: tip="Ride up the mint ramp"
	if tip!="":
		box(mid-165,104,330,41,GLASS,19)
		say(mid,131,tip,19,GOLD,true)
	var items: Array=[]
	if r.express>0: items.append("Express   %d s"%ceili(r.express/60.0))
	if r.boost>0: items.append(Route.POWERS[r.power]+"   %d s"%ceili(r.boost/60.0))
	if r.board>0: items.append("Board   %d s"%ceili(r.board/60.0))
	if r.rescue: items.append("1 balloon rescue")
	if game.mode==1:
		var rank:=1
		for peer in game.others:
			if peer[1]>r.row: rank+=1
		if game.winner!="": items.append(game.winner+" wins!")
		else: items.append("Place %d of %d"%[rank,game.others.size()+1])
	elif game.mode==2: items.append("Ghost   "+game.rival if game.ghost!="" else "Set the first ghost")
	elif game.mode==3:
		var total:=maxi(game.team,r.drops)
		items.append("Team   %d / 10"%total if total<10 else "Team goal reached!")
	for i in items.size():
		box(20,111+i*42,207,36)
		say(123,135+i*42,items[i],16,MINT,true)
	for i in 4:
		var x:=24.0+101*i if i<2 else w-217+101*(i-2)
		var y:=h-110
		rects[["l","r","d","u"][i]]=Rect2(x,y,92,88)
		box(x,y,92,88,GLASS,27)
		var center:=Vector2(x+46,y+44)
		var dir: Vector2=[Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2.UP][i]
		var side:=dir.orthogonal()
		draw_polyline(PackedVector2Array([center-10*dir-side*17,center+9*dir,center-10*dir+side*17]),CREAM,7,true)
	button("b","Board   ×%d"%r.charges,w-405,h-94,162,55,GOLD if r.charges>0 and not r.board else GLASS)

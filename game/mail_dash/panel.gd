extends Control
const Route := preload("res://game/mail_dash/route.gd")
const INK := Color("142b50")
const FOG := Color("c7dfef")
const CREAM := Color("fff8e4")
const GOLD := Color("ffca43")
const MINT := Color("55edc4")
const BLUE := Color("1679c8")
const RED := Color("ef5145")
const GLASS := Color("10284bed")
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
	font.base_font=preload("res://game/mail_dash/post.woff2")
	font.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):535}
	heavy.base_font=font.base_font
	heavy.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):700}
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
	var r:=mini(22,int(h*.38))
	box(x-2,y+2,w+4,h+5,Color("0b244c93"),r+2)
	box(x,y+4,w,h,Color("da7721") if c==GOLD else c.darkened(.34),r)
	box(x,y,w,h,c,r)
	box(x+4,y+3,w-8,h*.43,Color("ffffff38") if c==GOLD else Color("ffffff14"),r-2)
	say(x+w*.5,y+h*.5+s*.34,label,s,INK if c in [MINT,GOLD,CREAM] else CREAM,true)

func envelope(x: float,y: float,a: float) -> void:
	box(x-a*.5,y-a*.32+2,a,a*.65,Color("cf6b20"),4)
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
		if game.tied: status="Shared win!" if game.place==1 else "Tie for first place"
		elif game.winner!="": status=game.winner+" wins the race!"
		if game.network_issue: status="Offline   •   Some progress may be unsaved"
		say(x+238,y+224,status,20,MINT,true)
		if game.web: say(x+238,y+264,"+%d Stars this run"%game.earned+("    •    %d golden"%r.gold_deliveries if r.gold_deliveries else ""),23,GOLD,true)
		else: say(x+238,y+264,"Practice run",20,CREAM,true)
		button("go","Run again" if done else "Keep running",x+28,y+294,420,61,GOLD,24)
		button("menu","Depot",x+28,y+372,201,50)
		button("exit","Back to Airfield" if get_tree().has_meta("airfield_dash") else "Back to Town",x+247,y+372,201,50)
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
		var y:=77.0 if state=="playing" else h-64
		box((w-width)*.5,y,width,45,GLASS,22)
		say(w*.5,y+30,msg,21,GOLD,true)

func _stripes(x: float,y: float,w: float) -> void:
	for i in int(w/22):
		var a:=x+i*22
		draw_colored_polygon(PackedVector2Array([Vector2(a,y+7),Vector2(a+5,y),Vector2(a+21,y),Vector2(a+16,y+7)]),RED if i%2 else Color("55b6eb"))

func chevron(pos: Vector2,dir: Vector2,r:float,c:Color) -> void:
	var span:=dir.orthogonal()*r
	var a:=pos-dir*r*.38-span
	var b:=pos+dir*r*.58
	var d:=pos-dir*r*.38+span
	draw_polyline(PackedVector2Array([a,b,d]),c,r*.43,true)
	for p in [a,b,d]:draw_circle(p,r*.215,c,true,-1,true)

func glint(x:float,y:float,r:float,c:Color=CREAM) -> void:
	var pts:=PackedVector2Array()
	for i in 8:
		var p:=Vector2.UP.rotated(i*PI/4)*r*(.31 if i%2 else 1.0)
		pts.append(Vector2(x+p.x*.73,y+p.y))
	draw_colored_polygon(pts,c)

func _wings(x:float,y:float,sign:int,span:float) -> void:
	for i in 3:
		var a:=Vector2(x,y+i*12)
		var dx:=Vector2(sign*(span-13*i),0)
		var dy:=Vector2(0,14)
		var pts:=PackedVector2Array([a,a+dx,a+dx+dy*.45,a+dx*.82+dy,a+dy,a])
		draw_polyline(pts,INK,9,true)
		draw_colored_polygon(pts,CREAM if i!=2 else GOLD)

func _word(word:String,x:float,y:float,s:int,c:Color,extrude:Color) -> void:
	var at:=Vector2(x-heavy.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x*.5,y)
	draw_string_outline(heavy,at+Vector2(1,8),word,HORIZONTAL_ALIGNMENT_LEFT,-1,s,21,INK)
	draw_string_outline(heavy,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,s,18,INK)
	draw_string_outline(heavy,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,s,9,CREAM)
	draw_string(heavy,at+Vector2(0,5),word,HORIZONTAL_ALIGNMENT_LEFT,-1,s,extrude)
	draw_string(heavy,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)

func _brand(x:float,y:float) -> void:
	draw_set_transform(Vector2(x,y)*factor,-.072,Vector2.ONE*factor)
	box(-128,-7,256,41,INK,18)
	say(0,19,"W I L L O W B R O O K",19,CREAM,true)
	star(-110,12,8)
	star(110,12,8)
	_word("AIR MAIL",0,94,91,Color("fffef4"),Color("88cff0"))
	_wings(-126,126,-1,78)
	_wings(144,126,1,64)
	_word("DASH",0,183,122,Color("ffd438"),Color("ed6626"))
	glint(161,16,14)
	glint(185,-2,6,GOLD)
	glint(-193,92,11)
	glint(134,185,10)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)

func _title(w: float,h: float,waiting: bool) -> void:
	var mid:=maxf(254,w*.236)
	var x:=mid-211
	var y:=h*.5-251
	_brand(mid,y)
	y+=223
	box(x,y+8,422,288,Color("15284782"),27)
	box(x,y,422,288,INK,27)
	box(x+4,y+4,414,280,CREAM,23)
	_stripes(x+24,y+13,389)
	button("mode",["Endless run","Family race","Weekly ghost","Team delivery"][game.mode],x+20,y+30,382,48,BLUE,23)
	envelope(x+52,y+54,31)
	chevron(Vector2(x+371,y+54),Vector2.RIGHT,8,CREAM)
	var hint: String=["Grab the parcel and find the striped gate!","Join within 8 seconds. Race for 3 gates.","Chase this week's best delivery route.","Deliver 10 parcels together in one outing."][game.mode]
	say(mid,y+108,hint,17,INK,true)
	button("go","Sorting mail…" if waiting else "Start running",x+20,y+122,382,66,GOLD,30)
	for i in 2: chevron(Vector2(x+348+i*15,y+155),Vector2.RIGHT,11,INK)
	glint(x+52,y+148,11,Color.WHITE)
	glint(x+67,y+163,6,Color.WHITE)
	button("card","Stamp book",x+20,y+207,184,54,SOFT,19)
	button("ride",["Coral board","Sky board","Mint board","Berry board"][game.style],x+218,y+207,184,54,SOFT,19)
	button("exit","Airfield" if get_tree().has_meta("airfield_dash") else "Town",22,9,98,43,GLASS)
	button("mute","Sound off" if game.muted else "Sound on",132,9,122,43,GLASS,17)
	box(w*.58-128,13,256,43,GLASS,20)
	star(w*.58-106,34,12)
	say(w*.58-87,40,"Best  %d m"%int(game.info.best),18,CREAM)
	envelope(w*.58+37,34,24)
	say(w*.58+57,40,str(int(game.info.letters)),18,GOLD)
	var a:=minf(w-192,w*.81)
	if game.mode>0 and not game.leaders.is_empty():
		box(a-151,92,302,68+game.leaders.size()*37,GLASS,20)
		say(a,131,"Weekly family records",21,GOLD,true)
		for i in game.leaders.size():
			say(a,172+i*37,"%s    •    %d m"%[game.leaders[i][0],game.leaders[i][1]],18,CREAM,true)
	box(w-328,h-83,308,64,GLASS,21)
	say(w-174,h-57,"Swipe or use arrow keys",21,CREAM,true)
	say(w-174,h-34,"Double tap or press B for your board",16,MINT,true)
	if not game.web or game.network_issue:
		box(mid-160,y+300,320,32,GLASS,16)
		say(mid,y+322,"Practice   •   Stars require an account",16,CREAM,true)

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
	button("pause","",20,15,57,55,GLASS)
	for i in 2: box(37+i*14,32,8,23,CREAM,3)
	box(88,15,225,66,GLASS,18)
	say(104,47,"%d m"%r.distance(),31,CREAM,false,true)
	say(105,70,str(r.score())+" pts",17,FOG)
	envelope(233,46,28)
	say(254,53,str(r.letters),18,GOLD)
	var mid:=w*.5
	box(mid-166,10,332,55,GLASS,19)
	say(mid,34,Route.DISTRICTS[r.district()]+"    •    "+str(r.drops)+" delivered",19,CREAM,true)
	box(mid-142,47,284,6,SOFT,3)
	var t:=fmod(r.distance(),192)/192
	box(mid-142,47,maxf(5,284*t),6,MINT,3)
	envelope(mid+35,50,18)
	star(mid+106,50,9,MINT)
	draw_circle(Vector2(mid-142+284*t,50),6,CREAM,true,-1,true)
	var tip:=""
	var q:=r.upcoming
	var slot:=(r.row+1)%16
	var remaining:=r.period-r.sub
	var pulse:=false
	var prompt:=-1
	if r.row<2 and not game.learned&4:
		pulse=r.row==1 and remaining<=26
		tip="Jump now!" if pulse else "Jump over the red arrows"
		prompt=3
	elif r.row in [2,3] and not game.learned&16:
		pulse=r.row==3 and remaining<=26
		tip="Slide now!" if pulse else "Slide under the blue arrows"
		prompt=2
	elif r.row==4 and not game.learned&32:
		tip="Dodge left or right!"
		prompt=0
		pulse=r.lane==1
	elif q.golden and slot in [9,10,11,12,13,14]:
		box(20,90,302,76,Color("512f24ed"),17)
		box(23,93,296,32,Color("ffbd29"),14)
		for i in 3: star(222+i*34,109,12,CREAM if i<r.seals else Color("a65e25"))
		say(39,116,"GOLDEN ROUTE",19,INK,false,true)
		var advice:="Take the parcel for 3 seals"
		if slot==14: advice="Deliver for +1,000!" if r.seals==3 else "Find the winged gold gate"
		elif slot>=11:
			if r.parcel and r.seals==slot-11:
				advice=("Slide" if slot==12 else "Jump")+"   •   "+["Left","Middle","Right"][q.alt]+" lane"
				prompt=2 if slot==12 else 3
				pulse=remaining<=26
			else: advice="Follow the regular letters"
		say(171,151,advice,18,CREAM,true)
	elif r.row%16 in [8,9]: tip="Grab the winged parcel"
	elif r.parcel: tip="Run through the mail gate!"
	elif r.row%16==6: tip="Ride up the mint ramp"
	elif slot in [1,2,3,4,5] and r.row>=16:
		tip=["Find the green door" if slot<=2 else "Watch for crossing vans","Weave past the tractors","Firefly trail   +150 per ring","Ride the high pier   +150","Dodge the baggage carts","Ice makes slides last longer","Catch the balloon for rings","Low gravity   •   Jump higher"][r.district()]
	if tip!="":
		box(20,94,293,40,GOLD if pulse else GLASS,19)
		say(166,121,tip,19,INK if pulse else GOLD,true)
	if game.close_call>0:
		var a:float=game.close_call/.34
		for k in [-1,1]:
			for j in 5:
				var p:=Vector2(mid+k*w*(.38+j*.024),h*(.41+j*.07))
				draw_line(p,p+Vector2(k*80,50),Color(1,1,.83,.74*a),4)
		say(mid,h*.73+24*a,"Close call!",26,CREAM,true,true)
	var items: Array=[]
	if r.express>0: items.append("Express   %d s"%ceili(r.express/60.0))
	if r.boost>0: items.append(Route.POWERS[r.power]+"   %d s"%ceili(r.boost/60.0))
	if r.board>0: items.append("Board   %d s"%ceili(r.board/60.0))
	if r.rescue: items.append("1 balloon rescue")
	if game.mode==1:
		if game.tied: items.append("Shared win!" if game.place==1 else "Tie for first place")
		elif game.winner!="": items.append(game.winner+" wins!")
		else: items.append("Place %d of %d"%[game.place,game.racers])
	elif game.mode==2: items.append("Ghost   "+game.rival if game.ghost!="" else "Set the first ghost")
	elif game.mode==3:
		var total:=maxi(game.team,r.drops)
		items.append("Team   %d / 10"%total if total<10 else "Team goal reached!")
	var top:=173 if q.golden and slot in [9,10,11,12,13,14] else (142 if tip!="" else 93)
	for i in items.size():
		box(20,top+i*41,196,34,GLASS,17)
		say(118,top+23+i*41,items[i],16,MINT,true)
	for i in 4:
		var x:=24.0+101*i if i<2 else w-217+101*(i-2)
		var y:=h-110
		rects[["l","r","d","u"][i]]=Rect2(x,y,92,88)
		box(x,y+4,92,88,Color("0a264db3"),32)
		box(x,y,92,88,Color("fff9e9ab"),32)
		box(x+2,y+2,88,84,GLASS,30)
		box(x+5,y+5,82,39,Color("ffffff14"),27)
		var center:=Vector2(x+46,y+44)
		var dir: Vector2=[Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2.UP][i]
		if pulse and (i==prompt or (prompt==0 and i==1)):
			draw_circle(center,39+3*sin(game.elapsed*22),GOLD,true,-1,true)
			chevron(center,dir,22,INK)
		else: chevron(center,dir,17,CREAM)
	button("b","Board   ×%d"%r.charges,w-405,h-94,162,55,GOLD if r.charges>0 and not r.board else GLASS)

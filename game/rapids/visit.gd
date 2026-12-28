extends RefCounted
## A visit frames the resident in its own clearing. Visiting guests and toys
## live under the clearing. They never touch the outdoor companion roster.
const Fleet := preload("res://game/rapids/fleet.gd")
const Reserve := preload("res://game/rapids/reserve.gd")
const River := preload("res://game/rapids/river.gd")
const Book := preload("res://game/rapids/logbook.gd")
const HOMES := ["Sunrise Grove","Moonlit Meadow","Frostcap Ridge","Rainbow Reach",
	"Bamboo Lookout","Starlight Spires","Millpond Jetty","Honey Orchard",
	"Lantern Hollow","Ember Peaks","Peacock Court","Waterfall Lagoon"]
const FOODS := ["Berries","Sunfruit","Leaves"]
const FOOD := [2,0,2,1,2,0,1,0,1,1,2,0]
const PRIZES := ["Snack bowl","Flower garden","Pinwheel","Rescue crest"]
const SPOTS := [Vector3(-.37,1.32,1.03),Vector3(.32,1.13,1.09),Vector3(-.25,.81,1.06)]
var park: Reserve
var book: Book
var id := -1
var task := ""
var count := 0
var partner := ""
var guest: Node3D
var guest_shadow: MeshInstance3D
var toy: Node3D
var elapsed := 0.
var jump := 0.
var tip := ""
var fade := 0.
var glint := Vector2.ZERO
var brush_at := Vector3.ZERO

func open(reserve: Reserve,ledger: Book,index: int) -> void:
	close()
	park = reserve
	book = ledger
	id = index
	park.show_garden(id)
	if park.hosts[id]:park.greet(id)
	jump = .65

func stop() -> void:
	if guest_shadow:
		guest_shadow.free()
		guest_shadow = null
		park.glens[id].get_node("Shade").position = Vector3(0,.296,.4)
	if guest:guest.free()
	if toy:toy.free()
	guest = null
	toy = null
	task = ""
	count = 0
	tip = ""
	fade = 0.
	elapsed = 0.

func close() -> void:
	stop()
	if id>=0:
		park.show_garden(-1)
		id = -1

func begin(action: String) -> void:
	stop()
	task = action
	var node := park.glens[id]
	if action=="brush":
		toy = Fleet.prop(node,"Brush",SPOTS[0])
		toy.hide()
	elif action=="play":
		# A neighbour comes over to play. Maple welcomes the first arrival.
		var other := -1
		for j in range(1,12):
			var candidate := (id+j)%12
			if book.mask&(1<<candidate):
				other = candidate
				break
		partner = "Maple" if other<0 else Fleet.Wild.TITLES[other]
		guest = Fleet.friend(node,other,Vector3(1.,.29,.65),1.31)
		guest_shadow = park.make_shadow(node)
		guest_shadow.position = Vector3(.87,.30,.52)
		node.get_node("Shade").position = Vector3(-.87,.30,.52)
		toy = Fleet.prop(node,"Ball")
		elapsed = 1.

func note(s: String) -> void:
	tip = s
	fade = 2.6

# Return the completed activity, or -1 while it is still in progress.
func act(key: String) -> int:
	var glen := park.glens[id]
	if key.begins_with("fruit") and task=="feed" and not toy:
		if int(key.right(1))!=FOOD[id]:
			note("Try "+FOODS[FOOD[id]].to_lower()+" instead")
			return -1
		toy = Fleet.prop(glen,"Treat%d"%FOOD[id])
		elapsed = 0.
		jump = .58
		return 0
	if key=="polish" and task=="brush" and count<3:
		brush_at = SPOTS[count]
		count += 1
		toy.show()
		elapsed = 0.
		if count==3:
			jump = .68
			return 1
	if key=="toss" and task=="play" and elapsed>=.67 and count<3:
		count += 1
		elapsed = 0.
		if count==3:return 2
	return -1

func animate(dt: float,cam: Camera3D) -> void:
	elapsed += dt
	jump = maxf(0.,jump-dt)
	fade = maxf(0.,fade-dt)
	var origin := park.glens[id].global_position
	var size := cam.get_viewport().get_visible_rect().size
	var tall := size.x<size.y
	var scale := minf(size.x/438.,size.y/760.) if tall else minf(size.x/762.,size.y/490.)
	var taken := (422. if tall else 386.)*scale
	var width := size.x if tall else size.x-taken
	var height := size.y-taken if tall else size.y
	var goal := origin+Vector3(0,1.38,0)
	var span := maxf(4.34*size.y/height,6.33*size.y/width)
	# Camera3D offsets move the lens. Raise the portrait boom before
	# shifting the view down for the bottom sheet so it clears the lake.
	var lift := .5*taken*span/size.y if tall else 0.
	cam.position = origin+Vector3(.38*sin(park.t*.43),2.63+lift,5.65)
	cam.look_at(goal)
	cam.fov = rad_to_deg(2.*atan(span/(2.*cam.position.distance_to(goal))))
	cam.h_offset = 0. if tall else -.5*taken*span/size.y
	cam.v_offset = -lift
	var model: Node3D = park.hosts[id]
	if not model:return
	var hop := sin(PI*minf(1.,jump/.65))
	model.position = Vector3(0,.29+.34*hop,.4)
	model.rotation = Vector3(0,.22*sin(park.t*1.71),.072*hop)
	if task=="brush":
		if count<3:glint = cam.unproject_position(origin+SPOTS[count])
		if toy.visible:
			toy.position = brush_at+Vector3(.32*sin(15.*elapsed),.075*sin(12.*elapsed),.14)
			toy.rotation.z = -.37+.14*sin(elapsed*12.)
			if elapsed>.38:toy.hide()
		if count==3 and elapsed>.55:task = ""
	elif task=="feed" and toy:
		var u := clampf(elapsed/.73,0.,1.)
		toy.position = Vector3(0,.48+.52*u+.54*sin(u*PI),2.15-1.3*u)
		toy.scale = Vector3.ONE*(1.-.96*smoothstep(.64,1.,u))
		model.rotation.x = .31*sin(PI*u)
		if u>=1.:
			task = ""
			toy.free()
			toy = null
	elif task=="play":
		var f := clampf(elapsed/.67,0.,1.)
		var arc := sin(PI*f)
		var x := -1. if count%2 else 1.
		var bob := .32*sin(PI*smoothstep(.59,1.,f))
		model.position = Vector3(-.87,.29+(bob if x>0 else 0.),.52)
		guest.position = Vector3(.87,.29+(bob if x<0 else 0.),.52)
		model.rotation.y = .76
		guest.rotation.y = -.76
		toy.position = Vector3(x*lerpf(.66,-.66,f),1.05+arc*1.15,1.09)
		toy.rotation.z = -x*TAU*f
		if count==3 and elapsed>1.22:
			var praise := tip
			stop()
			note(praise)
			jump = .64

func draw(ui) -> void:
	var tall: bool = ui.size.x<ui.size.y
	var x: float = (ui.w-350.)*.5 if tall else 24.
	var y: float = ui.h-428. if tall else ui.panel_top
	var found := bool(book.mask&(1<<id))
	var bit := 1<<id
	var crest := bool(book.crests&bit)
	ui._box(Rect2(x-4,y+4,358,416),Color("041e3c55"),24)
	ui._box(Rect2(x,y,350,416),ui.PANEL,22)
	x += 18
	ui._txt(HOMES[id].to_upper(),x,y+33,17,ui.MINT,314)
	ui._txt(Fleet.Wild.TITLES[id],x+40,y+72,29,ui.WHITE,234)
	ui._button("earlier",x,y+43,40,"‹",ui.BLUE,40,27)
	ui._button("later",x+274,y+43,40,"›",ui.BLUE,40,27)
	for j in 4:
		var done := crest if j==3 else bool(int(book.get(Book.CARE[j]))&bit)
		var at := Vector2(x+38+j*79,y+102)
		ui._box(Rect2(at-Vector2(35,7),Vector2(70,14)),(ui.GOLD if j==3 else ui.MINT) if done else ui.BLUE,6)
	if task!="":
		if task=="feed":
			ui._txt("Pick a favourite snack",x,y+163,23,ui.WHITE,314)
			ui._txt("I love "+FOODS[FOOD[id]].to_lower()+"!",x,y+203,21,ui.GOLD,314)
			for j in 3:ui._button("fruit"+str(j),x+107*j,y+226,99,FOODS[j],[ui.CORAL,ui.GOLD,ui.MINT][j],59,17)
		elif task=="brush":
			ui._txt("Brush away the sparkles",x,y+166,23,ui.WHITE,314)
			ui._txt("Sweep or tap each star",x,y+203,18,ui.SKY,314)
			ui._txt("%d / 3"%count,x,y+263,32,ui.GOLD,314)
			if count<3:
				var at: Vector2 = glint/ui.scale_ui
				ui._button("polish",at.x-27,at.y-27,54,"★",ui.GOLD,54,32)
		elif task=="play":
			ui._txt("Catch with "+partner,x,y+157,21,ui.WHITE,314)
			ui._txt("%d / 3 passes"%count,x,y+196,20,ui.MINT,314)
			ui._button("toss",x,y+222,314,"Toss!" if elapsed>=.67 and count<3 else "Catch it!",ui.GOLD if elapsed>=.67 else ui.BLUE,58,23)
		ui._button("stop",x,y+351,314,"Back")
	else:
		if found:
			for j in 3:
				var done := bool(int(book.get(Book.CARE[j]))&bit)
				ui._button(["feed","brush","play"][j],x+j*107,y+124,99,("✓ " if done else "")+["Feed","Brush","Play"][j],ui.MINT if done else ui.BLUE,48)
			var aboard := book.part(3)==2 and book.next_friend()==id
			ui._button("board",x,y+185,314,("On my raft" if aboard else "Ride on my raft") if book.count()>=4 else "Raft seat  •  rescue 4 friends",ui.MINT if aboard else ui.BLUE,44)
		else:
			ui._txt("A home is waiting",x,y+163,24,ui.WHITE,314)
			ui._txt("Complete a solo Expedition",x,y+195,18,ui.SKY,314)
			ui._txt("to bring this friend home.",x,y+218,18,ui.SKY,314)
		var distance := River.marker(id)*25
		ui._txt("Take the left fork  •  throw at 150 m" if distance==150 else "Throw a ring at %d m"%distance,x,y+256,18,ui.GOLD,314)
		ui._button("mission",x,y+267,314,"★  Replay rescue" if crest else "Rescue mission   ›",ui.GOLD,47)
		ui._button("guide",x,y+350,151,"Field guide")
		ui._button("walk",x+163,y+350,151,"Back to woods" if ui.embedded else "Sanctuary",ui.MINT)
	var hint := tip if fade>0 else ("Care adds gifts to this home" if found else "Earn a golden rescue crest")
	if ui.message!="":hint = ui.message
	ui._txt(hint,x,y+339,16,ui.MINT,314)

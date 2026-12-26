extends "res://game/balloon_climb/hud.gd"
## The same briefing straddles the scene switch and shader warmup.
const Fit := preload("res://game/hud_fit.gd")
var touch := false
var pad := false

func _ready() -> void:
	super._ready()
	touch = Fit.touch_available()
	pad = not Input.get_connected_joypads().is_empty()
	set_process(false)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#080f31"))
	var s := minf(size.x/770.0,size.y/445.0)
	var mid := size*.5/s
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*s)
	for i in 190:
		var p := Vector2(fposmod(i*147.431,mid.x*2),fposmod(i*86.57,mid.y*2))
		draw_circle(p,1.35 if i%9==0 else .6,BLUE if i%4 else Color("#86a6ce"))
	draw_circle(mid+Vector2(0,1224),1070,Color("#18579d"))
	draw_circle(mid+Vector2(0,1228),1070,MINT)
	draw_circle(mid+Vector2(0,1232),1070,Color("#136ebe"))
	_label("BALLOON CLIMB     /     ORBITAL DOCK",0,mid.y-163,14,MINT,mid.x*2)
	_label("Skydive home",0,mid.y-110,40,WHITE,mid.x*2)
	var action := "A" if pad else "FLARE" if touch else "Space"
	var pull := "X" if pad else "PULL" if touch else "E"
	var tips := [
		["Up to 100 Stars","Steer the white dot","through each ring."],
		["Take the fork","Small gold rings","pay 10 Stars each."],
		["50 for a bullseye","Hold "+action+" just","before touchdown."]]
	for i in 3:
		var p := mid+Vector2(224*(i-1),-42)
		if i==0:
			draw_circle(p,29,BLUE)
			draw_circle(p,21,MINT,false,4,true)
			draw_circle(p,5,WHITE)
		elif i==1:
			draw_circle(p,25,GOLD,false,4,true)
			_star(p,15)
		else:
			for j in 5:
				draw_circle(p,28-5.5*j,GOLD if j==4 else Color("#ff425b") if j%2==0 else WHITE)
		for j in 3:
			_label(tips[i][j],p.x-110,p.y+59+j*24,19 if j==0 else 16,WHITE if j==0 else Color("#b7d7f4"),220)
	_tag("The chute opens automatically. Use "+pull+" to open early.",mid.x,mid.y+89,15,MINT)
	_label("Preparing the landing zone…",0,mid.y+194,16,WHITE,mid.x*2)

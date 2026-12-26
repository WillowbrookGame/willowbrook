extends Control
## A quick receipt on the reef. The trophies live in the Dive Shop.
const REWARDS := preload("res://game/scuba/coral_rewards.gd")
const UI := preload("res://game/scuba/dive_style.gd")
const WHITE := Color("#fff8eb")
const MUTED := Color("#a6cadd")
const TIERS := [Color("#4c7086"),Color("#ed9d62"),Color("#c3d9f4"),Color("#ffd34d"),Color("#92ffe5")]
var wins: Array = [0,0,0,0]
var index := -1
var earned := 0
var balance := 0
var bonus := false
var _time := 0.0
var _s := 1.0
var _area := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)

func fit(s: float, area: Vector2) -> void:
	_s = s
	_area = area
	size = area*s

func reveal(site: int, counts: Array, amount: int, stars: int, full: bool) -> void:
	index = site
	wins = counts.duplicate()
	earned = amount
	balance = stars
	bonus = full
	_time = 0
	show()
	set_process(true)

func _process(dt: float) -> void:
	_time += dt
	if _time>=3.7:
		hide()
		set_process(false)
	queue_redraw()

func _label(at: Vector2, text: String, font: int, color := WHITE) -> void:
	draw_string(ThemeDB.fallback_font,at-Vector2(215,0),text,HORIZONTAL_ALIGNMENT_CENTER,430,font,color)

func _star(at: Vector2, r: float, color: Color) -> void:
	if r<.7: return
	var pts := PackedVector2Array()
	for i in 10: pts.append(at+Vector2.UP.rotated(i*TAU/10)*r*(.49 if i%2 else 1.0))
	draw_colored_polygon(pts,color)

func _pin(at: Vector2, site: int, r: float) -> void:
	var rank := mini(4,wins[site])
	var tint: Color = REWARDS.COLORS[site] if rank else TIERS[0]
	var edge: Color = WHITE if rank else Color("#698fa1")
	draw_circle(at+Vector2.DOWN*3,r,Color("#011c33"))
	draw_circle(at,r,TIERS[rank])
	draw_circle(at,r*.87,Color("#103d55"))
	match site:
		0:
			var tail := PackedVector2Array()
			for p in [Vector2(-.27,0),Vector2(-.65,-.36),Vector2(-.65,.36)]: tail.append(at+p*r)
			draw_colored_polygon(tail,tint)
			draw_circle(at+Vector2(.13,0)*r,r*.41,tint)
			draw_circle(at+Vector2(.26,-.09)*r,r*.108,UI.INK)
			draw_arc(at+Vector2(.18,.02)*r,r*.26,1.97,4.2,16,edge,2,true)
		1:
			draw_circle(at,r*.58,tint)
			var spiral := PackedVector2Array()
			for i in 51: spiral.append(at+Vector2.RIGHT.rotated(i*.24)*(.045+i*.0098)*r)
			draw_polyline(spiral,edge,r*.07,true)
		2:
			for i in 4:
				var w := (.48-i*.085)*r
				var p := at+Vector2(i*.041-.08,.32-i*.244)*r
				draw_colored_polygon(PackedVector2Array([p+Vector2(-w,0),p+Vector2(0,-w),p+Vector2(w,0)]),tint)
				draw_line(p+Vector2(-w,0),p+Vector2(w,0),edge,.07*r,true)
		3:
			var p := at+Vector2.DOWN*r*.43
			for i in range(-3,4):
				var end := p+Vector2.UP.rotated(i*.25)*r*.88
				draw_line(p,end,tint,r*.19,true)
				draw_circle(end,.092*r,edge)
			draw_circle(p,r*.12,edge)
	if rank>0:
		_star(at+Vector2(.65,-.65)*r,r*.27,TIERS[rank])

func _draw() -> void:
	if _s<=0: return
	var y := 139.0 if _area.x>=940 else (367.0 if _area.x<600 else 237.0)
	var center := Vector2(_area.x*.5,minf(y,_area.y-109))
	var zoom := clampf(_time*5,.2,1)*clampf((3.7-_time)*3,.2,1)
	draw_set_transform(center*_s,0,Vector2.ONE*_s*zoom)
	var tint: Color = TIERS[mini(wins[index],4)]
	draw_style_box(UI.box(Color("#052942f7"),18,tint,2),Rect2(-157,-43,314,86))
	_pin(Vector2(-110,-1),index,32)
	_label(Vector2(36,-14),REWARDS.tier(wins[index])+" "+REWARDS.TITLES[index],15,tint)
	_label(Vector2(36,10),"+%d %s" % [earned,"Star" if earned==1 else "Stars"],21,UI.GOLD)
	_label(Vector2(36,30),"Set bonus included!" if bonus else "%d Stars total" % balance,13,MUTED)
	for j in 16:
		var t := clampf(_time*.74-j*.021,0,1)
		var v := Vector2.RIGHT.rotated(j*TAU/16)
		_star(Vector2(v.x*163,v.y*54)*(1+t*.44),8*(1-t),UI.GOLD)

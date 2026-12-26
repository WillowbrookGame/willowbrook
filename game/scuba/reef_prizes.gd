extends Control
## A compact prize reveal on the reef and the permanent case at the shop.
const REWARDS := preload("res://game/scuba/coral_rewards.gd")
const UI := preload("res://game/scuba/dive_style.gd")
const WHITE := Color("#fff8eb")
const MUTED := Color("#a6cadd")
const TIERS := [Color("#4c7086"),Color("#ed9d62"),Color("#c3d9f4"),Color("#ffd34d"),Color("#92ffe5")]
var wins: Array = [0,0,0,0]
var index := -1
var earned := 0
var balance := 0
var bag := 0
var bonus := false
var _time := 0.0
var _s := 1.0
var _area := Vector2.ZERO
var _back: Button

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

func display(counts: Array, stars: int, close: Callable) -> void:
	index = -1
	wins = counts.duplicate()
	balance = stars
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_back = Button.new()
	_back.text = "Back to Dive Master"
	add_child(_back)
	_back.pressed.connect(close)
	resized.connect(_layout)
	_layout()
	_back.grab_focus()
	show()

func _layout() -> void:
	_s = minf(1.5,minf(size.x/456.0,size.y/484.0))
	if _s<=0: return
	_area = size/_s
	UI.button(_back,_s,true)
	_back.size = Vector2(254,46)*_s
	_back.position = size*.5+Vector2(-127,163)*_s
	queue_redraw()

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
	if index<0:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#02182cd9"))
		draw_set_transform(size*.5,0,Vector2.ONE*_s)
		draw_style_box(UI.box(Color("#082b43"),23,Color("#55cbc0"),2),Rect2(-217,-232,434,464))
		_label(Vector2(0,-193),"Coral Kingdom",25)
		_label(Vector2(0,-165),"Reef prizes    •    %d Stars" % balance,16,UI.GOLD)
		for i in 4:
			var at := Vector2(-101+202*(i%2),-85+135*(i/2))
			draw_style_box(UI.box(Color("#0e415c"),15),Rect2(at-Vector2(97,64),Vector2(194,129)))
			_pin(at+Vector2.UP*22,i,34)
			_label(at+Vector2.DOWN*33,REWARDS.TITLES[i],16)
			var level := REWARDS.tier(wins[i])
			if wins[i]>0: level += "   ×%d" % wins[i]
			else: level = ["Herd the sunfins","Help Pip","Help Fizz","Help Dot"][i]
			if i>0 and (bag & (1<<(i-1)))!=0: level = "Shell in pouch"
			_label(at+Vector2.DOWN*54,level,14,MUTED if not wins[i] else TIERS[mini(4,wins[i])])
		_label(Vector2(0,144),"Royal pearl trail unlocked!" if REWARDS.complete(wins) else "Collect all four for a pearl trail and +4 Stars",15,UI.GOLD)
		return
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

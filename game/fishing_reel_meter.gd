extends Control
## A three-pull timing game. Small, non-modal, with shape/text cues in addition to color.
const FISHING := preload("res://game/fishing_game.gd")
const PAPER := Color("#143f3f")
const MINT := Color("#6bedae")
const GOLD := Color("#ffdd87")
const CREAM := Color("#fffaf0")
const CORAL := Color("#ff917a")
const INK := Color("#092e34")
var _game: FISHING
var _s := 1.0
var _panel := StyleBoxFlat.new()
var _track := StyleBoxFlat.new()
var _target := StyleBoxFlat.new()
var _flash := 0.0
var _good := false

func _init() -> void:
	name = "ReelMeter"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.bg_color = PAPER
	_panel.border_color = Color("#64b9ab")
	_track.bg_color = INK
	_target.bg_color = MINT
	hide()

func fit(view: Vector2, scale_factor: float) -> void:
	_s = scale_factor
	# Respect the actual layout of the jump/cast stack, including tablets with
	# a camera thumbstick and the very short landscape-phone fallback.
	var right_edge := view.x - 12.0*_s
	var top := 91.0*_s
	for other in get_parent().get_children():
		if not other is Button: continue
		var rect: Rect2 = other.get_global_rect()
		if rect.position.y < top+76.0*_s and rect.end.y > top and rect.position.x > view.x*.38:
			right_edge = minf(right_edge,rect.position.x-8.0*_s)
	var w := maxf(120.0*_s,minf(370.0*_s,right_edge-12.0*_s))
	size = Vector2(w, 76.0*_s)
	position = Vector2(minf((view.x-w)*.5,right_edge-w),top).round()
	_panel.set_corner_radius_all(roundi(16.0*_s))
	_panel.set_border_width_all(maxi(1,roundi(1.5*_s)))
	_track.set_corner_radius_all(roundi(9.0*_s))
	_target.set_corner_radius_all(roundi(7.0*_s))

func pulse(good: bool) -> void:
	_flash = 0.38
	_good = good

func sync(game: FISHING, delta: float) -> void:
	_game = game
	visible = game.phase() == "reeling"
	_flash = maxf(0.0, _flash - delta)
	if visible:
		queue_redraw()
	else:
		_flash = 0.0

func _draw() -> void:
	if not visible or _game == null or _game.phase() != "reeling":
		return
	var fight: Dictionary = _game.line.reel
	var width := size.x / _s
	var bar := width - 36.0
	var left := 18.0
	var count := int(fight.pulls)
	var green := _game.on_target()
	var remaining := maxf(0.0, float(_game.line.expires_at) - float(_game.line.age))
	var font := ThemeDB.fallback_font
	var flash := _flash > 0.0
	var accent := (MINT if _good else CORAL) if flash else (GOLD if green else CREAM)
	_panel.border_color = accent if flash or green else Color("#64b9ab")
	draw_style_box(_panel,Rect2(Vector2.ZERO,size))
	var prompt := "Pull now!" if green else "Pull in the green"
	if flash and not green:
		prompt = "Nice pull!" if _good else "Slipped!  %d left" % (FISHING.SLIPS-int(fight.slips))
	if width < 280.0:
		if width < 190.0:
			prompt = "Now!" if green else "Wait"
		draw_string(font,Vector2(10,25)*_s,prompt,HORIZONTAL_ALIGNMENT_LEFT,(width-69.0)*_s,roundi(15*_s),accent)
		draw_string(font,Vector2(width-48.0,25)*_s,"%d / 3" % count,HORIZONTAL_ALIGNMENT_RIGHT,36.0*_s,roundi(15*_s),GOLD)
	else:
		draw_string(font,Vector2(16,25)*_s,prompt,HORIZONTAL_ALIGNMENT_LEFT,(width-148.0)*_s,roundi(16*_s),accent)
		# Filled fish track the three successful pulls; a miss never resets them.
		for i in FISHING.PULLS:
			var at := Vector2(width - 107.0 + i*22.0, 19.0)*_s
			var color := GOLD if i < count else Color("#43716c")
			draw_circle(at,6.4*_s,color)
			draw_colored_polygon(PackedVector2Array([at+Vector2(-3,0)*_s,at+Vector2(-10,-5)*_s,at+Vector2(-10,5)*_s]),color)
			draw_circle(at+Vector2(2.5,-1.3)*_s,1.3*_s,INK)
		draw_string(font,Vector2(width-50.0,25)*_s,"%ds" % ceili(remaining),HORIZONTAL_ALIGNMENT_RIGHT,35.0*_s,roundi(15.0*_s),CORAL if remaining < 5.0 else CREAM)
	draw_style_box(_track,Rect2(Vector2(left-4,39)*_s,Vector2(bar+8.0,21.0)*_s))
	var goal := float(FISHING.PULL_TARGETS[count])
	draw_style_box(_target,Rect2(Vector2(left+(goal-FISHING.PULL_RADIUS)*bar,41)*_s,Vector2(2*FISHING.PULL_RADIUS*bar,17)*_s))
	for side in [-1,1]:
		var center := Vector2(left+(goal+side*0.122)*bar,49.5)*_s
		draw_polyline(PackedVector2Array([center+Vector2(side*4,-4)*_s,center,center+Vector2(side*4,4)*_s]),PAPER,2.0*_s,true)
	var p := Vector2(left+_game.pull_position()*bar,49.5)*_s
	draw_circle(p,11.0*_s,INK)
	draw_circle(p,8.5*_s,CREAM)
	draw_arc(p,4.6*_s,PI,TAU,12,Color("#fb6b49"),7.5*_s,true)
	draw_line(p-Vector2(8.6,0)*_s,p+Vector2(8.6,0)*_s,INK,1.6*_s,true)
	draw_line(p+Vector2(0,9)*_s,p+Vector2(0,15)*_s,GOLD,2.6*_s,true)

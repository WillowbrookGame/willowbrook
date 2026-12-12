extends Control
## Float control plus a sustained catch gauge. Non-modal and readable when compact.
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
var _fill := StyleBoxFlat.new()

func _init() -> void:
	name = "ReelMeter"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.bg_color = PAPER
	_panel.border_color = Color("#64b9ab")
	_track.bg_color = INK
	_target.bg_color = MINT
	_fill.bg_color = GOLD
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
	_fill.set_corner_radius_all(roundi(3.0*_s))

func sync(game: FISHING, _delta: float) -> void:
	_game = game
	visible = game.phase() == "reeling"
	if visible:
		queue_redraw()


func _draw() -> void:
	if not visible or _game == null or _game.phase() != "reeling":
		return
	var fight: Dictionary = _game.line.reel
	var width := size.x / _s
	var bar := width - 36.0
	var left := 18.0
	var green := _game.on_target()
	var progress := float(fight.progress)
	var remaining := maxf(0.0, float(_game.line.expires_at) - float(_game.line.age))
	var font := ThemeDB.fallback_font
	var accent := GOLD if green else CREAM
	_panel.border_color = accent if green else Color("#64b9ab")
	draw_style_box(_panel,Rect2(Vector2.ZERO,size))
	var goal := _game.reel_zone()
	var marker := _game.reel_marker()
	var prompt := "Tap to reel" if marker<goal-FISHING.REEL_RADIUS*.36 else "Let it drift"
	if green and marker>=goal-FISHING.REEL_RADIUS*.36 and marker<=goal+FISHING.REEL_RADIUS*.36:
		prompt = "In the green!"
	if progress >= 1.0:
		prompt = "Lifting fish..."
	var compact := width < 228.0
	draw_string(font,Vector2(14,20)*_s,prompt,HORIZONTAL_ALIGNMENT_LEFT,(width-64.0 if compact else width-94.0)*_s,roundi(15*_s),accent)
	draw_string(font,Vector2(width-47.0,20)*_s,"%ds" % ceili(remaining),HORIZONTAL_ALIGNMENT_RIGHT,34.0*_s,roundi(13.0*_s),CORAL if remaining < 5.0 else CREAM)
	draw_style_box(_track,Rect2(Vector2(left-4,29)*_s,Vector2(bar+8.0,21.0)*_s))
	draw_style_box(_target,Rect2(Vector2(left+(goal-FISHING.REEL_RADIUS)*bar,31)*_s,Vector2(2*FISHING.REEL_RADIUS*bar,17)*_s))
	for side in [-1,1]:
		var center := Vector2(left+(goal+side*0.122)*bar,39.5)*_s
		draw_polyline(PackedVector2Array([center+Vector2(side*4,-4)*_s,center,center+Vector2(side*4,4)*_s]),PAPER,2.0*_s,true)
	var p := Vector2(left+marker*bar,39.5)*_s
	draw_circle(p,11.0*_s,INK)
	draw_circle(p,8.5*_s,CREAM)
	draw_arc(p,4.6*_s,PI,TAU,12,Color("#fb6b49"),7.5*_s,true)
	draw_line(p-Vector2(8.6,0)*_s,p+Vector2(8.6,0)*_s,INK,1.6*_s,true)
	# A second rail shows cumulative catch progress, not the float position.
	draw_string(font,Vector2(14,66)*_s,"Catch",HORIZONTAL_ALIGNMENT_LEFT,50.0*_s,roundi(12*_s),CREAM)
	var fill_pos := Vector2(58,58)*_s
	var fill_size := Vector2(width-72,8)*_s
	draw_style_box(_track,Rect2(fill_pos,fill_size))
	if progress > 0.0:
		draw_style_box(_fill,Rect2(fill_pos,Vector2(maxf(2.0*_s,fill_size.x*progress),fill_size.y)))

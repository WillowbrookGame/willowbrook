extends Control
## The button and gauge always give the same advice. The player still has
## complete control over tension, including while the fish is pulling.
const FISHING := preload("res://game/fishing_game.gd")
const PAPER := Color("#103947")
const MINT := Color("#76f5c9")
const GOLD := Color("#ffd66d")
const CREAM := Color("#fff8e1")
const CORAL := Color("#ff9073")
const INK := Color("#062735")
const REST_AT := .63
const RESUME_AT := .27
var _game: FISHING
var _resting := false
var _s := 1.0
var _panel := StyleBoxFlat.new()
var _track := StyleBoxFlat.new()
var _target := StyleBoxFlat.new()
var _fill := StyleBoxFlat.new()
var prompt := ""
var accent := MINT


func _init() -> void:
	name = "ReelMeter"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.bg_color = PAPER
	_track.bg_color = INK
	_fill.bg_color = GOLD
	hide()


func fit(view: Vector2, scale_factor: float) -> void:
	_s = scale_factor
	if view.x/_s < 400 and view.y/_s < 400:
		# Fit above Jump and left of the menu on very short touch screens.
		position = Vector2(12,13)*_s
		size = Vector2(view.x-170*_s,72*_s)
		_s = size.y/93.0
	else:
		var right_edge := view.x - 12.0*_s
		var top := (13.0 if view.x/_s >= 540 else 82.0)*_s
		for other in get_parent().get_children():
			if not other is Button: continue
			var rect: Rect2 = other.get_global_rect()
			if rect.position.y < top+93.0*_s and rect.end.y > top and rect.position.x > view.x*.38:
				right_edge = minf(right_edge,rect.position.x-8.0*_s)
		var w := maxf(120.0*_s,minf(360.0*_s,right_edge-12.0*_s))
		size = Vector2(w,93.0*_s)
		position = Vector2(minf((view.x-w)*.5,right_edge-w),top).round()
		if view.x/_s >= 540 and view.x/_s < 850:
			position.x = 12*_s
	_panel.set_corner_radius_all(roundi(16*_s))
	_panel.set_border_width_all(roundi(2*_s))
	for box: StyleBoxFlat in [_track,_target,_fill]:
		box.set_corner_radius_all(7)


func sync(game: FISHING, winding: bool) -> void:
	_game = game
	visible = game.phase() == "reeling"
	if not visible:
		_resting = false
		return
	var fight: Dictionary = game.line.reel
	# Show the release cue before the red zone. Keep it stable through the
	# surge, even when the player reacts early and the gauge cools quickly.
	_resting = FISHING.fish_surges(fight.step) or fight.tension >= (RESUME_AT if _resting else REST_AT)
	if fight.red >= FISHING.SNAP_STEPS or fight.progress >= 1.0:
		prompt = "Snapped" if fight.red >= FISHING.SNAP_STEPS else "Landed!"
		accent = CORAL if fight.red >= FISHING.SNAP_STEPS else GOLD
	elif _resting:
		prompt = "Let go!" if winding else "Wait"
		accent = CORAL if winding else GOLD
	else:
		prompt = "Keep holding" if winding else "Hold to reel"
		accent = MINT
	queue_redraw()


func _draw() -> void:
	if _game == null or _game.phase() != "reeling":
		return
	var fight: Dictionary = _game.line.reel
	var width := size.x/_s
	var tension := float(fight.tension)
	var progress := float(fight.progress)
	var remaining := maxf(0.0,float(_game.line.expires_at)-float(_game.line.age))
	var font := ThemeDB.fallback_font
	_panel.border_color = accent
	draw_style_box(_panel,Rect2(Vector2.ZERO,size))
	var compact := width < 220
	draw_string(font,Vector2(14,25)*_s,prompt,HORIZONTAL_ALIGNMENT_LEFT,(width-61)*_s,roundi((14 if compact else 19)*_s),accent)
	draw_string(font,Vector2(width-52,24)*_s,"%ds" % ceili(remaining),HORIZONTAL_ALIGNMENT_RIGHT,37*_s,roundi(14*_s),CREAM)
	var start := 14.0 if compact else 82.0
	var rail := width-start-14.0
	if not compact:
		draw_string(font,Vector2(14,50)*_s,"Tension",HORIZONTAL_ALIGNMENT_LEFT,63*_s,roundi(14*_s),CREAM)
		draw_string(font,Vector2(14,77)*_s,"Catch",HORIZONTAL_ALIGNMENT_LEFT,63*_s,roundi(14*_s),CREAM)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_s)
	draw_style_box(_track,Rect2(start,36,rail,16))
	var danger_edge := start + rail*FISHING.DANGER_TENSION
	draw_rect(Rect2(danger_edge,37,rail*(1.0-FISHING.DANGER_TENSION)-2,14),Color("#9c4140"))
	_target.bg_color = CORAL if tension >= FISHING.DANGER_TENSION else (GOLD if _resting else MINT)
	if tension > .0:
		draw_style_box(_target,Rect2(start,36,maxf(2,rail*tension),16))
	draw_line(Vector2(danger_edge,34),Vector2(danger_edge,54),CREAM,2,true)
	draw_style_box(_track,Rect2(start,65,rail,11))
	draw_style_box(_fill,Rect2(start,65,maxf(2,rail*progress),11))
	var pos := Vector2(start+rail*progress,70.5)
	draw_circle(pos,7.5,GOLD,true,-1,true)
	draw_colored_polygon(PackedVector2Array([pos+Vector2(-6,0),pos+Vector2(-14,-6),pos+Vector2(-14,6)]),GOLD)
	draw_circle(pos+Vector2(3,-1),1.7,INK)

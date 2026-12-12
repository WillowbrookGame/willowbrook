extends Control
## Two clear meters: tension to manage, and distance to reel the fish.
const FISHING := preload("res://game/fishing_game.gd")
const PAPER := Color("#143f3f")
const MINT := Color("#6bedae")
const GOLD := Color("#ffdd87")
const CREAM := Color("#fffaf0")
const CORAL := Color("#ff917a")
const INK := Color("#092e34")
var _game: FISHING
var _winding := false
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
		if rect.position.y < top+93.0*_s and rect.end.y > top and rect.position.x > view.x*.38:
			right_edge = minf(right_edge,rect.position.x-8.0*_s)
	var w := maxf(120.0*_s,minf(370.0*_s,right_edge-12.0*_s))
	size = Vector2(w, 93.0*_s)
	position = Vector2(minf((view.x-w)*.5,right_edge-w),top).round()
	_panel.set_corner_radius_all(roundi(16.0*_s))
	_panel.set_border_width_all(maxi(1,roundi(1.5*_s)))
	_track.set_corner_radius_all(roundi(9.0*_s))
	_target.set_corner_radius_all(roundi(7.0*_s))
	_fill.set_corner_radius_all(roundi(3.0*_s))

func sync(game: FISHING,winding: bool) -> void:
	_game = game
	_winding = winding
	visible = game.phase() == "reeling"
	if visible:
		queue_redraw()


func _draw() -> void:
	if not visible or _game == null or _game.phase() != "reeling":
		return
	var fight: Dictionary = _game.line.reel
	var width := size.x / _s
	var tension := float(fight.tension)
	var progress := float(fight.progress)
	var surging := FISHING.fish_surges(int(fight.step))
	var danger := tension >= FISHING.DANGER_TENSION
	var remaining := maxf(0.0, float(_game.line.expires_at)-float(_game.line.age))
	var font := ThemeDB.fallback_font
	var prompt := "Reeling..." if _winding else "Hold to reel"
	var accent := MINT
	if danger or (surging and tension>=.52):
		prompt = "Let go!" if _winding else "Wait for low tension"
		accent = CORAL
	elif surging:
		prompt = "Fish is pulling"
		accent = GOLD
	if progress >= 1.0:
		prompt = "Lifting fish..."
	if int(fight.red)>=FISHING.SNAP_STEPS:
		prompt = "Line snapped"
	_panel.border_color = accent if tension>.48 or surging else Color("#64b9ab")
	draw_style_box(_panel,Rect2(Vector2.ZERO,size))
	var compact := width<215.0
	draw_string(font,Vector2(13,21)*_s,prompt,HORIZONTAL_ALIGNMENT_LEFT,(width-59.0)*_s,roundi((13.0 if compact else 15.0)*_s),accent)
	draw_string(font,Vector2(width-49.0,21)*_s,"%ds" % ceili(remaining),HORIZONTAL_ALIGNMENT_RIGHT,35.0*_s,roundi(13.0*_s),CREAM)
	draw_string(font,Vector2(14,42)*_s,"Tension",HORIZONTAL_ALIGNMENT_LEFT,57.0*_s,roundi(12*_s),CREAM)
	var rail := width-30.0
	draw_style_box(_track,Rect2(Vector2(14,48)*_s,Vector2(rail,13)*_s))
	var danger_edge := 14.0+rail*FISHING.DANGER_TENSION
	draw_rect(Rect2(Vector2(danger_edge,49)*_s,Vector2(rail*(1.0-FISHING.DANGER_TENSION)-1,11)*_s),Color("#803f3f"))
	if tension>.0:
		_target.bg_color = CORAL if danger else (GOLD if tension>=.51 else MINT)
		draw_style_box(_target,Rect2(Vector2(14,48)*_s,Vector2(maxf(2.0,rail*tension),13)*_s))
	draw_line(Vector2(danger_edge,45)*_s,Vector2(danger_edge,63)*_s,CREAM,1.0*_s,true)
	draw_string(font,Vector2(14,79)*_s,"Catch",HORIZONTAL_ALIGNMENT_LEFT,42.0*_s,roundi(12*_s),CREAM)
	var fill_pos := Vector2(58,71)*_s
	var fill_size := Vector2(width-73,8)*_s
	draw_style_box(_track,Rect2(fill_pos,fill_size))
	if progress > .0:
		draw_style_box(_fill,Rect2(fill_pos,Vector2(maxf(2.0*_s,fill_size.x*progress),fill_size.y)))

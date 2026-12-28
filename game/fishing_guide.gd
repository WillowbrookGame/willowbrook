extends Control
## Non-interactive canvas cues stay legible when a rail crosses the float.
const FISHING := preload("res://game/fishing_game.gd")
const INK := Color("#103947")
const GOLD := Color("#ffd66d")
const FOAM := Color("#fff8e1")
const MINT := Color("#76f5c9")
const CORAL := Color("#ff9073")

var _s := 1.0
var _tag := StyleBoxFlat.new()
var _prompt := ""
var _accent := FOAM
var _pin := Vector2.INF
var _near_fish := false
var _bite_left := -1.0
var _float := false
var _hint := ""
var _species := ""
var _worth := ""
var _thumbnail: Texture2D
var _compact_catch := false
var _catch_rect := Rect2()


func _init() -> void:
	name = "CastingGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	_tag.bg_color = INK
	hide()


func fit(view: Vector2, s: float) -> void:
	# Leave room for the top-right menu even at the narrowest touch widths.
	_s = s * clampf((view.x/s - 158.0)/202.0, .8, 1.0)
	_tag.set_corner_radius_all(19)
	_tag.set_border_width_all(2)
	size = Vector2(202,38)*_s
	position = Vector2((view.x-size.x)*.5, 13*s).round()
	if view.x/s < 540:
		position.x = 12*s
	# On short screens Jump moves beside the camera stick. Use the same
	# top-left space as the casting hint and leave the landed fish in view.
	_compact_catch = view.x/s < 500 and view.y/s < 540
	if _compact_catch:
		_catch_rect = Rect2(position,Vector2(202,64)*_s)
	else:
		var origin := Vector2((view.x-288*_s)*.5, 13*s)
		if view.x/s < 640:
			origin = Vector2(12,78 if view.x/s < 460 else 13)*s
		_catch_rect = Rect2(origin,Vector2(288,74)*_s)
	queue_redraw()


func aim(game: FISHING, target: Vector3, feet: Vector3, camera: Camera3D, beach_basis := Basis.IDENTITY) -> void:
	_near_fish = target.is_finite() and not game.fish_in_reach(target).is_empty()
	if feet.z > 5.0:
		_near_fish = false
		_hint = "Walk to the shore"
		return
	if _near_fish:
		_hint = "Fish in reach!"
		return
	_hint = "Aim at open water" if not target.is_finite() else "Look for a fish"
	var closest := INF
	for fish in game.population:
		if fish.get("reserved",false):
			continue
		var offset: Vector3 = fish.position - feet
		offset.y = 0
		var distance := offset.length()
		if distance >= closest:
			continue
		closest = distance
		var side := (beach_basis*offset).dot(camera.global_basis.x)
		var ahead := (beach_basis*offset).dot(-camera.global_basis.z)
		if ahead < 0 or absf(side) > distance*.26:
			_hint = "Turn left for fish" if side < 0 else "Turn right for fish"
		elif distance > 17.0:
			_hint = "Move closer to fish"
		else:
			_hint = "Aim lower" if target.is_finite() and target.distance_to(feet) > distance else "Aim farther"


func sync(game: FISHING, camera: Camera3D, target: Vector3) -> void:
	var phase := game.phase()
	visible = phase != "reeling" and phase != "casting"
	if not visible:
		return
	_float = phase != "idle"
	_bite_left = -1.0
	_pin = Vector2.INF
	if target.is_finite() and not camera.is_position_behind(target):
		var pin := camera.unproject_position(target)
		if get_viewport_rect().grow(-20*_s).has_point(pin):
			_pin = (pin-position)/_s
	if not _float:
		_prompt = _hint
		_accent = GOLD if _near_fish else FOAM
	elif game.line.empty:
		_prompt = "No fish • Reel in"
		_accent = FOAM
	elif phase == "bite":
		_bite_left = clampf((game.line.expires_at-game.line.age)/FISHING.REEL_WINDOW,0,1)
		_prompt = "Hook now!"
		_accent = GOLD
	else:
		_prompt = "Nibble • Wait" if phase == "nibble" else "Wait for the bite"
		_accent = CORAL if phase == "nibble" else MINT
	queue_redraw()


func show_catch(species: String, worth: String, thumbnail: Texture2D) -> void:
	_species = species
	_worth = worth
	_thumbnail = thumbnail
	show()
	queue_redraw()


func clear_catch() -> void:
	_species = ""
	_thumbnail = null
	hide()


func _draw_catch() -> void:
	_tag.border_color = GOLD
	var origin := _catch_rect.position - position
	draw_set_transform(origin,0,Vector2.ONE*_s)
	draw_style_box(_tag,Rect2(Vector2.ZERO,_catch_rect.size/_s))
	if not _compact_catch:
		draw_circle(Vector2(40,37),29,Color("#236773"),true,-1,true)
		if _thumbnail != null:
			draw_texture_rect(_thumbnail,Rect2(6,14,68,46),false)
	draw_set_transform(origin,0)
	var inset := 12 if _compact_catch else 77
	var width := _catch_rect.size.x-(inset+12)*_s
	var baseline := 26 if _compact_catch else 32
	_catch_text(_species,Vector2(inset,baseline)*_s,width,19,FOAM)
	_catch_text(_worth,Vector2(inset,baseline+23)*_s,width,14,GOLD)


func _catch_text(value: String, at: Vector2, width: float, pt: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	while pt > 11 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(pt*_s)).x > width:
		pt -= 1
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,width,roundi(pt*_s),color)


func _draw() -> void:
	if not _species.is_empty():
		_draw_catch()
		return
	var hot := _bite_left >= 0
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_s)
	if _pin.is_finite():
		var radius := 21.0 if hot else (12.0 if _float else 18.0)
		for i in 4:
			var start := PI*.5*i+.24
			var end := PI*.5*(i+1)-.24
			draw_arc(_pin,radius,start,end,9,INK,5,true)
			draw_arc(_pin,radius,start,end,9,_accent,2.5,true)
		if hot:
			draw_circle(_pin,15,INK,true,-1,true)
			draw_line(_pin-Vector2(0,8),_pin+Vector2(0,2),GOLD,3,true)
			draw_circle(_pin+Vector2(0,7),2,GOLD,true,-1,true)
		elif not _float:
			draw_circle(_pin,4,INK,true,-1,true)
			draw_circle(_pin,2.5,_accent,true,-1,true)
	if _prompt.is_empty():
		return
	_tag.border_color = _accent
	draw_style_box(_tag,Rect2(0,0,202,38))
	# A fish-shaped badge also marks a promising cast without relying on colour.
	if not _float and _near_fish:
		draw_circle(Vector2(28,19),7,GOLD,true,-1,true)
		draw_colored_polygon(PackedVector2Array([Vector2(21,19),Vector2(14,13),Vector2(14,25)]),GOLD)
		draw_circle(Vector2(31,18),1.5,INK)
	else:
		draw_arc(Vector2(23,19),8,0,TAU,24,Color("#46737d"),3,true)
		draw_arc(Vector2(23,19),8,-PI/2,-PI/2+TAU*(_bite_left if hot else .75),24,_accent,3,true)
	draw_set_transform(Vector2.ZERO,0)
	draw_string(ThemeDB.fallback_font,Vector2(39,25)*_s,_prompt,HORIZONTAL_ALIGNMENT_CENTER,
		151*_s,roundi((18 if hot else 16)*_s),_accent)

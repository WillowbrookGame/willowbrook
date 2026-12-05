extends Control
signal leave_requested
signal regular_job_requested
signal timing_requested

const RECIPE := preload("res://game/cafe/kitchen_recipe.gd")
const ART := {
	"bread":preload("res://game/cafe/kitchen_art/bread.svg"),
	"butter":preload("res://game/cafe/kitchen_art/butter.svg"),
	"cheese":preload("res://game/cafe/kitchen_art/cheese.svg"),
	"raw":preload("res://game/cafe/kitchen_art/raw.svg"),
	"toast":preload("res://game/cafe/kitchen_art/toast.svg"),
	"skillet":preload("res://game/cafe/kitchen_art/skillet.svg"),
	"spatula":preload("res://game/cafe/kitchen_art/spatula.svg"),
	"plate":preload("res://game/cafe/kitchen_art/plate.svg"),
	"scrap":preload("res://game/cafe/kitchen_art/scrap.svg"),
	"customer":preload("res://game/cafe/kitchen_art/customer.svg"),
}
const CREAM := Color("#fff0cf")
const SOFT := Color("#ded0a8")
const GOLD := Color("#ffd473")
const MINT := Color("#b7dab3")
const DEEP := Color("#182f2d")
const INK := Color("#273d34")
const DRAGS := ["butter","cheese","lid","spatula","sandwich","plated"]
const DROPS := ["board","skillet","plate","scrap","serve"]
const BUTTONS := ["pause","old","job","close"]
const WIDE := {
	"board": Rect2(239,296,213,187), "skillet": Rect2(496,288,233,173),
	"plate": Rect2(804,303,181,157), "scrap": Rect2(899,471,93,79),
	"serve": Rect2(746,91,249,134), "butter": Rect2(43,275,91,79),
	"cheese": Rect2(124,342,90,79), "lid": Rect2(38,408,91,79),
	"spatula": Rect2(565,469,112,91), "pause":Rect2(718,14,76,38),
	"old":Rect2(800,14,70,38), "job":Rect2(876,14,69,38), "close":Rect2(951,14,73,38)
}
const TALL := {
	"board": Rect2(24,425,253,165), "skillet": Rect2(309,405,259,179),
	"plate": Rect2(310,622,227,151), "scrap": Rect2(43,666,120,91),
	"serve": Rect2(339,113,243,116), "butter": Rect2(51,275,95,81),
	"cheese": Rect2(167,275,96,81), "lid": Rect2(281,275,96,81),
	"spatula": Rect2(449,276,102,83), "pause":Rect2(20,63,113,37),
	"old":Rect2(149,63,133,37), "job":Rect2(298,63,133,37), "close":Rect2(447,63,133,37)
}
var model := RECIPE.new()
var paused := false
var _portrait := false
var _base := Vector2(1040,640)
var _factor := 1.0
var _origin := Vector2.ZERO
var _pointer := Vector2.ZERO
var _held := ""
var _header := ""
var _touch := -1
var _mouse := false
var _stick := Vector2.ZERO
var _pad := -1
var _pad_pointer := false
var _pad_down := {}
var _flip_anim := 0.0
var _serve_flash := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_portrait = size.x < size.y * 1.05
	_base = Vector2(600,860) if _portrait else Vector2(1040,640)
	_factor = maxf(.1,minf((size.x-16.0)/_base.x,(size.y-12.0)/_base.y))
	_origin = (size-_base*_factor)*.5
	_pointer = slot("butter").get_center()
	_cancel_drag()
	queue_redraw()

func slot(id: String) -> Rect2:
	var rects := TALL if _portrait else WIDE
	if id == "sandwich":
		return rects.board.grow(-34) if model.stage == RECIPE.RAW else _in_pan()
	if id == "plated": return rects.plate.grow(-7)
	return rects.get(id,Rect2())

func point_for(id: String) -> Vector2:
	return get_global_transform_with_canvas()*(_origin+slot(id).get_center()*_factor)

func _in_pan() -> Rect2:
	var pan: Rect2 = (TALL if _portrait else WIDE).skillet
	return Rect2(pan.position+pan.size*Vector2(.12,.18),pan.size*Vector2(.54,.62))

func _pane(center: Vector2, extent: Vector2) -> Rect2:
	return Rect2(center-extent*.5,extent)

func _box(r: Rect2, fill: Color, radius := 10, border := Color.TRANSPARENT, width := 2) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_border_width_all(width if border.a>0.0 else 0)
	style.border_color = border
	draw_style_box(style,r)

func _label(message: String, p: Vector2, px := 19, color := CREAM, align_width := -1.0) -> void:
	draw_string(ThemeDB.fallback_font,p,message,HORIZONTAL_ALIGNMENT_CENTER if align_width>0.0 else HORIZONTAL_ALIGNMENT_LEFT,align_width,px,color)

func _asset(name_: String, r: Rect2, tint := Color.WHITE) -> void:
	draw_texture_rect(ART[name_],r,false,tint)

func _bar(r: Rect2, p: float, color: Color) -> void:
	_box(r,Color("#172b29"),4)
	var n := clampf(p,0.0,1.0)
	if n > 0.01: _box(Rect2(r.position,Vector2(r.size.x*n,r.size.y)),color,4)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0f221fdb"))
	draw_set_transform(_origin,0,Vector2.ONE*_factor)
	_box(Rect2(Vector2.ZERO,_base),DEEP,19)
	var top := 104.0 if _portrait else 62.0
	_box(Rect2(12,top,_base.x-24,_base.y-top-57),Color("#789782"),11)
	_tiles(top+8,240)
	_counter()
	_header_art()
	_order()
	_stations()
	_footer()
	if not _held.is_empty():
		for id in DROPS:
			if id == _drop_target(_pointer):
				_box(slot(id),Color("#fff3c125"),14,GOLD,3)
				break
		_drag_image()
	if _pad_pointer:
		draw_arc(_pointer,12,0,TAU,24,CREAM,2.5,true)
		draw_circle(_pointer,3,GOLD,true,-1,true)
	if paused or model.finished:
		_draw_pause()

func _tiles(from: float, to: float) -> void:
	var tile := 35.0
	for y in range(int(from),int(to),35):
		for x in range(20,int(_base.x)-40,35):
			var fill := Color("#83ad96") if (x/35+y/35)%2 else Color("#89b49b")
			draw_rect(Rect2(x,y,tile-2,tile-2),fill)

func _counter() -> void:
	var top := 246.0 if not _portrait else 242.0
	var bottom := 579.0 if not _portrait else 800.0
	_box(Rect2(12,top+10,_base.x-24,bottom-top),Color("#614932"),12)
	_box(Rect2(12,top,_base.x-24,bottom-top-8),Color("#c4905e"),12,Color("#e8b783"),3)
	var span := _base.x-60
	for y in range(int(top)+22,int(bottom)-12,28):
		draw_line(Vector2(22,y),Vector2(_base.x-22,y+1),Color("#81583b55"),1.4,true)
		draw_arc(Vector2(40+float((y*17)%int(span)),y-6),13,.1,PI-.1,17,Color("#82583945"),1,true)

func _header_art() -> void:
	_label("SUNNY CAFE",Vector2(26,39),27)
	_label("GRILLED CHEESE STATION",Vector2(232,36),15,MINT)
	for id in BUTTONS:
		var over := slot(id).has_point(_pointer)
		var title: String = {"pause":"Resume" if paused else "Pause","old":"Timing","job":"Job","close":"Close"}[id]
		_box(slot(id),Color("#3f7060") if over else Color("#2e5047"),8,CREAM if _header==id else Color.TRANSPARENT)
		_label(title,slot(id).position+Vector2(0,25),15,CREAM,slot(id).size.x)

func _order() -> void:
	var r := slot("serve")
	_box(r.grow(5),Color("#574734"),14)
	_box(r,Color("#293e39"),12,Color("#aabb91"),3)
	if not model.finished: _asset("customer",Rect2(r.position+Vector2(7,9),Vector2(106,r.size.y-16)))
	var label_x := r.position.x+104
	_label("PICKUP WINDOW",Vector2(label_x,r.position.y+26),13,MINT)
	_label("Grilled cheese",Vector2(label_x,r.position.y+54),19)
	_label("Order %d of %d" % [mini(model.served+model.missed+1,RECIPE.SHIFT_ORDERS),RECIPE.SHIFT_ORDERS],Vector2(label_x,r.position.y+77),14,SOFT)
	if not model.finished:
		_bar(Rect2(label_x,r.end.y-25,r.size.x-119,7),model.patience(),GOLD if model.patience()>.28 else Color("#f18b69"))
	_box(Rect2(r.position.x-4,r.end.y-8,r.size.x+8,13),Color("#866241"),5)
	if _serve_flash>0.0:
		_box(r.grow(2),Color("#b9ffb125"),14,MINT)
	var left := Vector2(31,top_label_y())
	_label("LUNCH COUNTER",left,22,DEEP)
	_label("%d served  /  %d missed" % [model.served,model.missed],left+Vector2(0,29),18,DEEP)
	var jars := 3 if not _portrait else 2
	for i in jars:
		var jar := Vector2(38+i*53,left.y+45)
		_box(Rect2(jar,Vector2(38,40)),Color("#d4ddc0"),6,Color("#527361"))
		_box(Rect2(jar+Vector2(4,10),Vector2(30,24)),[Color("#e0bc78"),Color("#d58d61"),Color("#6f9f71")][i],4)
		_box(Rect2(jar+Vector2(-2,0),Vector2(42,8)),Color("#47675b"),3)

func top_label_y() -> float:
	return 148.0 if _portrait else 128.0

func _stations() -> void:
	for id in ["butter","cheese","lid","spatula"]:
		var r := slot(id)
		var label_: String = {"butter":"Butter","cheese":"Cheese","lid":"Top slice","spatula":"Spatula"}[id]
		_box(r.grow(2),Color("#845b4077"),11,Color("#e9b78077"))
		if _held != id: _asset("bread" if id=="lid" else id,r)
		_label(label_,r.position+Vector2(0,r.size.y+17),15,DEEP,r.size.x)
	var board := slot("board")
	_box(board.grow(3),Color("#79523888"),17)
	_box(board,Color("#e7ba84"),16,Color("#ab764c"),4)
	_box(board.grow(-9),Color("#eac08c"),13,Color("#c68d5d"),2)
	draw_circle(board.position+Vector2(18,18),5,Color("#9d6f46"),true,-1,true)
	var prep_food := _pane(board.get_center(),Vector2(116,104))
	if model.stage == RECIPE.PREP:
		_asset("bread",prep_food)
		if model.buttered:
			_box(Rect2(prep_food.get_center()+Vector2(-26,-12),Vector2(55,38)),Color("#ffe984ac"),7)
		if model.cheese:
			_asset("cheese",prep_food.grow(-23))
	elif model.stage == RECIPE.RAW and _held!="sandwich":
		_asset("raw",prep_food)
	_label("PREP BOARD",board.position+Vector2(0,board.size.y+23),16,DEEP,board.size.x)
	var skillet := slot("skillet")
	_box(skillet.grow(2),Color("#242e30"),16,Color("#819089"),4)
	draw_circle(skillet.position+skillet.size*Vector2(.4,.52),skillet.size.y*.37,Color("#b77955") if model.stage in [RECIPE.SIDE_ONE,RECIPE.SIDE_TWO] else Color("#525e5b"),false,5,true)
	_asset("skillet",skillet.grow(-5))
	if model.stage in [RECIPE.SIDE_ONE,RECIPE.SIDE_TWO,RECIPE.BURNT] and _held!="sandwich":
		var pan := _in_pan()
		if _flip_anim>0.0:
			pan.position.y -= sin((1.0-_flip_anim/.4)*PI)*29.0
			var vertical := pan.size.y*lerpf(1.0,.24,sin((1.0-_flip_anim/.4)*PI))
			pan.position.y += (pan.size.y-vertical)*.5
			pan.size.y = vertical
		_asset("toast" if model.stage!=RECIPE.SIDE_ONE or model.golden() else "raw",pan,Color("#4d3c37") if model.stage==RECIPE.BURNT else Color.WHITE)
		if model.stage != RECIPE.BURNT:
			for j in 3:
				var breath := fposmod(model.time*.58+j*.31,1.0)
				var start := pan.position+Vector2(35+j*17,33-breath*46)
				draw_arc(start,6+breath*3.4,-1.7,1.0,12,Color(1,.93,.78,(1-breath)*.59),2,true)
		var width := minf(121,skillet.size.x-20)
		_bar(Rect2(skillet.position+Vector2(13,skillet.size.y-15),Vector2(width,7)),model.elapsed()/model.cook_duration() if not model.golden() else (1.0-(model.elapsed()-model.cook_duration())/RECIPE.BURN_WINDOW),MINT if model.golden() else GOLD)
	_label("SKILLET",skillet.position+Vector2(0,skillet.size.y+24),16,DEEP,skillet.size.x)
	var plate := slot("plate")
	_box(plate,Color("#658e799c"),18,Color("#96bc9e"))
	if _held!="plated":
		_asset("plate",plate.grow(-12))
		if model.stage == RECIPE.PLATED: _asset("toast",plate.grow(-35))
	_label("PLATE",plate.position+Vector2(0,plate.size.y+23),16,DEEP,plate.size.x)
	var scrap := slot("scrap")
	_asset("scrap",scrap)
	_label("SCRAPS",scrap.position+Vector2(0,scrap.size.y+13),14,DEEP,scrap.size.x)
	if not model.finished and not paused:
		var e := model.expected()
		var ready := model.stage not in [RECIPE.SIDE_ONE,RECIPE.SIDE_TWO] or model.golden()
		var id := e[0] if _held.is_empty() else e[1]
		if _held==e[0] or (_held.is_empty() and ready):
			_box(slot(id).grow(3),Color.TRANSPARENT,12,Color("#ffeb9a"),3)

func _footer() -> void:
	var y := _base.y-39
	var line := model.notice if not model.notice.is_empty() else model.hint()
	_label(line,Vector2(21,y),17,CREAM)
	_label("Drag and drop  |  Controller: stick + hold A  |  B / Esc: pause",Vector2(21,y+24),14,MINT)

func _draw_pause() -> void:
	_box(Rect2(12,109 if _portrait else 64,_base.x-24,_base.y-(116 if _portrait else 71)),Color("#132b27c9"),13)
	_label("Shift complete" if model.finished else "Shift paused",Vector2(0,_base.y*.47),36,CREAM,_base.x)
	_label(model.hint() if model.finished else "Use Resume to get back to the stove.",Vector2(0,_base.y*.53),18,MINT,_base.x)
	if model.finished:
		_box(repeat_rect(),Color("#3f7060"),12,GOLD)
		_label("Cook again",repeat_rect().position+Vector2(0,30),20,CREAM,repeat_rect().size.x)

func repeat_rect() -> Rect2:
	return _pane(Vector2(_base.x*.5,_base.y*.61),Vector2(170,48))

func _drag_image() -> void:
	var extent := Vector2(107,96)
	var source := _held
	var name_: String = {"lid":"bread","plated":"plate","sandwich":"raw" if model.stage==RECIPE.RAW else "toast"}.get(source,source)
	_asset(name_,_pane(_pointer,extent),Color("#715048") if model.stage==RECIPE.BURNT and source=="sandwich" else Color.WHITE)
	if source=="plated": _asset("toast",_pane(_pointer,extent*.69))

func _move_pointer(point: Vector2) -> void:
	_pointer = (get_global_transform_with_canvas().affine_inverse()*point-_origin)/_factor
	queue_redraw()

func _control_at() -> String:
	if model.finished and repeat_rect().has_point(_pointer): return "again"
	for item in BUTTONS:
		if slot(item).has_point(_pointer): return item
	return ""

func _available(id: String) -> bool:
	match id:
		"butter": return model.stage == RECIPE.PREP and not model.buttered
		"cheese": return model.stage == RECIPE.PREP and not model.cheese
		"lid": return model.stage == RECIPE.PREP
		"spatula": return model.stage == RECIPE.SIDE_ONE
		"sandwich": return model.stage in [RECIPE.RAW,RECIPE.SIDE_TWO,RECIPE.BURNT]
		"plated": return model.stage == RECIPE.PLATED
	return false

func _begin_drag() -> void:
	_header = _control_at()
	if not _header.is_empty() or paused or model.finished: return
	for id in DRAGS:
		if _available(id) and slot(id).has_point(_pointer):
			_held = id
			model.notice = ""
			return

func _drop_target(at: Vector2) -> String:
	for id in DROPS:
		if slot(id).has_point(at): return id
	return ""

func _end_drag() -> void:
	if not _header.is_empty() and _control_at()==_header:
		match _header:
			"pause": _toggle_pause()
			"again": model.reset()
			"close": leave_requested.emit()
			"old": timing_requested.emit()
			"job": regular_job_requested.emit()
	elif not _held.is_empty() and not paused:
		var target := _drop_target(_pointer)
		if model.drop(_held,target):
			if _held=="spatula": _flip_anim = .4
			if _held=="plated": _serve_flash = 1.2
	_cancel_drag()
	queue_redraw()

func _cancel_drag() -> void:
	_held = ""
	_header = ""
	_mouse = false
	_touch = -1

func _toggle_pause() -> void:
	if not model.finished: paused = not paused
	_cancel_drag()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		paused = true
		_stick = Vector2.ZERO
		_cancel_drag()
		queue_redraw()

func _process(delta: float) -> void:
	if not paused: model.tick(delta)
	_flip_anim = maxf(0.0,_flip_anim-delta)
	_serve_flash = maxf(0.0,_serve_flash-delta)
	if _pad_pointer and _stick.length()>0.19:
		_pointer = (_pointer+_stick.limit_length()*670.0*delta).clamp(Vector2.ZERO,_base)
	queue_redraw()

func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed and _touch<0 and not _mouse:
			_touch = event.index
			_pad_pointer = false
			_move_pointer(event.position)
			_begin_drag()
		elif event.index==_touch and not event.pressed:
			_move_pointer(event.position)
			if event.canceled: _cancel_drag()
			else: _end_drag()
		return true
	if event is InputEventScreenDrag:
		if event.index==_touch: _move_pointer(event.position)
		return true
	if event is InputEventMouse:
		if event.device == -1 or _touch>=0: return true
		_pad_pointer = false
		_move_pointer(event.position)
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse = true
				_begin_drag()
			elif _mouse:
				_end_drag()
		return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if _pad<0: _pad = event.device
		if _pad==event.device:
			if absf(event.axis_value)>.19: _pad_pointer = true
			if event.axis==JOY_AXIS_LEFT_X: _stick.x = event.axis_value
			else: _stick.y = event.axis_value
		return true
	if event is InputEventJoypadButton:
		if _pad<0: _pad = event.device
		if _pad!=event.device: return true
		var button: int = event.button_index
		var down: bool = event.pressed
		var was: bool = _pad_down.get(button,false)
		_pad_down[button] = down
		if button==JOY_BUTTON_A and down!=was:
			_pad_pointer = true
			if down: _begin_drag()
			else: _end_drag()
		elif button==JOY_BUTTON_B and down and not was: _toggle_pause()
		return true
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		if paused or model.finished: leave_requested.emit()
		else: _toggle_pause()
		return true
	return false

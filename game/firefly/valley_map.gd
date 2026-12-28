extends Control
## A field guide drawn directly from the trails and river used for the terrain.
## The compass selection is a temporary direction, never player progress.
const L := preload("res://game/firefly/valley_layout.gd")
const CREAM := Color("fff1c8")
const MINT := Color("7af9cb")
const GOLD := Color("ffcf69")
const INK := Color("142339")
const POINTS := [
	["Town",0,64,0,19],["Bug Net",-10,47,-42,14],["Firefly Meadow",17,45,58,10],
	["Lantern Ring",-49,32,0,19],["Ember Camp",-19,13,-36,16],
	["Crystal Falls",-50,-16,-3,-18],["Mill",4,4,23,15],["Wildwater",50,12,7,18],["Sanctuary",50,30,0,18],
	["Pink Willow",-6,-41,-38,-18],["Treehouse",38,-26,8,18],
	["Sunrise Ridge",57,-43,-19,-18],["Ford",24,0,0,-16]]
const SIZE := Vector2(760,540)
var host: Node
var launch := Button.new()
var selected := -1
var heading := Vector2.UP
var _targets: Array[Rect2]=[]
var _map_scale := 1.
var _origin := Vector2.ZERO

func setup(world: Node, hud: CanvasLayer) -> void:
	host=world
	launch.text="Trail map"
	launch.focus_mode=FOCUS_NONE
	launch.custom_minimum_size=Vector2(108,46)
	launch.size=launch.custom_minimum_size
	preload("res://game/firefly/camping.gd")._button(launch)
	launch.pressed.connect(toggle)
	hud.add_child(launch)
	hud.add_child(self)
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	resized.connect(queue_redraw)

func fit(s: float) -> void:
	launch.position=Vector2(129,134)*s
	launch.scale=Vector2.ONE*s

func toggle() -> void:
	if not visible and (host.town_host._world_input_blocked() or host.camp.pose()!=""): return
	visible=not visible
	host.set_zone_modal(visible)
	if visible: queue_redraw()

func handle(event: InputEvent) -> bool:
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	if key==KEY_T or (visible and key==KEY_ESCAPE):
		toggle()
		return true
	if not visible: return false
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B:
		toggle()
		return true
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		var point: Vector2=(event.position-_origin)/_map_scale
		for i in _targets.size():
			if _targets[i].grow(4.).has_point(point) or point.distance_to(_point(POINTS[i]))<13:
				selected=-1 if selected==i else i
				break
		toggle()
		return true
	return event is InputEventKey or event is InputEventJoypadButton

func guide() -> void:
	launch.visible=not host.town_host._world_input_blocked() and host.camp.pose()==""
	if selected<0: return
	var place: Array=POINTS[selected]
	var offset: Vector3=Vector3(place[1],0,place[2])-host.local_walker()
	offset.y=0
	if offset.length()<3.4 and selected!=0:
		host.badge.say(place[0],2.)
		selected=-1
		return
	var d := offset.rotated(Vector3.UP,-host.look_yaw)
	if selected==0 and host.local_walker().z>60: d=Vector3.BACK.rotated(Vector3.UP,-host.look_yaw)
	heading=Vector2(d.x,d.z).normalized()

func _point(info: Array) -> Vector2:
	return _pos(Vector2(info[1],info[2]))

func _pos(p: Vector2) -> Vector2:
	return Vector2(380,249)+Vector2(p.x*4.83,p.y*3.19)

func _text(p: Vector2, text: String, pixels: int, color: Color) -> void:
	var font:=ThemeDB.fallback_font
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	draw_string(font,p+Vector2(-width*.5,pixels*.34),text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("071122be"))
	_map_scale=minf(size.x/(SIZE.x+20),size.y/(SIZE.y+20))
	_origin=(size-SIZE*_map_scale)*.5
	draw_set_transform(_origin,0,Vector2.ONE*_map_scale)
	var card:=StyleBoxFlat.new()
	card.bg_color=Color("193b43")
	card.border_color=Color("599789")
	card.set_corner_radius_all(23)
	card.set_border_width_all(2)
	draw_style_box(card,Rect2(Vector2.ZERO,SIZE))
	_text(Vector2(380,31),"F I R E F L Y    W O O D S",22,GOLD)
	_text(Vector2(709,31),"Close",16,CREAM)
	_text(Vector2(52,31),"N",17,MINT)
	for i in 154:
		var p:=Vector2(38+fmod(91.371*i,681),72+fmod(25.73*i,395))
		var s:=6.+fmod(i*2.89,7.)
		draw_colored_polygon([p+Vector2(-s,s),p+Vector2(0,-s*1.65),p+Vector2(s,s)],Color("20534e"))
	for line in L.PATHS+L.SANCTUARY:
		var route:=PackedVector2Array()
		for pair in line: route.append(_pos(Vector2(pair[0],pair[1])))
		draw_polyline(route,Color("c39972"),3.2,true)
	var river:=PackedVector2Array()
	for x in range(-54,73): river.append(_pos(Vector2(x,L.channel(x))))
	draw_polyline(river,Color("4199b1"),17,true)
	draw_polyline(river,Color("8fdce4"),6,true)
	for i in range(-2,3):
		draw_line(_pos(Vector2(-5,i*2)),_pos(Vector2(-1,i*2)),CREAM,4)
	_targets.clear()
	for i in POINTS.size():
		var info: Array=POINTS[i]
		var p:=_point(info)
		var label:=p+Vector2(info[3],info[4])
		var w:=ThemeDB.fallback_font.get_string_size(info[0],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+16.
		var box:=Rect2(label-Vector2(w*.5,13),Vector2(w,26))
		_targets.append(box)
		draw_circle(p,6,INK)
		draw_circle(p,4,GOLD)
		draw_rect(box,Color("124f50") if selected==i else INK)
		_text(label,info[0],17,MINT if selected==i else CREAM)
	var at: Vector3=host.local_walker()
	var dot:=_pos(Vector2(at.x,minf(64,at.z)))
	var dir:=Vector2.UP.rotated(-host.look_yaw)
	draw_circle(dot,12,INK)
	draw_circle(dot,8,MINT)
	draw_colored_polygon([dot+dir*21,dot+dir*7+dir.orthogonal()*6,dot+dir*7-dir.orthogonal()*6],MINT)
	_text(Vector2(380,510),"Mint dot = you      /      Tap a name to set or clear your compass",17,MINT)

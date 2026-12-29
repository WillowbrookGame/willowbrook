extends RefCounted

const INK := Color("#072b43")
const GLASS := Color("#082e48e8")
const GOLD := Color("#ffda65")
const FOAM := Color("#bafbf4")

static func box(fill: Color, radius: int, edge := Color.TRANSPARENT, border := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(border)
	return style

# Some Android fallback fonts lack arrow glyphs. Draw the depth cue at the
# same scale as the tag, independently of the bearing pointer outside it.
static func bearing(canvas: Control,rect: Rect2,text: String,tint: Color,font_size: int,depth:=0.,threshold:=1.5) -> void:
	var font:=ThemeDB.fallback_font
	var center:=rect.get_center()
	var width:=rect.size.x
	if absf(depth)>threshold:
		var span:=minf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x,width-22.)
		var at:=center-Vector2((span+13.)*.5,0)
		var tip:=Vector2.UP*signf(depth)
		canvas.draw_line(at-tip*6.,at+tip*5.,tint,2.,true)
		canvas.draw_polyline(PackedVector2Array([at+Vector2.LEFT*4.,at+tip*5.,at+Vector2.RIGHT*4.]),tint,2.,true)
		center.x+=7.
		width-=18.
	canvas.draw_string(font,center+Vector2(-width*.5,font_size*.36),text,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,tint)

static func button(b: Button, s: float, primary := false) -> void:
	var radius := roundi(15*s)
	var border := maxi(1, roundi(1.3*s))
	b.add_theme_stylebox_override("normal", box(GOLD if primary else GLASS, radius, Color("#fff2a3") if primary else Color("#78dbde99"), border))
	b.add_theme_stylebox_override("hover", box(Color("#ffed9a") if primary else Color("#125879"), radius, FOAM, border))
	b.add_theme_stylebox_override("pressed", box(Color("#ffbb49") if primary else Color("#067785"), radius, FOAM, border))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, radius, Color.WHITE, border*2))
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(key, INK if primary else Color.WHITE)
	b.add_theme_font_size_override("font_size", roundi(16*s))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func install_view(stage: SubViewportContainer,tank: Node3D) -> void:
	stage.stretch=true
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	stage.add_child(view)
	view.add_child(tank)
	var cam := Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.size=4.31
	cam.position=Vector3(0,1.4,5)
	cam.rotation_degrees.x=-2.2
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("#dcf5ff")
	cam.environment.ambient_light_energy=.92
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-27,0)
	sun.light_energy=.85
	view.add_child(sun)

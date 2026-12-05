extends RefCounted
## Soft heads-up and one-shot, opaque midpoint for returning from the course edge.
const WARNING_RANGE := 30.0
# Keep the warning at the original course edge and give pilots extra turning room beyond it.
const TURNAROUND_BUFFER := 60.0
const WARNING_RED := Color("#ff4a55")
const WARNING_LOW := Color("#bc2037")
const WARNING_PULSE_MS := 1250.0
const FADE_IN := 0.78
const FADE_OUT := 0.55
var label: Label
var direction: Label
var _warning_start := 0
var curtain: ColorRect
var material: ShaderMaterial
var elapsed := 0.0
var active := false
var crossed := false

func setup(host: Node3D) -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 9
	host.add_child(overlay)
	label = Label.new()
	label.name = "TurnBackWarning"
	label.text = "TURN BACK!"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", WARNING_RED)
	label.add_theme_color_override("font_outline_color", Color("#2a0e14"))
	label.add_theme_constant_override("outline_size", 12)
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.55
	label.add_theme_font_override("font", font)
	overlay.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	direction = Label.new()
	direction.name = "TurnDirection"
	direction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	direction.mouse_filter = Control.MOUSE_FILTER_IGNORE
	direction.add_theme_color_override("font_color", Color("#fff1ec"))
	direction.add_theme_color_override("font_outline_color", Color("#2a0e14"))
	direction.add_theme_constant_override("outline_size", 7)
	label.add_child(direction)
	direction.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.resized.connect(_fit_warning)
	_fit_warning()
	label.hide()
	curtain = ColorRect.new()
	curtain.name = "SkyhillCloudReturn"
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float cover : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 p = UV;
	float tuft = (sin(p.x * 16.0 + p.y * 14.0) + sin(p.x * 27.0 - p.y * 11.0)) * 0.08;
	float shape = 0.55 + 0.22 * sin(p.y * 9.0 + p.x * 3.0) + tuft;
	float cloud = smoothstep(shape - 0.17, shape + 0.18, cover);
	float alpha = mix(cloud * min(1.0, cover * 4.0), 1.0, smoothstep(0.85, 1.0, cover));
	vec3 color = mix(vec3(0.77, 0.90, 0.93), vec3(0.99, 0.99, 0.96), clamp(shape + cover * 0.55, 0.0, 1.0));
	COLOR = vec4(color, alpha);
}
"""
	material = ShaderMaterial.new()
	material.shader = shader
	curtain.material = material
	curtain.hide()

func _fit_warning() -> void:
	var size_now := label.get_viewport_rect().size
	var headline := clampi(roundi(minf(size_now.x * .155, size_now.y * .16)), 36, 90)
	label.add_theme_font_size_override("font_size", headline)
	direction.add_theme_font_size_override("font_size", clampi(roundi(headline * .36), 18, 30))
	direction.offset_top = size_now.y * .5 + headline * .68
	direction.offset_bottom = direction.offset_top + headline * .50

func warn(remaining: float, toward_course: Vector3, forward: Vector3) -> void:
	var was_visible := label.visible
	label.visible = not active and remaining <= WARNING_RANGE and forward.dot(toward_course) < 0.25
	if not label.visible:
		return
	var now := Time.get_ticks_msec()
	if not was_visible:
		_warning_start = now
	# Pulse only the lettering. It stays red and readable throughout the cycle.
	var phase := .5 + .5 * cos(TAU * float(now - _warning_start) / WARNING_PULSE_MS)
	label.add_theme_color_override("font_color", WARNING_LOW.lerp(WARNING_RED, phase))
	direction.text = "<- TURN LEFT" if toward_course.dot(forward.cross(Vector3.UP)) < 0.0 else "TURN RIGHT ->"

func start() -> void:
	if active:
		return
	elapsed = 0.0
	crossed = false
	active = true
	label.hide()
	material.set_shader_parameter("cover", 0.0)
	curtain.show()

func tick(delta: float) -> bool:
	elapsed += delta
	var cover := smoothstep(0.0, FADE_IN, elapsed)
	if crossed:
		cover = 1.0 - smoothstep(FADE_IN, FADE_IN + FADE_OUT, elapsed)
	material.set_shader_parameter("cover", cover)
	if not crossed and elapsed >= FADE_IN:
		crossed = true
		return true
	if elapsed >= FADE_IN + FADE_OUT:
		active = false
		curtain.hide()
	return false

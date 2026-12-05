extends RefCounted
## Soft heads-up and one-shot, opaque midpoint for returning from the course edge.
const WARNING_RANGE := 30.0
const FADE_IN := 0.78
const FADE_OUT := 0.55
var label: Label
var curtain: ColorRect
var material: ShaderMaterial
var elapsed := 0.0
var active := false
var crossed := false

func setup(top: Control, host: Node3D) -> void:
	label = Label.new()
	label.name = "TurnBackWarning"
	label.add_theme_color_override("font_color", Color("#ffe9a6"))
	label.add_theme_color_override("font_outline_color", Color("#12313b"))
	label.add_theme_constant_override("outline_size", 6)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(label)
	label.hide()
	var overlay := CanvasLayer.new()
	overlay.layer = 9
	host.add_child(overlay)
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

func warn(remaining: float, toward_course: Vector3, forward: Vector3, course := "Skyhill") -> void:
	label.visible = remaining <= WARNING_RANGE and forward.dot(toward_course) < 0.25
	if label.visible:
		var arrow := " <-" if toward_course.dot(forward.cross(Vector3.UP)) < 0.0 else " ->"
		label.text = "Turn back toward %s." % course + arrow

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

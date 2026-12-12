extends Control
## One waterline covers the scene change and disperses over the new view.
const WATER := Color("#087e9e")
var amount := 0.0:
	set(value):
		amount = value
		visible = value > 0.0
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = amount > 0.0

func surface() -> void:
	amount = 1.0
	var tween := create_tween()
	tween.tween_method(func(x: float): amount = x, 1.0, 0.0, .56).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(queue_free)

func _draw() -> void:
	var waterline := size.y * (1.12 - 1.24 * amount)
	draw_rect(Rect2(0, waterline, size.x, size.y * 1.2), WATER)
	var unit := size.x / 24.0
	for i in 25:
		var pos := Vector2(unit*i, waterline)
		draw_circle(pos, unit * (.81 + .21*sin(i*2.0 + amount*5.0)), WATER)
		var rad := unit * (.09 + .075*sin(i*3.9))
		pos.y += size.y * (.12 + fposmod(i*.387 - amount*.37, .74))
		draw_circle(pos,rad,Color("#9cffff88"),false,maxf(1.0,rad*.15),true)
		draw_circle(pos + Vector2(-.25,-.38)*rad,rad*.21,Color("#ffffffbb"))

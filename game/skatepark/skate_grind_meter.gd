extends Control
## A compact, read-only meter shared by desktop and touch skate HUDs.
var _balance := 0.0

func show_balance(value: float) -> void:
	_balance = clampf(value, -1.0, 1.0)
	show()
	queue_redraw()

func _draw() -> void:
	var bar := Rect2(Vector2(4, 7), Vector2(size.x - 8, 14))
	draw_rect(bar.grow(3.0), Color("#172633"))
	draw_rect(bar, Color("#ba5750"))
	var safe := Rect2(bar.position + Vector2(bar.size.x * 0.19, 0), Vector2(bar.size.x * 0.62, bar.size.y))
	draw_rect(safe, Color("#8cbd80"))
	var center := bar.get_center()
	draw_line(center - Vector2(0, 7), center + Vector2(0, 7), Color("#e8f5dc"), 2.0)
	var marker := Vector2(lerpf(bar.position.x, bar.end.x, (_balance + 1.0) * 0.5), center.y)
	draw_circle(marker, 7.0, Color("#172633"))
	draw_circle(marker, 4.5, Color("#fff7db"))

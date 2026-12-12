extends "res://game/skatepark/skatepark_preview.gd"
## Offline art review with quick stops and a free starter board.
const STOPS := {
	KEY_1: Vector3.ZERO,
	KEY_2: Vector3(-19,.13,10),
	KEY_3: Vector3(-.2,.13,10.3),
	KEY_4: Vector3(19,.13,-8),
	KEY_5: Vector3(46.6,.13,15.3),
	KEY_6: Vector3(-50,.13,4.4),
}

func _ready() -> void:
	super._ready()
	if visit == null:
		VISIT.place_riley($SkateParkLayout/Arrival/GateNPC)

func _unhandled_input(event: InputEvent) -> void:
	if visit == null and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1:
			$PreviewHUD.visible = not $PreviewHUD.visible
			return
		if STOPS.has(event.physical_keycode):
			_reset_preview()
			if event.physical_keycode != KEY_1:
				player.position = STOPS[event.physical_keycode]
			return
	super._unhandled_input(event)

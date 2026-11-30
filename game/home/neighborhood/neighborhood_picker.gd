extends CenterContainer

const NAMES := preload("res://game/home/neighborhood/neighborhood_names.gd")
signal completed(block: int)
var _options: OptionButton

func setup(count: int, preferred: int, heading: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var card := PanelContainer.new()
	add_child(card)
	var margin := MarginContainer.new()
	for side in ["top","right","bottom","left"]:
		margin.add_theme_constant_override("margin_"+side,16)
	card.add_child(margin)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = clampf(get_viewport_rect().size.x-64.0,190.0,280.0)
	list.add_theme_constant_override("separation",8)
	margin.add_child(list)
	var title := Label.new()
	title.text = heading
	list.add_child(title)
	_options = OptionButton.new()
	_options.custom_minimum_size.y = 44
	for i in range(count):
		_options.add_item(NAMES.name_for(i)+(" (Home)" if i==preferred else ""),i)
	_options.select(clampi(preferred,0,count-1))
	list.add_child(_options)
	for action in ["Go","Cancel"]:
		var button := Button.new()
		button.text = action
		button.custom_minimum_size.y = 44
		list.add_child(button)
		if action=="Go":
			button.pressed.connect(confirm)
		else:
			button.pressed.connect(cancel)

func cycle(step: int) -> void:
	_options.select(posmod(_options.selected+step,_options.item_count))

func confirm() -> void:
	completed.emit(_options.get_selected_id())

func cancel() -> void:
	completed.emit(-1)

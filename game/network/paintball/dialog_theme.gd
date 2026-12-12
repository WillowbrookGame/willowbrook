extends RefCounted
## Older dialogs and newly created panels share the project theme.
## Callers that set their own margins keep the original flush paintball frame.
const MENUS := preload("res://game/menu_style.tres")

static func create() -> Theme:
	var theme_ := MENUS.duplicate() as Theme
	theme_.set_stylebox("panel", "PanelContainer", MENUS.get_stylebox("panel", "MenuFrame"))
	return theme_

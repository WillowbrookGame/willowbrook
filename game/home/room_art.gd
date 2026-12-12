extends "res://game/interiors/room_art.gd"

const LAYOUTS := {
	"starter": preload("res://game/home/layout_starter.tscn"),
	"cottage": preload("res://game/home/layout_cottage.tscn"),
	"family": preload("res://game/home/layout_family.tscn"),
}

func build(_id: String, profile: Dictionary) -> void:
	var variant := String(profile.get("home", {}).get("variant", "starter"))
	var layout: PackedScene = LAYOUTS.get(variant, LAYOUTS.starter)
	var shell := layout.instantiate() as Node3D
	shell.name = "Layout"
	add_child(shell)
	for i in 3:
		var room := shell.get_node_or_null("Room%d" % (i+1)) as Node3D
		if room: preload("res://game/home/cottage_trim.gd").new().build(room,i)
	decor = Node3D.new()
	decor.name = "Furniture"
	add_child(decor)
	redraw_decor(profile)

extends SceneTree
## Extract the actual Wildwater height rows. No save or active game is needed.
func _initialize() -> void:
	var rows := []
	for j in 5:
		var basin := load("res://game/firefly/river_valley/basin%d.res"%j) as HeightMapShape3D
		assert(basin.map_width==145 and basin.map_depth==25)
		rows.append(Array(basin.map_data))
	var file := FileAccess.open(OS.get_cmdline_user_args()[0]+"/valley.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(rows))
	file.close()
	quit()

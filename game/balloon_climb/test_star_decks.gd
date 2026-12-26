extends SceneTree
## Bake the server's pickup bounds directly from the generated platforms.
## Use -- --write after changing the course. A normal run checks for drift.
const Course := preload("res://game/balloon_climb/course.gd")
const PATH := "res://game/balloon_climb/star_decks.json"

func _initialize() -> void:
	if Course.STEPS.size()==Course.INTRO.size(): Course.Routes.append(Course.STEPS,Course.FLAGS)
	var lines := PackedStringArray()
	for i in Course.STEPS.size():
		var deck: Array = Course.STEPS[i]
		if deck[6]:
			lines.append('  "%d": [%.4f, %.4f, %.4f, %.4f, %.4f]'%[i,deck[0],deck[1],-deck[2],deck[3]/2.0+.32,deck[4]/2.0+.32])
	var data := "{\n"+",\n".join(lines)+"\n}\n"
	if "--write" in OS.get_cmdline_user_args():
		var out := FileAccess.open(PATH,FileAccess.WRITE)
		out.store_string(data)
		out.close()
	if lines.size()!=Course.PIN_COUNT or FileAccess.get_file_as_string(PATH).replace("\r","")!=data:
		push_error("Refresh star_decks.json with -- --write")
		quit(1)
		return
	print("PASS ",lines.size()," Star pickup bounds")
	quit()

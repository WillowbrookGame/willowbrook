extends SceneTree
## Single-threaded Web builds can decode one band per frame. Keep a guard
## strip so the encoder sees neighboring pixels on both sides of each join.
const WIDTH := 2048
const HEIGHT := 1024
const BAND := 128
const GUARD := 16

func _initialize() -> void:
	for n in 15:
		var img := Image.load_from_file("res://art/balloon_climb/skies/horizon_%02d.webp"%n)
		if not img or img.get_size()!=Vector2i(WIDTH,HEIGHT):
			quit(1)
			return
		var strips: Array[PackedByteArray] = []
		for y in range(0,HEIGHT,BAND):
			var section := img.get_region(Rect2i(0,maxi(0,y-GUARD),WIDTH,BAND+GUARD*(1 if y==0 or y==HEIGHT-BAND else 2)))
			strips.append(section.save_webp_to_buffer(true,.93))
		var sky := Resource.new()
		sky.set_meta("bands",strips)
		var err := ResourceSaver.save(sky,"res://game/balloon_climb/art/horizon_%02d.res"%n)
		if err!=OK:
			push_error(error_string(err))
			quit(1)
			return
	print("Baked 15 panoramic skies")
	quit()

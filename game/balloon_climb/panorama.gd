extends RefCounted
## Restore one band on each idle frame. The dome still samples one seamless
## texture, with no extra draw calls or material changes at the joins.
const PATH := "res://game/balloon_climb/art/horizon_%02d.res"
const WIDTH := 2048
const BAND := 128
const GUARD := 16
var index: int
var pixels: Image
var texture: ImageTexture
var strips: Array
var cursor := 0

func _init(id: int) -> void:
	index = id
	var source := load(PATH%id)
	strips = source.get_meta("bands")
	pixels = Image.create_empty(WIDTH,BAND*strips.size(),false,Image.FORMAT_RGB8)

func advance() -> void:
	if texture: return
	if cursor==strips.size():
		texture = ImageTexture.create_from_image(pixels)
		pixels = null
		strips = []
		return
	var band := Image.new()
	var result := band.load_webp_from_buffer(strips[cursor])
	if result==OK:
		if band.get_format()!=Image.FORMAT_RGB8: band.convert(Image.FORMAT_RGB8)
		var rect := Rect2i(0,0 if cursor==0 else GUARD,WIDTH,BAND)
		pixels.blit_rect(band,rect,Vector2i(0,cursor*BAND))
	else:
		push_error("Sky %d band %d could not be decoded"%[index,cursor])
	cursor+=1

func finish() -> ImageTexture:
	# A saved flag can put us straight into a new sky.
	while not texture: advance()
	return texture

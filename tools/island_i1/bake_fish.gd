extends SceneTree

# A repeating 32 m square of silhouettes. Leave space on both sides of
# each 8 m lane so adjacent schools can swim in opposite directions.
const SIZE := 512
const SCALE := SIZE / 32
const OUTLINE := [
	Vector2(.5,0), Vector2(.45,.09), Vector2(.29,.15), Vector2(.21,.15),
	Vector2(.05,.25), Vector2(.08,.135), Vector2(-.11,.10),
	Vector2(-.29,.035), Vector2(-.49,.17), Vector2(-.43,0),
	Vector2(-.49,-.17), Vector2(-.29,-.035), Vector2(-.11,-.10),
	Vector2(.08,-.135), Vector2(.05,-.25), Vector2(.21,-.15),
	Vector2(.29,-.15), Vector2(.45,-.09)
]
var mask := Image.create(SIZE, SIZE, false, Image.FORMAT_R8)
var rng := RandomNumberGenerator.new()

func _school(x: float, y: float, count: int, length: float) -> void:
	var sign_x := 1 if int(y / 8) % 2 == 0 else -1
	var offsets := [Vector2.ZERO, Vector2(-1.2,.85), Vector2(-1.8,-.58),
		Vector2(-2.9,.36), Vector2(-3.4,-1.23), Vector2(-4.1,1.38), Vector2(-4.9,-.4)]
	for i in count:
		var offset: Vector2 = offsets[i] + Vector2(rng.randf_range(-.24,.24),rng.randf_range(-.15,.15))
		var center := (Vector2(x,y) + offset * Vector2(sign_x,1)) * SCALE
		var angle := rng.randf_range(-.21,.21)
		var size := length * rng.randf_range(.81,1.14) * SCALE
		var shape := PackedVector2Array()
		for point: Vector2 in OUTLINE:
			shape.append(center + point.rotated(angle) * Vector2(sign_x,1) * size)
		var opacity := rng.randf_range(.68,1.)
		var radius := ceili(size * .6)
		for py in range(int(center.y)-radius,int(center.y)+radius+1):
			for px in range(int(center.x)-radius,int(center.x)+radius+1):
				var coverage := 0.
				for dy in [.25,.75]:
					for dx in [.25,.75]:
						if Geometry2D.is_point_in_polygon(Vector2(px+dx,py+dy),shape):
							coverage += .25
				if coverage > 0:
					assert(py / (8*SCALE) == int(y / 8))
					mask.set_pixel(posmod(px,SIZE),py,Color(coverage*opacity,0,0))

func _initialize() -> void:
	rng.seed = 625
	_school(7,3.2,6,1.15)
	_school(23,5.4,3,1.48)
	_school(12,13,4,1.34)
	_school(29,11,7,1.03)
	_school(1,21,3,1.25)
	_school(15,19,5,1.39)
	_school(5,27,6,1.02)
	_school(21,29,4,1.47)
	mask.generate_mipmaps()
	var error := ResourceSaver.save(ImageTexture.create_from_image(mask),
		"res://voyage_fish.res",ResourceSaver.FLAG_COMPRESS)
	quit(error)

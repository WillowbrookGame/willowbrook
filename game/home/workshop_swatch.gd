extends Control
## Tiny vector swatches, no asset loads, subviewports, or per-frame drawing.
var kind := ""
const WOOD := Color("d49058")
const EDGE := Color("764a39")
const CREAM := Color("fff0c9")
const TEAL := Color("68bcb0")
const GOLD := Color("ffcb58")
const LEAF := Color("70b984")
const PINK := Color("f38774")


func _rect(x: float,y: float,w: float,h: float,c: Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)


func _draw() -> void:
	draw_set_transform((size-Vector2(42,42))*.5)
	match kind:
		"aquarium":
			_rect(1,8,40,26,EDGE)
			_rect(3,10,36,21,Color("#116a9a"))
			_rect(3,28,36,3,GOLD)
			_rect(1,32,40,4,WOOD)
			for i in 3: draw_circle(Vector2(32+i%2*3,24-5*i),1.4,CREAM)
			draw_circle(Vector2(20,19),5,GOLD)
			draw_colored_polygon(PackedVector2Array([Vector2(10,14),Vector2(17,19),Vector2(10,24)]),PINK)
			draw_circle(Vector2(22,18),1,EDGE)
		"linen","brook","orchard","honey","starglow","petal":
			var colors := {"linen":"f4e5c7","brook":"6fc8df","orchard":"67ae88","honey":"ffc554","starglow":"435386","petal":"ee918d"}
			_rect(2,3,38,36,Color(colors[kind]))
			for i in 3:
				for j in 3:
					var at := Vector2(9+12*i,9+12*j)
					match kind:
						"linen": _rect(at.x,3,2,36,Color("e7cfb2"))
						"brook": draw_arc(at+Vector2(0,1),6,0,PI,10,CREAM,1.5,true)
						"honey":
							_rect(at.x,3,4,36,Color("ffffff35"))
							_rect(2,at.y,38,4,Color("ffffff35"))
						"orchard":
							draw_line(at,at+Vector2(-3,-3),CREAM,2.5,true)
							draw_line(at,at+Vector2(3,-3),CREAM,2.5,true)
						"starglow":
							draw_line(at-Vector2(0,4),at+Vector2(0,4),GOLD,2,true)
							draw_line(at-Vector2(3,0),at+Vector2(3,0),GOLD,2,true)
						"petal":
							for k in 4: draw_circle(at+Vector2(2.4,0).rotated(k*PI*.5),1.9,CREAM)
							draw_circle(at,1.3,GOLD)
		"plant":
			for a in [-.68,.0,.72]:
				var tip := Vector2(21,26)+Vector2(0,-16).rotated(a)
				draw_line(Vector2(21,27),tip,LEAF,2)
				draw_circle(tip,6,TEAL if a==0 else LEAF)
			_rect(13,26,16,12,PINK)
			_rect(11,24,20,4,CREAM)
		"books":
			for j in 3:
				_rect(7+2*(j%2),30-j*9,28,8,[PINK,GOLD,TEAL][j])
				_rect(12+2*(j%2),32-j*9,23,4,CREAM)
		"rug":
			_rect(2,10,38,24,CREAM)
			_rect(5,12,32,20,PINK)
			draw_rect(Rect2(8,15,26,14),GOLD,false,2)
			draw_circle(Vector2(21,22),4,CREAM)
		"chair","sofa","bed":
			var span := 24 if kind=="chair" else 38
			var x := (42-span)*.5
			_rect(x+2,20,4,18,WOOD)
			_rect(x+span-6,20,4,18,WOOD)
			_rect(x+2,8,span-4,20,TEAL)
			_rect(x,23,span,9,PINK if kind!="bed" else TEAL)
			_rect(x+2,19,span-4,7,CREAM)
			if kind=="sofa":
				_rect(x,17,6,13,PINK)
				_rect(x+span-6,17,6,13,PINK)
			if kind=="bed": _rect(x+3,16,12,10,CREAM)
		"lamp","scavengerTrophy":
			_rect(19,14,4,22,GOLD)
			_rect(12,34,18,4,WOOD)
			if kind=="lamp": draw_colored_polygon(PackedVector2Array([Vector2(13,4),Vector2(29,4),Vector2(35,19),Vector2(7,19)]),CREAM)
			else: draw_circle(Vector2(21,14),11,GOLD)
		"table","coffeeTable","counter","sink","stove":
			_rect(6,18,5,19,WOOD)
			_rect(31,18,5,19,WOOD)
			if kind in ["counter","sink","stove"]: _rect(10,19,22,17,TEAL)
			_rect(2,13,38,8,WOOD)
			_rect(2,12,38,4,CREAM)
			if kind=="sink": draw_arc(Vector2(13,10),5,PI,TAU,8,TEAL,3)
			if kind=="stove": _rect(7,10,28,3,EDGE)
		_:
			_rect(7,4,28,34,WOOD if kind!="fridge" else CREAM)
			_rect(5,3,32,4,CREAM)
			_rect(5,35,32,3,EDGE)
			for i in 2:
				_rect(9+i*13,8,11,25,TEAL)
				draw_circle(Vector2(17+8*i,23),1.5,GOLD)
			if kind in ["bedside","bookshelf"]:
				_rect(9,14,24,3,CREAM)
				_rect(9,25,24,3,CREAM)

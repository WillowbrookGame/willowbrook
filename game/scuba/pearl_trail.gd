extends Node3D
## The full-set cosmetic follows actual swim positions. Reuse a small pool.
const Shape := preload("res://game/scuba/turtle_art.gd").Shape
var _drops: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _next := 0
var _from := Vector3.ZERO

func _build() -> void:
	for tint: Color in [Color("#87fafa"),Color("#ffc1eb"),Color("#fff09b")]:
		var bead := Shape.new()
		bead.oval(Vector3.ZERO,Vector3.ONE*.066,tint,8)
		bead.oval(Vector3(.018,.036,.029),Vector3.ONE*.024,Color.WHITE,6)
		bead.build(self,"Pearl",.85)
	for i in 24:
		if i>=3: add_child(get_child(i%3).duplicate())
		_drops.append(get_child(i))
		_drops[i].hide()
		_ages.append(2.0)

func swim(dt: float, at: Vector3, enabled: bool) -> void:
	visible = enabled
	if not enabled: return
	if _drops.is_empty(): _build()
	var gap := _from.distance_to(at)
	if gap>.29:
		if gap<2:
			_ages[_next] = 0
			_drops[_next].position = _from+Vector3.UP*.05
			_next = (_next+1)%_drops.size()
		_from = at
	for i in _drops.size():
		if _ages[i]>1.35: continue
		_ages[i] += dt
		var t := _ages[i]
		var bead := _drops[i]
		bead.visible = t<=1.35 and t>.09
		bead.position += Vector3(sin(i*1.4)*.48,.46*t,cos(i*1.4)*.48)*dt
		bead.scale = Vector3.ONE*maxf(.01,sin(PI*t/1.35)*1.18)

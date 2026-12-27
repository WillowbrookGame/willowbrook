extends "res://game/scuba/reef_mesh.gd"
## One low-poly patch of branching corals and cup anemones, placed in
## neighbourhoods so only the parts near the diver need to be drawn.
func patch() -> Mesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=475106
	for j in 7:
		var base:=Vector3(rng.randf_range(-1.4,1.4),-.19,rng.randf_range(-.9,.9))
		var d:=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/7)
		var hue: Color=[Color("#31ffdd"),Color("#fe6497"),Color("#8d64ff")][j%3]
		var crown:=base+Vector3.UP*rng.randf_range(.62,1.23)+d*.21
		_stem(base,crown,.105,.042,Color("#166e95"),5)
		for k in 7:
			var u:=d.rotated(Vector3.UP,TAU*k/7)
			var v:=u.rotated(Vector3.UP,TAU/7)
			var tip:=crown+u*.36+Vector3.UP*.46
			var left:=crown+v*.36+Vector3.UP*.46
			var inner:=crown+u*.24+Vector3.UP*.15
			_tri(crown,inner,tip,hue.darkened(.43))
			_tri(tip,left,inner,hue)
			_tri(crown,left,inner,hue.darkened(.18))
			_stem(tip,left,.023,.015,hue.lightened(.38),4)
		_stem(crown,crown+Vector3.UP*.47,.06,.026,Color("#d6fff9"),5)
	return _mesh()

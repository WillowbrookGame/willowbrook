extends "res://game/scuba/reef_mesh.gd"
## One bell, scalloped skirt and trailing filaments in one draw. Colours and
## silhouettes are shared by the living animal and its miniature in the case.
const LOG:=preload("res://game/scuba/night_log.gd")
const SKIN:=preload("res://game/scuba/moon_jelly.gdshader")
const PEARL:=Color("#f4fff5")
const BLUE:=Color("#171858")

func _edge(i: int,a: float,t: float) -> Vector3:
	var radius:=sin(t*PI*.54)*(1+.058*cos(a*(8+i*2))*t)
	var height: float=[.92,1.27,.68,1.04][i]
	var h:=cos(t*PI*.51)*height+.09*cos(a*(8+i*2))*t*t
	return Vector3(cos(a)*radius,h,sin(a)*radius)

func build(i: int) -> ArrayMesh:
	var tint: Color=LOG.COLORS[i]
	var veins:=tint.lerp(PEARL,.47)
	var n:=8+2*i
	for k in n*3:
		var a:=k*TAU/(n*3)
		var b:=(k+1)*TAU/(n*3)
		for j in 6:
			var top:=_edge(i,a,j/6.0)
			var next:=_edge(i,b,j/6.0)
			var left:=_edge(i,a,(j+1)/6.0)
			var right:=_edge(i,b,(j+1)/6.0)
			var c:=tint.lerp(BLUE,.13+.116*j)
			if k%3==0: c=c.lerp(tint,.67)
			if j==5: c=veins
			_tri(top,next,left,c)
			_tri(next,right,left,c)
			if k%3==0 and j<5: _stem(top,left,.021,.016,veins,4)
		_tri(_edge(i,a,1),_edge(i,b,1),Vector3.UP*.25,tint)
		if k%3!=0: continue
		var d:=Vector3(cos(a),0,sin(a))
		var side:=d.cross(Vector3.UP)
		var last:=d*.78
		var length:=1.3+.33*cos(k*2.8)+.19*i
		for j in 9:
			var t:=(j+1)/9.0
			var tip:=d*(.78-.41*t+.16*sin(t*5+k)) +side*.14*sin(t*7+k)-Vector3.UP*t*length
			var r:=.064-.045*t
			_stem(last,tip,r+.007,r,tint.lerp(PEARL,.32*cos(t*9)+.36),4)
			last=tip
		_stem(last,last+Vector3.DOWN*.097,.056,.033,PEARL,5)
	for k in 4:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,k*TAU/4)
		var a:=d*.23
		for j in 7:
			var b:=d*(.22+.095*sin(j*1.65))-Vector3.UP*(j+1)*.16
			_stem(a,b,.125,.072,veins if j%2 else tint,6)
			a=b
	var result:=_mesh()
	var material:=ShaderMaterial.new()
	material.shader=SKIN
	material.set_shader_parameter("phase",float(i)*1.49)
	result.surface_set_material(0,material)
	return result

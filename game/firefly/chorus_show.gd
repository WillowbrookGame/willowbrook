extends Control
## An in-engine concert. Three signed phrases unfold into the Woods butterfly.
## Screen space keeps the show visible under trees and in first-person view.
const ECHO = preload("res://game/firefly/chorus_echo.gd")
const BAR := 2.55
const REVEAL := BAR*3.
const END := REVEAL+6.1
const WHITE := Color("fff7c0")
const ROSE := Color("ff84ca")
const BLUE := Color("7c92ff")
const GOLD := Color("ffc956")
const MINT := Color("46ffd3")
const COLORS := [MINT,Color("65d6ff"),GOLD]
const SKY := preload("res://game/firefly/chorus_sky.gdshader")
var _sky := ShaderMaterial.new()
var _halo := GradientTexture2D.new()
var _audio: Node
var _clock := 0.
var _bar := -1
var _beat := -1
var _melodies := []
var _shapes := []
var _figures := []
var _top := PackedVector2Array()
var _bottom := PackedVector2Array()
var _unit := 1.
var _encore := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index=55
	mouse_filter=MOUSE_FILTER_IGNORE
	var sky := ColorRect.new()
	_sky.shader=SKY
	sky.material=_sky
	sky.mouse_filter=MOUSE_FILTER_IGNORE
	sky.show_behind_parent=true
	add_child(sky)
	sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_halo.fill=GradientTexture2D.FILL_RADIAL
	_halo.fill_from=Vector2(.5,.5)
	_halo.fill_to=Vector2(1,.5)
	_halo.gradient=Gradient.new()
	_halo.gradient.offsets=PackedFloat32Array([0,.18,.45,1])
	_halo.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.64),Color(1,1,1,.15),Color(1,1,1,0)])
	hide()


func _path(points: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in range(0,points.size(),2): line.append(Vector2(points[i],points[i+1]))
	return line


func _art() -> void:
	# Outlines are hand-drawn in the local coordinates of each constellation.
	var fox := [_path([0,92, -35,67, -87,43, -108,40, -92,22, -102,18, -78,-15, -87,-98, -49,-79, -27,-56, 0,-61, 27,-56, 49,-79, 87,-98, 78,-15, 102,18, 92,22, 108,40, 87,43, 35,67, 0,92]),
		_path([-10,55,0,65,10,55,-10,55]),_path([0,64,0,71])]
	for s in [-1,1]:
		fox.append(_path([s*68,-26,s*73,-73,s*45,-49]))
		fox.append(_path([s*5,48,s*22,17,s*54,0,s*80,-3]))
		fox.append(_path([s*27,2,s*39,-4,s*49,0]))
		fox.append(_path([s*83,35,s*62,37,s*42,47]))
	var fish := [_path([-122,-53,-60,-22,-18,-51,23,-63,54,-62,90,-43,120,-9,102,0,118,8,82,39,43,54,-5,50,-40,33,-61,12,-119,48,-103,-3,-122,-53]),
		_path([-33,-40,-67,-83,-31,-81,19,-62]),_path([-9,49,-45,78,-41,32]),
		_path([51,-44,41,-18,42,5,56,29]),_path([24,0,-18,-10,-35,14,-5,18,24,0]),
		_path([72,-20,79,-27,86,-20,79,-13,72,-20])]
	var comet := [_path([-36,-5,-76,-32,-122,-39]),_path([-44,10,-84,-5,-136,-6]),_path([-39,25,-90,17,-120,28])]
	for radius in [86,51]:
		var star := PackedVector2Array()
		for j in 11:
			star.append(Vector2(37,0)+Vector2.from_angle(.2-PI*.5+TAU*j/10.)*radius*(1. if j%2==0 else .49))
		comet.append(star)
	_figures=[fox,fish,comet]
	_top=_path([7,-4,34,-65,80,-113,134,-145,201,-163,248,-164,274,-153,263,-104,249,-73,251,-55,225,-21,197,-4,155,5,89,4,7,8])
	_bottom=_path([7,9,107,-5,167,4,195,27,201,60,183,100,149,126,119,133,101,161,82,128,52,120,26,94,12,56])


func begin(state: Dictionary, audio: Node, personal: bool) -> void:
	var sequence: Array=state.ownOrder if personal else state.order
	if sequence.size()!=3: return
	if _figures.is_empty(): _art()
	_encore=personal
	_melodies=[]
	_shapes=[]
	for id in sequence:
		var melody: Array=state.calls[int(id)]
		_shapes.append(int(melody.back()))
		_melodies.append(melody)
	_audio=audio
	_clock=0.
	_beat=-1
	_bar=-1
	show()
	_process(0.)


func _music() -> void:
	var bar := mini(3,int(_clock/BAR))
	var t := _clock-bar*BAR
	if bar!=_bar:
		_bar=bar
		_beat=-1
		_sky.set_shader_parameter("accent",COLORS[_shapes[mini(bar,2)]])
	if bar<3:
		var steps: Array=_melodies[bar]
		var beat := int(t/.325)
		if beat==_beat or beat>=steps.size(): return
		_beat=beat
		var pitch: int=ECHO.PITCH[int(steps[beat])]
		_audio.play([pitch+(12 if beat==steps.size()-1 else 0)])
		if beat==0: _audio.play([-12,-5],.15)
	else:
		var beat := int(t/.22)
		if beat==_beat or beat>21: return
		_beat=beat
		if beat<18:
			var pitch: int=ECHO.PITCH[_shapes[beat%3]]
			_audio.play([pitch+(-5 if beat<3 else (12 if beat%6>=3 else 0))])
			if beat%6==0: _audio.play([-12,-5,0],.11)
		elif beat==18: _audio.play([-12,0,4,7,12,19],.12)


func _process(delta: float) -> void:
	if not visible: return
	_clock+=delta
	if _clock>END:
		hide()
		return
	_music()
	var fade := smoothstep(0,.32,_clock)*(1.-smoothstep(END-.92,END,_clock))
	modulate.a=fade
	_sky.set_shader_parameter("seconds",_clock)
	_sky.set_shader_parameter("fade",fade)
	_sky.set_shader_parameter("bloom",smoothstep(REVEAL,REVEAL+1.,_clock))
	queue_redraw()


func _glow(p: Vector2, r: float, color: Color, intensity: float) -> void:
	draw_texture_rect(_halo,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.),false,Color(color,intensity))


func _spark(p: Vector2, r: float, color: Color, star := false) -> void:
	_glow(p,7.*r,color,.74)
	draw_circle(p,r,color.lightened(.66))
	if star:
		draw_line(p-Vector2(0,4*r),p+Vector2(0,4*r),WHITE,1.4,true)
		draw_line(p-Vector2(3*r,0),p+Vector2(3*r,0),WHITE,1.4,true)


func _label(words: String, y: float, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var x := -.5*font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string_outline(font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,5,Color("08163999"))
	draw_string(font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)


func _burst(pos: Vector2, color: Color, age: float, radius: float) -> void:
	if age<0. or age>=1.62: return
	var life := age/1.62
	var fade := 1.-smoothstep(.36,1.,life)
	for j in 32:
		var dir := Vector2.from_angle(TAU*j/32.+pos.x)*radius*(.7+.3*sin(7.*j))
		var p := pos+dir*(1.-pow(1.-life,4.))+Vector2(0,45.*life*life)
		var trail := dir*.23*pow(1.-life,3.)+Vector2(0,14.*life)
		draw_line(p-trail,p,Color(color,.76*fade),1.7,true)
		_spark(p,(1.3+.84*sin(j+age*8.))*fade,color,j%8==0)


func _figure(i: int, t: float) -> void:
	if t<0: return
	var kind: int=_shapes[i]
	var c: Color=COLORS[kind]
	var settle := smoothstep(1.96,2.52,t)
	var lift := smoothstep(0.,.61,t)
	var rise := smoothstep(REVEAL,REVEAL+.72,_clock)
	var center := Vector2((i-1)*190.*settle,-35.+168.*settle-175.*rise)
	var span := (1.34-.87*settle)*(1.-rise)
	if span<=0: return
	var flash := .5+.5*sin(_clock*TAU/.325)
	span*=1.+.035*flash*(1.-settle)
	var origin := Vector2(0,247.).lerp(center,lift)
	_glow(origin,163.*span,c,.22)
	var k := 0
	for path: PackedVector2Array in _figures[kind]:
		var outline := PackedVector2Array()
		for j in range(1,path.size()):
			var n := ceili(path[j-1].distance_to(path[j])/8.)
			for m in n:
				var point := path[j-1].lerp(path[j],m/float(n))
				if kind==1: point.y+=sin(point.x*.022+t*5.)*10.
				var delta := Vector2.from_angle(2.4*k+t*3.)*(sin(k)*61.+98.)
				var p := origin+delta*(1.-lift)+point*span*lift
				p+=Vector2.from_angle(k+_clock*3.)*1.35
				outline.append(p)
				_spark(p,(1.46+.52*sin(_clock*6.+k))*span+.25,c,k%17==0)
				k+=1
		var last := path[-1]
		if kind==1: last.y+=sin(last.x*.022+t*5.)*10.
		outline.append(center+last*span)
		if lift>.99: draw_polyline(outline,Color(c,.7),maxf(1.,span*1.73),true)

# Rotate the four wings in depth about the body, then project their markings
# with the same camera so the veins and glowing edges stay attached.
func _project(point: Vector2, side: int, fold: float, center: Vector2, span: float) -> Vector2:
	var z := point.x*sin(fold)
	var p := Vector2(side*point.x*cos(fold),point.y-z*.035)
	return center+p.rotated(.055*sin(_clock*2.7))*span*920./(920.-z)


func _wing(path: PackedVector2Array, side: int, lower: bool, fold: float, center: Vector2, span: float) -> void:
	var home := Vector2(89,53) if lower else Vector2(106,-53)
	var tone: Color=COLORS[_shapes[2] if lower else _shapes[0 if side<0 else 1]]
	var rim := ROSE if lower else MINT
	var points := PackedVector2Array()
	for v in path: points.append(_project(v,side,fold,center,span))
	var origin := _project(home,side,fold,center,span)
	for j in points.size():
		var a := points[j-1]
		var b := points[j]
		var ink := BLUE.lerp(tone,.16+.14*sin(j*2.))
		draw_polygon(PackedVector2Array([origin,a,b]),PackedColorArray([Color(tone,.72),Color(ink,.28),Color(rim,.46)]))
		var dist := a.distance_to(b)
		var n := maxi(1,ceili(dist/8.))
		for k in n:
			var glow := .55+.45*sin(j+2.*k+_clock*4.)
			_spark(a.lerp(b,k/float(n)),1.4+1.3*glow,tone,k==0)
		if j%2==1:
			var inside := b.lerp(origin,.25)
			var vein := _project(Vector2(5,0),side,fold,center,span)
			draw_line(vein,inside,Color(rim,.51),1.7,true)
			draw_line(inside,b,Color(tone,.48),1.2,true)
			_spark(inside,3.,WHITE)
	points.append(points[0])
	draw_polyline(points,Color(tone,.92),2.,true)
	for layer in [0.17,0.33]:
		var contour := PackedVector2Array()
		for v in points: contour.append(v.lerp(origin,layer))
		draw_polyline(contour,Color(rim,.73 if layer<.2 else .48),1.6,true)
	var eye := Vector2(130,67) if lower else Vector2(191,-95)
	var at := _project(eye,side,fold,center,span)
	_glow(at,73.*span,rim,.95)
	for r in [34.,24.,13.]:
		var ring := PackedVector2Array()
		for j in 33:
			var xy: Vector2 = Vector2.from_angle(j*TAU/32.)*r*Vector2(1.28,.72)
			ring.append(_project(eye+xy.rotated(.68 if lower else -.61),side,fold,center,span))
		draw_polyline(ring,Color(WHITE if r<20 else tone,.83),2.4,true)
	_spark(at,5.,WHITE,true)


func _butterfly(t: float) -> void:
	var reveal := smoothstep(.04,1.31,t)
	var fly := smoothstep(4.52,6.2,t)
	var center := Vector2(9.*sin(2.*t),-6.+8.*sin(3.2*t)-258.*fly)
	_glow(center,305.,BLUE,.47)
	if reveal<=.02: return
	var fold := 1.48*(1.-reveal)+reveal*(.39+.37*sin(t*4.36+.5))
	var span := (.24+.68*reveal)*(1.-.82*fly)
	for side in [-1,1]:
		_wing(_bottom,side,true,fold*.91,center,span)
		_wing(_top,side,false,fold,center,span)
		var antenna := PackedVector2Array()
		for j in 17:
			var p := Vector2(pow(j/16.,2.)*43.,-49.-j*3.6)
			antenna.append(_project(p,side,.1,center,span))
		draw_polyline(antenna,WHITE,1.7,true)
		_spark(antenna[-1],3.9*span,GOLD,true)
	for i in 16:
		var at := _project(Vector2(0,i*9-56),1,0.,center,span)
		_spark(at,(10.-i*.42)*span,GOLD,i==0)
	for j in 82:
		var age := fmod(t*.54+j*.432,1.)
		var p := center+Vector2(sin(j*63.),cos(j*63.))*(50.+age*370.)*span
		_spark(p,2.6*(1.-age),COLORS[j%3],j%9==0)


func _tree_line() -> void:
	var half := size*.5/_unit
	for layer in 2:
		var ink := Color("101436") if not layer else Color("090e26")
		var stride := 34.+23.*layer
		var count := ceili(half.x/stride)+1
		for i in range(-count,count+1):
			var x := stride*i+sin(i*72.)*9.
			var edge := smoothstep(128.,410.,absf(x))
			var h := (88.+133.*edge)*(1.+.37*sin(i*19.+layer))*(1.-.26*layer)
			var peak := Vector2(x,half.y-h+10.)
			for n in 3:
				var y := peak.y+h*.23*n
				var w := (.082+.047*n)*h
				draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y+h*.55),Vector2(x-w,y+h*.55)]),ink)
	for i in 32:
		var p := Vector2(sin(i*62.)*half.x,half.y-64.+44.*sin(_clock*.74+i*12.))
		_spark(p,.94+.41*sin(i+_clock*2.),GOLD)


func _draw() -> void:
	if _shapes.is_empty(): return
	_unit=minf(size.x/780.,size.y/490.)
	draw_set_transform(size*.5,0,Vector2.ONE*_unit)
	_tree_line()
	var t := _clock-REVEAL
	if _clock>1.:
		var font := ThemeDB.fallback_font
		draw_string(font,Vector2(312,-200),"Skip  ×",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("d4e5f4"))
	for i in 3:
		_figure(i,_clock-i*BAR)
		var side := 1 if i==1 else -1
		_burst(Vector2(side*239,-91),COLORS[_shapes[i]],_clock-i*BAR-.38,101.)
		_burst(Vector2(-side*243,-6),COLORS[_shapes[i]],_clock-i*BAR-.88,123.)
	if t>0:
		for i in 10:
			var p := Vector2((-1. if i%2 else 1.)*(221.+89.*sin(3.*i)),cos(5.*i)*132.)
			_burst(p,[ROSE,MINT,GOLD,BLUE][i%4],t-.48*i,122.+27.*sin(i*2.))
		_butterfly(t)
		if t<4.9: _label("Your encore" if _encore else "Firefly Chorus",202,29,WHITE)
	else:
		var name_id: int=_shapes[_bar]
		_label(ECHO.FIGURES[name_id],-194,25,COLORS[name_id])
		var count: int=_melodies[_bar].size()
		for i in count:
			var pos := Vector2((i-(count-1)*.5)*35.,201)
			var color: Color=COLORS[int(_melodies[_bar][i])]
			if i<=_beat: _spark(pos,6. if i==_beat else 3.,color,i==_beat)
			else: draw_arc(pos,4,0,TAU,16,color,1.6,true)

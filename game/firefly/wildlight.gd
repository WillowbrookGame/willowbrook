extends Control
## Wildlight's clearing. A transparent 3D stage between two illustrated layers
## keeps the real rigged animals, their cover and the touch targets aligned.
signal found(index: int)
signal dismissed
signal again
const MODELS = [
	preload("res://game/firefly/wild_elk.glb"),
	preload("res://game/firefly/wild_unicorn.glb"),
	preload("res://game/firefly/wild_ram.glb"),
	preload("res://game/firefly/wild_pegasus.glb"),
	preload("res://game/firefly/wild_redpanda.glb"),
	preload("res://game/firefly/wild_lynx.glb"),
	preload("res://game/firefly/wild_raccoon.glb"),
	preload("res://game/firefly/wild_bear.glb"),
	preload("res://game/firefly/wild_owl.glb"),
	preload("res://game/firefly/wild_phoenix.glb"),
	preload("res://game/firefly/wild_peacock.glb"),
	preload("res://game/firefly/wild_dragon.glb"),
]
const TITLES := ["Suncrest elk","Moon unicorn","Frost ram","Cloud pegasus",
	"Red panda","Star lynx","Raccoon","Honey bear","Twilight owl","Phoenix","Peacock","River dragon"]
const TRACKS := ["Hoofprints","Pawprints","Feathers"]
const HEIGHT := [1.17,1.08,.99,1.,.73,.9,.73,.73,.79,.94,1.04,.79]
const COLOR := [Color("77edc6"),Color("ff98a3"),Color("ffdc81")]
const PAPER := Color("fff7df")
const INK := Color("172340")
const X := 266.
const HOP := .87
const INTRO := 1.35
enum Stage { WATCH, GUESS, WAIT, FOUND, PARTY, BOOK }
var stage := Stage.WATCH
var index := -1
var animals: Array
var path: Array
var album := 0
var page := 0
var count := 0
var audio: Node
var age := 0.
var time := 0.
var _unit := 1.
var _order := [0,1,2]
var _last := -1
var _miss := -1
var _selected := -1
var _pop := 0.
var _tries := 0
var _bursts := []
var _models := []
var _port := SubViewport.new()
var _camera := Camera3D.new()
var _front := Control.new()
var _halo := GradientTexture2D.new()
var _sky := GradientTexture2D.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index=65
	mouse_filter=MOUSE_FILTER_STOP
	hide()
	_halo.fill=GradientTexture2D.FILL_RADIAL
	_halo.fill_from=Vector2(.5,.5)
	_halo.fill_to=Vector2(1,.5)
	_halo.gradient=Gradient.new()
	_halo.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	_sky.fill_to=Vector2.DOWN
	_sky.gradient=Gradient.new()
	_sky.gradient.offsets=PackedFloat32Array([0,.55,1])
	_sky.gradient.colors=PackedColorArray([Color("171e50"),Color("715dad"),Color("ffaf8c")])
	_port.own_world_3d=true
	_port.transparent_bg=true
	_port.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(_port)
	_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	_camera.position.z=6.
	_port.add_child(_camera)
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ffe9fa")
	env.ambient_light_energy=.72
	_camera.environment=env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-38,0)
	sun.light_color=Color("fff2d6")
	sun.light_energy=.86
	_port.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-22,140,0)
	rim.light_color=Color("b5efff")
	rim.light_energy=1.24
	_port.add_child(rim)
	var layer := TextureRect.new()
	layer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	layer.texture=_port.get_texture()
	add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_front)
	_front.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_front.draw.connect(_overlay)
	resized.connect(_fit)
	visibility_changed.connect(_opened)


func _opened() -> void:
	if visible:
		_fit()
		_port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	else:
		_port.render_target_update_mode=SubViewport.UPDATE_DISABLED
		_clear()
		_port.size=Vector2i(2,2)


func _fit() -> void:
	if not visible or size.y<1: return
	_unit=minf(size.x/900.,size.y/510.)
	_port.size=Vector2i(size*minf(1.,1480./size.x))
	_camera.size=size.y/_unit*.01


func _clear() -> void:
	for m in _models: m.queue_free()
	_models.clear()


func _add(id: int) -> void:
	var m: Node3D=MODELS[id].instantiate()
	_port.add_child(m)
	var anim: AnimationPlayer=m.get_node("AnimationPlayer")
	for clip in ["peek","dash","hello"]:
		anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	anim.play("peek")
	m.set_meta("id",id)
	_models.append(m)


func begin(i: int, data: Dictionary, sound: Node) -> void:
	audio=sound
	index=i
	animals=data.animals.duplicate()
	path=data.paths[i].duplicate()
	var spot := int(data.spots[i])
	var scenery := spot%3
	_order=[[0,1,2],[2,0,1],[1,2,0],[0,2,1],[1,0,2],[2,1,0]][(spot+int(animals[i]))%6]
	_sky.gradient.colors=PackedColorArray([
		[Color("171e50"),Color("715dad"),Color("ffaf8c")],
		[Color("102842"),Color("297193"),Color("8ef0ca")],
		[Color("391e55"),Color("ac5d93"),Color("ffbb69")]][scenery])
	_clear()
	_add(int(animals[i]))
	_replay()
	show()


func _replay() -> void:
	stage=Stage.WATCH
	time=0.
	_miss=-1
	_last=-1
	_pop=0.
	_bursts.clear()
	_tries=0
	audio.play([7,12],.11)


func confirm(mask: int) -> void:
	stage=Stage.FOUND
	count=total(mask)
	time=0.
	_burst(Vector2((int(path.back())-1)*X,0),COLOR[_order[int(path.back())]])
	audio.play([0,4,7,12,16],.11)


func party(ids: Array, sound: Node) -> void:
	audio=sound
	stage=Stage.PARTY
	animals=ids.duplicate()
	_clear()
	for id in animals: _add(int(id))
	time=0.
	_selected=-1
	_last=-1
	audio.play([0,7,12,16,14,19,16,24],.14)
	show()


func book(bits: int, sound: Node, family := 0) -> void:
	audio=sound
	album=bits
	page=family
	stage=Stage.BOOK
	_clear()
	for id in range(page*4,page*4+4):
		if bits&(1<<id): _add(id)
	time=0.
	_selected=-1
	_bursts.clear()
	show()


func _burst(at: Vector2, color: Color) -> void:
	_bursts.append([at,color,age])
	if _bursts.size()>8: _bursts.pop_front()


func _pose(m: Node3D, x: float, feet: float, height: float, angle: float, clip: String) -> void:
	var id: int=m.get_meta("id")
	m.position=Vector3(x,-feet,0)*.01
	m.rotation.y=angle
	m.scale=Vector3.ONE*height*.01/float(HEIGHT[id])
	var anim: AnimationPlayer=m.get_node("AnimationPlayer")
	if anim.current_animation!=clip: anim.play(clip,.12)


func _playback() -> void:
	var slot := int(path.back())
	var x := (slot-1)*X
	var feet := 83.
	var h := 158.
	var yaw := .19*sin(age*2.)
	var animal := int(animals[index])
	var clip := "peek"
	if stage==Stage.WATCH:
		if time<INTRO:
			x=0.
			h=201.
		else:
			var t := (time-INTRO)/HOP
			var step := floori(t)
			if step>=path.size():
				stage=Stage.GUESS
				time=0.
				audio.play([12,7],.13)
			else:
				if _last!=step:
					_last=step
					audio.play([int([0,4,7][int(path[step])])+int(animal/4)*5],.09)
				var u := clampf(fmod(t,1.)*1.25,0.,1.)
				var leap := sin(u*PI)
				var start := 0. if step==0 else (int(path[step-1])-1)*X
				var end := (int(path[step])-1)*X
				x=lerpf(start,end,smoothstep(0.,1.,u))
				var high: float=[81.,64.,91.][animal>>2]
				# The owl glides. The lynx tucks into a short pounce.
				if animal in [3,8,9,11]: leap=pow(maxf(0.,leap),.66)
				if animal in [4,5,6]: leap=pow(maxf(0.,leap),1.55)
				h=lerpf(201. if step==0 else 89.,89.,u)+leap*32.
				feet=lerpf(83. if step==0 else 125.,125.,u)-(high+35.)*leap
				feet=maxf(feet,h*1.13-143.)
				yaw=signf(end-start)*leap*1.15
				clip="dash"
	if stage in [Stage.GUESS,Stage.WAIT]:
		var peek := pow(maxf(0.,sin(time*2.7-1.6)),5.)
		if _miss>=0: peek=maxf(peek,.77)
		h=89.+peek*29.
		feet=125.-peek*59.
	elif stage==Stage.FOUND:
		var u := clampf(time/.66,0,1)
		x*=1.-smoothstep(0.,1.,u)
		feet=lerpf(112.,119.,u)-sin(u*PI)*52.
		h=lerpf(96.,201.,smoothstep(0.,1.,u))
		yaw=.34*sin(time*2.)+TAU*smoothstep(0.,1.,u)
		clip="hello"
		if count==3 and time>1.65:
			party(animals,audio)
			return
	_pose(_models[0],x,feet,h,yaw,clip)


func _process(delta: float) -> void:
	if not visible: return
	age+=delta
	time+=delta
	_pop=maxf(0.,_pop-delta)
	while not _bursts.is_empty() and age-_bursts[0][2]>1.55: _bursts.pop_front()
	if stage in [Stage.PARTY,Stage.BOOK]:
		var party_mode := stage==Stage.PARTY
		if party_mode and floori(time*1.68)!=_last:
			_last=floori(time*1.68)
			_burst(Vector2(345*sin(_last*2.23),-92-57*cos(_last*4.3)),COLOR[_last%3])
		for j in _models.size():
			var m: Node3D=_models[j]
			var id: int=m.get_meta("id")
			var i := j if party_mode else id%4
			var x := (i-1)*X if party_mode else (i-1.5)*210.
			var u := smoothstep(0.,.56,time-i*.096)
			var active := _selected==i and _pop>0.
			var turn := TAU*smoothstep(0.,1.,1.-_pop) if active else 0.
			_pose(m,x,88.+(1.-u)*215.-sin(PI*u)*63.,(190. if party_mode else 139.)+(9.*_pop if active else 0.),
				turn+.36*sin(age*1.73+i*2.),"hello" if active or party_mode else "peek")
	else:
		_playback()
		if stage==Stage.WAIT and time>1.6:
			if _tries==0:
				_tries+=1
				time=0.
				found.emit(index*3+int(path.back()))
			else: dismissed.emit()
	queue_redraw()
	_front.queue_redraw()


func _pick(i: int) -> void:
	if stage==Stage.GUESS:
		if i==int(path.back()):
			stage=Stage.WAIT
			time=0.
			found.emit(index*3+i)
		else:
			_miss=i
			_pop=.7
			audio.play([4,0],.1)
			_burst(Vector2((i-1)*X,2),COLOR[_order[i]])
	elif stage in [Stage.BOOK,Stage.PARTY]:
		if stage==Stage.BOOK and not album&(1<<(page*4+i)): return
		_selected=i
		_pop=1.
		var x := (i-1)*X if stage==Stage.PARTY else (i-1.5)*210.
		_burst(Vector2(x,0),COLOR[i%3])
		audio.play([i*4,7+i*4,12+i*4],.11)


func _next() -> void:
	match stage:
		Stage.WATCH,Stage.GUESS: _replay()
		Stage.FOUND:
			if count<3: dismissed.emit()
		Stage.PARTY: again.emit()
		Stage.BOOK: book(album,audio,(page+1)%3)


func handle(event: InputEvent) -> void:
	var key: int=event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
	var joy: int=event.button_index if event is InputEventJoypadButton and event.pressed else JOY_BUTTON_INVALID
	if key in [KEY_ESCAPE,KEY_F] or joy==JOY_BUTTON_B:
		dismissed.emit()
	elif key in [KEY_R,KEY_SPACE,KEY_ENTER,KEY_E] or joy in [JOY_BUTTON_X,JOY_BUTTON_A]:
		_next()
	elif key>=KEY_1 and key<=KEY_4:
		if key!=KEY_4 or stage==Stage.BOOK: _pick(key-KEY_1)
	elif key==KEY_LEFT or joy==JOY_BUTTON_DPAD_LEFT: _pick(0)
	elif key==KEY_UP or joy==JOY_BUTTON_DPAD_UP: _pick(1)
	elif key==KEY_RIGHT or joy==JOY_BUTTON_DPAD_RIGHT: _pick(2)
	elif joy==JOY_BUTTON_DPAD_DOWN and stage==Stage.BOOK: _pick(3)
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		if not event.pressed or event.device==-1: return
		if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return
		var pt: Vector2=(event.position-size*.5)/_unit
		if pt.x>318 and pt.y< -143: dismissed.emit()
		elif pt.y>156 and absf(pt.x)<162: _next()
		elif pt.y> -151 and pt.y<160:
			if stage==Stage.BOOK: _pick(clampi(floori(pt.x/210.+2),0,3))
			else: _pick(clampi(roundi(pt.x/X)+1,0,2))


# Twilight glade, drawn in the same coordinate system as the stage.
func _glow(c: CanvasItem, at: Vector2, r: float, color: Color, alpha: float) -> void:
	c.draw_texture_rect(_halo,Rect2(at-Vector2.ONE*r,Vector2.ONE*2*r),false,Color(color,alpha))


func _star(c: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for j in 8: pts.append(at+Vector2.from_angle(j*PI/4.)*r*(1. if j%2==0 else .33))
	c.draw_colored_polygon(pts,color)


func _draw() -> void:
	if not visible: return
	draw_set_transform(size*.5,0,Vector2.ONE*_unit)
	var edge := size*.5/_unit
	draw_rect(Rect2(-edge,edge*2),Color("171e50"))
	draw_texture_rect(_sky,Rect2(-edge.x,-300,edge.x*2,353),false)
	var moon := Vector2(-337,-160)
	_glow(self,moon,117,PAPER,.26)
	draw_circle(moon,43,Color("ffe7ad"),true,-1,true)
	draw_circle(moon+Vector2(-14,-9),36,_sky.gradient.sample(.39),true,-1,true)
	for i in 53:
		var at := Vector2(sin(i*304.9)*edge.x,-198+117*cos(i*13.37))
		_star(self,at,3.5+2.2*sin(age*2.+i),PAPER)
	if stage in [Stage.PARTY,Stage.FOUND]:
		var previous := Vector2.ZERO
		for i in 82:
			var x := (i/40.5-1.)*edge.x
			var base := Vector2(x,-78.+45*sin(age+x*.008)+11*cos(3*age+x*.016))
			var col: Color=COLOR[0].lerp(COLOR[1],.5+.5*sin(x*.01+age))
			if i>0:
				var up := Vector2(70,-199)
				draw_polygon(PackedVector2Array([previous,base,base+up,previous+up]),
					PackedColorArray([Color(col,.43),Color(col,.43),Color(col,0),Color(col,0)]))
			previous=base
	for row in 3:
		var col: Color=[Color("655792"),Color("394474"),Color("203459")][row]
		for i in range(-ceili(edge.x/46.)-2,ceili(edge.x/46.)+3):
			var x := i*46.+row*16.
			var y := -31.+row*34.+23*sin(i*.47+row)
			var h := 70.+41.*cos(2.7*i+row)+maxf(0.,absf(x)-291.)*.57
			draw_circle(Vector2(x,y+62),64,col)
			for j in 3:
				var top := Vector2(x,y-h+h*.21*j)
				var base := top+Vector2.DOWN*h*.67
				var d := Vector2.RIGHT*h*(.23+j*.039)
				draw_colored_polygon(PackedVector2Array([top,base+d,base-d]),col)
	draw_rect(Rect2(-edge.x,66,edge.x*2,edge.y),Color("103247"))
	for i in 4:
		draw_set_transform(size*.5+Vector2(0,90+12*i)*_unit,0,Vector2(1,.175)*_unit)
		draw_circle(Vector2.ZERO,570-98*i,[Color("11465a"),Color("1d6169"),Color("348678"),Color("48a184")][i])
	draw_set_transform(size*.5,0,Vector2.ONE*_unit)
	for i in 87:
		var at := Vector2(edge.x*sin(i*123.47),38.+44.*sin(i*3.984)+sin(age+i)*10.)
		var r := 3.+1.2*sin(i+age*3.)
		_glow(self,at,r*5,COLOR[i%3],.37)
		draw_circle(at,r,Color(PAPER,.86))
	for m: Node3D in _models:
		if m.position.y< -1.4: continue
		var base := size*.5+Vector2(m.position.x*100,93)*_unit
		draw_set_transform(base,0,Vector2(1,.21)*_unit)
		draw_circle(Vector2.ZERO,80,Color("15243e70"))


func _label(words: String, at: Vector2, points: int, color := PAPER) -> void:
	var font := ThemeDB.fallback_font
	at.x-=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x*.5
	at.y+=points*.34
	_front.draw_string_outline(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,points,6,Color("11213de6"))
	_front.draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,points,color)


func _pill(words: String, at: Vector2, w: float, color: Color, points := 21) -> void:
	_front.draw_line(at-Vector2(w,0),at+Vector2(w,0),color,53)
	for side in [-1,1]:
		_front.draw_circle(at+Vector2(w*side,0),26.5,color,true,-1,true)
	_front.draw_line(at-Vector2(w,0),at+Vector2(w,0),INK,47)
	for side in [-1,1]:
		_front.draw_circle(at+Vector2(w*side,0),23.5,INK,true,-1,true)
	_label(words,at,points,color)


func _leaf(at: Vector2, angle: float, r: float, color: Color) -> void:
	var d := Vector2.UP.rotated(angle)*r
	var side := d.orthogonal()*.209
	var middle := at+d*.59
	_front.draw_colored_polygon(PackedVector2Array([at,middle+side,at+d,middle-side]),color)
	_front.draw_colored_polygon(PackedVector2Array([at,middle+side,at+d]),color.lightened(.2))


func _cover(i: int) -> void:
	var x := (i-1)*X
	var shift := smoothstep(0.,.42,time)*240. if stage==Stage.FOUND else 0.
	var shake := 0.
	if stage==Stage.GUESS:
		if _miss==i: shake=sin(age*36.)*_pop*13.
		elif i==int(path.back()): shake=sin(time*21.)*pow(maxf(0.,sin(time*2.7-1.6)),4.)*6.
	elif stage==Stage.WATCH and _last>=0 and path[_last]==i:
		shake=sin(time*35.)*maxf(0.,fmod((time-INTRO)/HOP,1.)-.62)*23.
	var at := Vector2(x+shake,110+shift)
	var kind: int=_order[i]
	var col: Color=COLOR[kind]
	var dark: Color=[Color("126059"),Color("693e64"),Color("6e6539")][kind]
	var mid: Color=[Color("21866f"),Color("a55a79"),Color("b88a40")][kind]
	_glow(_front,at-Vector2(0,41),141,col,.24)
	for j in range(-4,5): _leaf(at,j*.32,127-abs(j)*6,mid)
	for j in range(-2,3):
		var a := at+Vector2(j*34,-58+abs(j)*14)
		_front.draw_circle(a,52,dark,true,-1,true)
		_front.draw_circle(a-Vector2(3,8),46,mid,true,-1,true)
	for j in range(-3,4):
		_leaf(at+Vector2(j*19,10),j*.37+.19,92-abs(j)*9,dark)
	for j in range(-2,3):
		var a := at+Vector2(j*38,-53+11*abs(j)+8*cos(j*3.))
		if kind==0:
			_leaf(a+Vector2(0,24),j*.55,63,col)
			_front.draw_circle(a+Vector2(5,17),5,PAPER)
		elif kind==1:
			_front.draw_line(a,a+Vector2(0,25),PAPER,10)
			_front.draw_circle(a,21,col,true,-1,true)
			_front.draw_circle(a+Vector2(-7,-5),6,PAPER)
			_front.draw_circle(a+Vector2(10,-2),4,PAPER)
		else:
			for k in 6: _front.draw_circle(a+Vector2.from_angle(k*TAU/6)*14,9,col,true,-1,true)
			_front.draw_circle(a,11,Color("bd6328"))
			_front.draw_circle(a-Vector2(3,3),4,PAPER)
	_pill(str(i+1)+"   "+["Ferns","Caps","Blooms"][kind],at+Vector2(0,13),47,col,20)


func _overlay() -> void:
	if not visible: return
	_front.draw_set_transform(size*.5,0,Vector2.ONE*_unit)
	var edge := size*.5/_unit
	for i in 46:
		var a := Vector2((i/22.5-1.)*edge.x,edge.y+16)
		_leaf(a,.72*sin(i*3.6+age*.55),81+38*sin(i*14.8)+maxf(0.,absf(a.x)-268.)*.31,
			Color("0e253e") if i%2 else Color("155364"))
	if stage in [Stage.WATCH,Stage.GUESS,Stage.WAIT] or (stage==Stage.FOUND and time<.45):
		for i in 3: _cover(i)
	for burst in _bursts:
		var t: float=(age-burst[2])/1.56
		for i in 27:
			var dir := Vector2.from_angle(i*TAU/27.)
			var at: Vector2=burst[0]+dir*(1.-pow(1.-t,4))*float(66+(i*47)%121)+Vector2(0,t*t*119)
			_star(_front,at,11.*(1.-t)+.01,Color(PAPER if i%3==0 else burst[1],1.-t))
	var title := ""
	var sub := ""
	var button := "Replay"
	match stage:
		Stage.WATCH:
			title="Watch the "+TITLES[int(animals[index])]+"!"
			sub="Which bush will it hide in?"
		Stage.GUESS:
			title="Where did it go?"
			sub="Look for a wiggle!" if _miss>=0 else "Tap a bush or pick 1, 2 or 3"
		Stage.WAIT:
			title="A little rustle…"
			button=""
		Stage.FOUND:
			title="Found the "+TITLES[int(animals[index])]+"!"
			sub="%d of 3 friends"%count
			button="Next trail" if count<3 else ""
		Stage.PARTY:
			title="Wildlight dance!"
			sub="Tap a friend to make them twirl"
			for i in 3: _label(TITLES[int(animals[i])],Vector2((i-1)*X,132),24,COLOR[i])
			button="Play again"
		Stage.BOOK:
			title="Wildlife guide"
			sub=TRACKS[page]+"   •   %d of 12 found"%total(album)
			for i in 4:
				var id := page*4+i
				var x := (i-1.5)*210.
				if not (album&(1<<id)): _label("?",Vector2(x,4),68,COLOR[page])
				_label(TITLES[id] if album&(1<<id) else "Hidden",Vector2(x,129),22,COLOR[page])
			button="Next page"
	_label(title,Vector2(0,-211),32)
	_label(sub,Vector2(0,-171),22,COLOR[2])
	_pill("Back",Vector2(380,-209),30,PAPER)
	if button!="": _pill(button,Vector2(0,204),85,COLOR[0],24)


static func total(bits: int) -> int:
	var n := 0
	for i in 12:
		if bits&(1<<i): n+=1
	return n

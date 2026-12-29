extends Control
## Preview changes only in this viewport. The room shows the committed layout.
const TANK:=preload("res://game/home/reef_tank.gd")
const BOOK:=TANK.BOOK
const FIT:=preload("res://game/hud_fit.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const SITES:=["Left","Left center","Center","Right center","Right"]
var tank:=TANK.new()
var _stage:=SubViewportContainer.new()
var _card: Panel
var _heading:=Label.new()
var _info:=Label.new()
var _note: Label
var _lights: Button
var _feed: Button
var _save: Button
var _close:=Button.new()
var _tabs: Array[Button]=[]
var _labels: Array[Label]=[]
var _values: Array[Label]=[]
var _steps: Array[Button]=[]
var _limits: Dictionary={}
var _original: Dictionary={}
var _room: Node
var _decor:=false
var _guest:=false
var _until:=0
var _s:=1.

func _button(b: Button,title: String,action: Callable) -> void:
	add_child(b)
	b.text=title
	b.pressed.connect(action)

func _label(node: Label,color: Color) -> void:
	add_child(node)
	node.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter=MOUSE_FILTER_IGNORE
	node.modulate=color
	node.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func open(room: Node,layout: Dictionary,limits: Dictionary) -> void:
	var staged := OS.has_feature("web") and room.has_meta("connected_room")
	if staged: hide()
	_room=room
	_guest=limits.is_empty()
	_limits=limits
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop:=TextureRect.new()
	var sea:=GradientTexture2D.new()
	sea.gradient=Gradient.new()
	sea.gradient.colors=PackedColorArray([Color("#11677b"),Color("#03182c")])
	sea.fill=GradientTexture2D.FILL_RADIAL
	sea.fill_from=Vector2(.28,.38)
	sea.fill_to=Vector2(1,1)
	sea.width=64 if staged else 256
	sea.height=sea.width
	backdrop.texture=sea
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_stage)
	TANK.install_view(_stage,tank)
	if staged:
		# Match the physical tank's shader variants without adding haze or
		# altering the panel's ambient color, sun or transparent background.
		var env: Environment = room.get_world_3d().environment
		var preview := tank.get_viewport().get_camera_3d().environment
		preview.sky = env.sky
		preview.reflected_light_source = env.reflected_light_source
		preview.fog_enabled = env.fog_enabled
		preview.fog_density = 0.0
	_label(_heading,Color.WHITE)
	_label(_info,UI.FOAM)
	_heading.text="Reef aquarium" if _guest else "My reef aquarium"
	_button(_close,"Back",_room.close_modal)
	if not _guest:
		_card=Panel.new()
		_lights=Button.new()
		_feed=Button.new()
		_save=Button.new()
		_note=Label.new()
		add_child(_card)
		_card.add_theme_stylebox_override("panel",UI.box(Color("#06253d"),22,Color("#35778b"),2))
		_label(_note,UI.FOAM)
		_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_note.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		_button(_lights,"",_lamp)
		_button(_feed,"Feed fish",_snack)
		_button(_save,"Save",_submit)
		for i in 2:
			var b:=Button.new()
			_tabs.append(b)
			_button(b,["Fish","Treasures"][i],_tab.bind(i==1))
		for i in 5:
			_labels.append(Label.new())
			_values.append(Label.new())
			_label(_labels[i],Color.WHITE)
			_label(_values[i],UI.FOAM)
			for side in [-1,1]:
				var b:=Button.new()
				_steps.append(b)
				_button(b,"",_step.bind(i,side))
		_close.move_to_front()
	resized.connect(_layout)
	if staged:
		# Keep viewport creation and the first layout in separate frames.
		# A visitor can receive a newer committed layout during this wait.
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or is_queued_for_deletion(): return
		await get_tree().process_frame
		if not is_inside_tree() or is_queued_for_deletion(): return
	if _original.is_empty(): accept_layout(layout)
	show()
	if _guest: _close.grab_focus()
	else: _tabs[0].grab_focus()

func accept_layout(layout: Dictionary,message: String="") -> void:
	_original=layout.duplicate(true)
	_until=0
	tank.arrange(layout)
	_refresh(message)

func _tab(decor: bool) -> void:
	_decor=decor
	_refresh()

func _step(i: int,delta: int) -> void:
	if _guest or _until>0: return
	var next:=tank.layout.duplicate(true)
	if _decor:
		var options: Array=_limits.pieces.filter(func(id): return id==-1 or id==next.decor[i] or id not in next.decor)
		var index:=options.find(next.decor[i])
		next.decor[i]=options[posmod(index+delta,options.size())]
	else:
		next.fish[i]=clampi(int(next.fish[i])+delta,0,_limits.fish[i])
	tank.arrange(next)
	_refresh()

func _lamp() -> void:
	if _guest or _until>0: return
	var next:=tank.layout.duplicate(true)
	next.light=(int(next.light)+1)%(_limits.light+1)
	tank.arrange(next)
	_refresh()

func _snack() -> void:
	tank.feed()
	var placed: Node3D=_room.art.aquarium
	if is_instance_valid(placed): placed.feed()

func _submit() -> void:
	if _guest or _until>0 or tank.layout==_original: return
	_until=Time.get_ticks_msec()+6000
	_refresh("Saving…")
	_room.save_aquarium(tank.layout.duplicate(true))

func failed(message: String) -> void:
	_until=0
	_refresh(message)

func _process(_delta: float) -> void:
	if _until>0 and Time.get_ticks_msec()>=_until: failed("Check your connection and try again.")

func _refresh(message: String="") -> void:
	var current:=tank.layout
	var fish:=tank.fish.size()
	_info.text="%d fish    •    %d of 5 treasures    •    %s"%[fish,5-current.decor.count(-1),BOOK.LIGHTS[int(current.light)]]
	if not _guest:
		_feed.disabled=fish==0
		_lights.text="Light   ·   "+BOOK.LIGHTS[int(current.light)]
		_lights.disabled=_until>0
		_save.disabled=_until>0 or current==_original
		_close.text="Back" if current==_original or _until>0 else "Cancel"
		for i in 5:
			var count:=int(current.fish[i])
			var max_fish:=int(_limits.fish[i])
			_labels[i].text=BOOK.title(int(current.decor[i])) if _decor else BOOK.SURVEY.data.fish[i].name
			_values[i].text=SITES[i] if _decor else ("%d of %d swimming"%[count,max_fish] if max_fish else "Photo mission %d"%(i+1))
			for j in 2:
				var b:=_steps[2*i+j]
				b.text=["‹","›"][j] if _decor else ["−","+"][j]
				b.accessibility_name=("Previous " if j==0 else "Next ")+SITES[i]+" treasure" if _decor else ("Remove " if j==0 else "Add ")+_labels[i].text
				b.disabled=_until>0 or (not _decor and (count==0 if j==0 else count==max_fish))
		_note.text=message
		if message.is_empty():
			_note.text="Find more with Pockets or in Falling Cargo." if _decor else "Earn fish with Dive Shop photo missions."
		_note.modulate=UI.GOLD if not message.is_empty() else UI.FOAM
	_layout()

func _place(node: Control,x: float,y: float,w: float,h: float,fs:=16,primary:=false) -> void:
	if node is Button:
		node.begin_bulk_theme_override()
		UI.button(node,_s,primary)
		node.add_theme_color_override("font_disabled_color",Color("#6995a7"))
		node.add_theme_stylebox_override("disabled",UI.box(Color("#12374d"),roundi(14*_s)))
		node.end_bulk_theme_override()
	if node is Label or node is Button: node.add_theme_font_size_override("font_size",roundi(fs*_s))
	node.position=Vector2(x,y)*_s
	node.size=Vector2(w,h)*_s

func _layout() -> void:
	if size.x<1 or size.y<1 or _original.is_empty(): return
	var wide:=size.aspect()>1.20
	_s=minf(maxf(1.55,FIT.touch_scale(get_viewport())),minf(size.x/(814. if wide else 360.),size.y/(440. if wide else 688.)))
	var box:=size/_s
	var split:=wide and not _guest
	var w:=box.x-366 if split else box.x
	var h:=box.y if wide or _guest else box.y-392
	_place(_heading,0,6,w,33,25)
	_place(_info,0,39,w,22,14)
	var width:=minf(w-12,(h-123)*1.65)
	var height:=width/1.65
	_place(_stage,(w-width)*.5,(h-height)*.5,width,height)
	if _guest:
		_place(_close,w*.5-60,h-54,120,44,16,true)
		return
	_place(_feed,w*.5-143,h-54,116,44)
	_place(_lights,w*.5-17,h-54,160,44)
	var x:=w+4 if split else (w-350)*.5
	var y:=(box.y-383)*.5 if split else h+2
	_place(_card,x,y,350,383)
	for i in 2: _place(_tabs[i],x+12+166*i,y+10,160,42,16,_decor==(i==1))
	for i in 5:
		var top:=y+59+i*46
		_place(_steps[i*2],x+14,top,54,42,23)
		_place(_steps[i*2+1],x+282,top,54,42,23)
		_place(_labels[i],x+70,top,210,22,16)
		_place(_values[i],x+70,top+21,210,20,13)
	_place(_note,x+10,y+289,330,36,12)
	_place(_close,x+12,y+329,148,44)
	_place(_save,x+168,y+329,170,44,16,true)

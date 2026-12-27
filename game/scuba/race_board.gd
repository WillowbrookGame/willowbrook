extends CanvasLayer
## A single buoy sign-up, starting light, running order and finish card.
const UI=preload("res://game/scuba/dive_style.gd")
const RECORDS=preload("res://game/scuba/race_records.gd")
const AQUA:=Color("#64ead9")
var race: Node3D
var prompt:=Button.new()
var shade:=ColorRect.new()
var card:=Panel.new()
var heading:=Label.new()
var kicker:=Label.new()
var big:=Label.new()
var line:=Label.new()
var note:=Label.new()
var reward:=Label.new()
var first:=Button.new()
var second:=Button.new()
var cancel:=Button.new()
var lights:=Label.new()
var order:=Label.new()
var ranking:=Label.new()
var _prizes:=SubViewportContainer.new()
var _mode:=""
var _s:=1.0
var _area:=Vector2.ZERO
var _touch:=false
var _flags: Array[ColorRect]=[]

func setup(owner_race: Node3D) -> void:
	race=owner_race
	layer=6
	race.reef.hud.add_child(prompt)
	prompt.focus_mode=Control.FOCUS_NONE
	prompt.pressed.connect(race.open)
	add_child(order)
	add_child(lights)
	for tag in [order,lights]:
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.color=Color("#001225aa")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(card)
	for i in 32:
		var stripe:=ColorRect.new()
		stripe.color=AQUA if (i+i/16)%2 else UI.INK
		card.add_child(stripe)
		_flags.append(stripe)
	for item in [heading,kicker,big,line,note,reward]:
		card.add_child(item)
		item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		item.clip_text=true
	_prizes.stretch=true
	_prizes.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(_prizes)
	ranking.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	ranking.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	ranking.modulate=UI.FOAM
	card.add_child(ranking)
	for button in [first,second,cancel]:
		card.add_child(button)
		button.focus_mode=Control.FOCUS_ALL
	first.pressed.connect(func(): race.select("solo" if race.menu else "start"))
	second.pressed.connect(func(): race.select("join"))
	cancel.pressed.connect(func(): race.select("leave"))
	shade.hide()
	lights.hide()
	prompt.hide()
	order.hide()

func _fit(node: Control,rect: Rect2,s: float) -> void:
	node.position=rect.position*s
	node.size=rect.size*s

func layout(s: float,area: Vector2,touch: bool) -> void:
	_s=s
	_area=area
	_touch=touch
	UI.button(prompt,s,true)
	var py:=109 if area.x>=810 else (190 if area.x<650 else 85)
	_fit(prompt,Rect2((area.x-168)*.5,py,168,44),s)
	order.add_theme_stylebox_override("normal",UI.box(UI.GLASS,12,AQUA,1))
	order.add_theme_font_size_override("font_size",roundi(14*s))
	order.add_theme_color_override("font_color",UI.FOAM)
	lights.add_theme_stylebox_override("normal",UI.box(UI.GLASS,24,UI.GOLD,2))
	lights.add_theme_font_size_override("font_size",roundi(31*s))
	lights.add_theme_color_override("font_color",UI.GOLD)
	_fit(lights,Rect2(area.x*.5-111,maxf(100,area.y*.29),222,64),s)
	var w:=minf(428,area.x-16)
	var h:=minf(408,area.y-12)
	var k:=(h-clampf(h*.116,38,46)*3-28)/224.0
	_fit(card,Rect2((area.x-w)*.5,(area.y-h)*.5,w,h),s)
	card.add_theme_stylebox_override("panel",UI.box(Color("#062840fb"),roundi(23*s),AQUA,2))
	for i in 32:
		var ix:=i%16
		var x:=17+ix%8*8
		if ix>=8: x+=int(w)-98
		_fit(_flags[i],Rect2(x,19*k+i/16*8,8.1,8.1),s)
	var labels:=[kicker,heading,big,line,note,reward]
	var colors:=[AQUA,Color.WHITE,UI.GOLD,UI.FOAM,Color.WHITE,UI.GOLD]
	for i in labels.size():
		var tag: Label=labels[i]
		var font: int=[13,26,32,16,15,15][i]
		if w<375: font-=2
		tag.add_theme_font_size_override("font_size",roundi(font*s))
		tag.add_theme_color_override("font_color",colors[i])
		_fit(tag,Rect2(10,[9,39,79,128,158,188][i]*k,w-20,[34,39,50,29,27,28][i]*k),s)
	ranking.add_theme_font_size_override("font_size",roundi(14*s))
	for button in [first,second,cancel]: UI.button(button,s,button==first)
	_arrange_buttons()

func _arrange_buttons() -> void:
	var w:=card.size.x/_s
	var bottom:=card.size.y/_s-13
	var h:=clampf((bottom+13)*.116,38,46)
	var display:=Rect2(10,bottom-h*3-10,w-20,h*2+5)
	_fit(_prizes,display,_s)
	_fit(ranking,display,_s)
	var gap:=5
	_fit(cancel,Rect2(18,bottom-h,w-36,h),_s)
	_fit(second,Rect2(18,bottom-h*2-gap,w-36,h),_s)
	_fit(first,Rect2(18,bottom-h*(3 if second.visible else 2)-gap*(2 if second.visible else 1),w-36,h),_s)

func _show_prizes(mask: int) -> void:
	for item in _prizes.get_children():
		_prizes.remove_child(item)
		item.queue_free()
	_prizes.visible=mask>0
	if not mask: return
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	_prizes.add_child(view)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.96
	view.add_child(camera)
	camera.position=Vector3(0,1.14,5)
	camera.look_at(Vector3(0,.36,0))
	var models: Array[Node3D]=[]
	for i in 4:
		if mask&(1<<i):
			var model:=MeshInstance3D.new()
			model.mesh=preload("res://game/scuba/race_art.gd").new().trophy(i)
			view.add_child(model)
			models.append(model)
	for i in models.size(): models[i].position.x=(i-(models.size()-1)*.5)*1.06

func handle(event: InputEvent) -> bool:
	if not race.locked(): return false
	var key: bool=event is InputEventKey and event.pressed and not event.echo
	var pad: bool=event is InputEventJoypadButton and event.pressed
	if (key and event.keycode==KEY_ESCAPE) or (pad and event.button_index==JOY_BUTTON_B):
		race.select("leave")
		get_viewport().set_input_as_handled()
	elif key and event.keycode==KEY_T and first.visible and not first.disabled:
		first.pressed.emit()
		get_viewport().set_input_as_handled()
	# The viewport still delivers pointer events and focus navigation to the card.
	return true

func refresh() -> void:
	var state: Dictionary=race.run
	var mode: String="menu" if race.menu else state.phase
	var changed:=mode!=_mode
	if changed:
		if mode in ["menu","lobby","finish","count"]: race.reef.hud.hide()
		elif _mode in ["menu","lobby","finish","count"]: race.reef.hud.show()
		_prizes.hide()
		ranking.hide()
	_mode=mode
	prompt.visible=mode=="idle" and race.available()
	if prompt.visible:
		prompt.text=("" if _touch else ("Y   " if race.reef._pad_hint else "T   "))+("Join race" if state.open>0 else "Scooter race")
	shade.visible=mode in ["menu","lobby","finish"]
	lights.visible=mode=="count" or (mode=="run" and (state.ms<800 or race._turn>0))
	if lights.visible:
		lights.text=str(maxi(1,ceili(state.ms*.001))) if mode=="count" else ("TURN" if race._turn>0 else "GO!")
	order.visible=mode=="run" and not race.reef.is_book_open() and not race.reef._network_modal
	if order.visible:
		var lines:=PackedStringArray()
		if state.solo:
			lines.append("TIME TRIAL")
		else:
			lines.append("POSITION  %d / %d" % [state.rank,maxi(state.rank,state.rows.size())])
			if _area.x>=760 and _area.y>=460:
				for i in state.rows.size():
					var row: Dictionary=state.rows[i]
					lines.append("%d   %s    %s" % [i+1,String(row.nick).left(10),RECORDS.clock(row.time) if row.time else str(int(row.steps))+"/19"])
		if state.split: lines.append("Out   "+RECORDS.clock(state.split))
		elif state.solo: lines.append("Follow the gold gates")
		if _area.x<600 or _area.y<420: lines.resize(1)
		order.text="\n".join(lines)
		_fit(order,Rect2(_area.x-199 if _area.x>=600 else _area.x*.5-94,65 if _area.x>=600 else 190,187,14+lines.size()*23),_s)
	if not shade.visible: return
	first.visible=mode!="finish"
	second.visible=mode=="menu"
	cancel.text="Keep diving" if mode=="finish" else ("Back" if mode=="menu" else "Leave race")
	var busy: bool=not race._pending.is_empty()
	first.disabled=busy
	kicker.text="CURRENT VALLEY"
	if mode=="menu":
		var record: Dictionary=race.record()
		heading.text="Scooter racing"
		big.text="Best   "+RECORDS.clock(record.get("best",0))
		line.text="Two laps   ·   Out and back"
		if record.get("best",0)>0: line.text="Best laps    %s   /   %s"%[RECORDS.clock(record.out),RECORDS.clock(record.back)]
		note.text="Follow the gold gates. Auto-turn at the bay."
		reward.text="Finish for Stars and trophies" if race._message.is_empty() else race._message
		first.text="Solo time trial"
		second.disabled=busy or not race.online or state.open<0 or state.open>=6
		second.text="Start a group" if not state.open else "Join friends   ·   %d / 6"%state.open
		if state.open<0: second.text="Group race in progress"
		if not race.online: second.text="Connect to race friends"
	elif mode=="lobby":
		var count: int=state.rows.size()
		heading.text="Starting grid"
		big.text="%d / 6 racers"%count
		var names:=PackedStringArray()
		for row in state.rows: names.append(String(row.nick).left(10))
		line.text="   ·   ".join(names.slice(0,3))
		note.text="   ·   ".join(names.slice(3))
		reward.text="Invite a friend to the buoy" if count<2 else "Everyone starts together"
		first.text="Start countdown" if state.rank==1 else "Waiting for "+String(state.rows[0].nick).left(12)
		first.disabled=busy or count<2 or state.rank!=1
	else:
		var prize: Dictionary=race.receipt
		heading.text="Time trial complete" if state.solo else "Place  %d"%state.rank
		big.text=RECORDS.clock(state.ms)
		line.text="Out  %s     Back  %s"%[RECORDS.clock(state.split),RECORDS.clock(state.ms-state.split)]
		note.text="Result not saved" if prize.is_empty() else "+%d %s%s"%[prize.earned,"Star" if prize.earned==1 else "Stars","   ·   Personal best!" if prize.pb else ""]
		var cups:=PackedStringArray()
		for i in 4:
			if int(prize.get("newCups",0))&(1<<i): cups.append(RECORDS.TITLES[i])
		reward.text="   ·   ".join(cups) if not cups.is_empty() else "View trophies at the Dive Shop"
		if state.solo:
			if changed: _show_prizes(int(prize.get("newCups",0)))
			if not _prizes.visible:
				ranking.show()
				ranking.text="Personal best   "+RECORDS.clock(race.record().get("best",0))
		else:
			var leaders:=PackedStringArray()
			for i in state.rows.size():
				var rider: Dictionary=state.rows[i]
				var time:=RECORDS.clock(rider.time) if rider.time else "%d/19"%rider.steps
				var entry:="%d   %s   %s"%[i+1,String(rider.nick).left(8),time]
				if i>=3: leaders[i-3]+="      "+entry
				else: leaders.append(entry)
			ranking.show()
			ranking.text="\n".join(leaders)
	if changed:
		_arrange_buttons()
		if first.visible and not first.disabled: first.grab_focus()
		else: cancel.grab_focus()

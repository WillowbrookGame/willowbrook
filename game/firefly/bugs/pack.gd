extends RefCounted
const BUG=preload("insect.gd")
const BAG=preload("res://game/inventory/backpack.gd")
const ICON=preload("net.svg")
const CAMP=preload("res://game/firefly/camping.gd")
const GOLD=Color("ffda83")
const MINT=Color("86efd1")
const INK=Color("14283e")
var game: Node
var host: Node
var layer := ColorRect.new()
var card := PanelContainer.new()
var column := VBoxContainer.new()
var rows: Array[Button]=[]
var displays: Array[Node3D]=[]
var toast := PanelContainer.new()
var until := 0.
var separate_launcher := true
var launcher := Button.new()
var swing := Button.new()
var sneak := Button.new()
var selected := 0
var page := 0
var scale := 1.
var time := 0.


func setup(controller: Node, hud: CanvasLayer) -> void:
	game=controller
	host=game.host
	for b in [launcher,swing,sneak]:
		hud.add_child(b)
		CAMP._button(b,b==swing)
		b.focus_mode=Control.FOCUS_NONE
		b.custom_minimum_size=Vector2(112,46)
		b.size=b.custom_minimum_size
		b.hide()
	launcher.text="Backpack"
	launcher.pressed.connect(open)
	swing.text="Sweep"
	swing.pressed.connect(game.sweep)
	sneak.pressed.connect(game.greet if game.in_museum else game.tiptoe)
	hud.add_child(toast)
	toast.add_theme_stylebox_override("panel",_frame(Color("19384a"),GOLD))
	toast.hide()
	hud.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.color=Color("091627a6")
	layer.hide()
	layer.add_child(card)
	card.add_theme_stylebox_override("panel",_frame(INK,MINT))
	card.add_child(column)
	column.add_theme_constant_override("separation",9)
	if not game.in_museum: fit(host.camp._width,host.camp._scale)


func _frame(bg: Color, edge: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat=CAMP._box(bg,edge,22)
	style.content_margin_left=18
	style.content_margin_right=18
	style.content_margin_top=14
	style.content_margin_bottom=14
	return style


func fit(width: float, s: float) -> void:
	scale=s
	if not host: return
	for b in [launcher,swing,sneak]: b.scale=Vector2.ONE*s
	launcher.position=Vector2(13,134)*s
	var view: Vector2=host.get_viewport().get_visible_rect().size/s
	swing.position=Vector2(view.x*.5+4,view.y-68)*s
	sneak.position=Vector2(view.x*.5-116,view.y-68)*s
	if width<540:
		swing.position=Vector2(view.x-124,140)*s
		sneak.position=Vector2(13,188)*s
	if game.in_museum: sneak.position=Vector2(13,188)*s
	if layer.visible: _center.call_deferred()


func _label(parent: Control, text: String, size := 17, color := Color("fff1d3")) -> Label:
	var label := Label.new()
	label.text=text
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_size_override("font_size",size)
	parent.add_child(label)
	return label


func _reset(parent: Node) -> void:
	for c in parent.get_children():
		parent.remove_child(c)
		c.queue_free()


func _begin(title: String, hint := "") -> void:
	dismiss()
	host.set_zone_modal(true)
	layer.show()
	_reset(column)
	rows.clear()
	_label(column,title,25,GOLD)
	if hint!="": _label(column,hint,16)
	_center.call_deferred()


func _button(text: String, fn: Callable, gold := false) -> Button:
	var b := Button.new()
	CAMP._button(b,gold)
	b.text=text
	b.custom_minimum_size=Vector2(332,48)
	b.pressed.connect(fn)
	column.add_child(b)
	rows.append(b)
	b.focus_entered.connect(func():selected=rows.find(b))
	return b


func _center() -> void:
	if not layer.visible: return
	card.reset_size()
	var s := minf(scale,minf((layer.size.x-12)/card.size.x,(layer.size.y-12)/card.size.y))
	card.scale=Vector2.ONE*s
	card.position=(layer.size-card.size*s)*.5
	for b in rows:
		if not b.disabled:
			b.grab_focus()
			break


func close() -> void:
	layer.hide()
	host.set_zone_modal(false)
	rows.clear()
	_reset(column)


func _act(op: String, fields := {}) -> void:
	close()
	game.request(op,fields)


func open() -> void:
	if not layer.visible and host._world_input_blocked(): return
	var profile := BAG.for_world(host.get_tree(),host.profile)
	var list := PackedStringArray()
	if profile:
		var bag: Dictionary=profile.snapshot().backpack
		for k in bag.items:
			list.append(BAG.CATALOG[k].name+("  ×%d"%bag.items[k] if bag.items[k]>1 else ""))
	_begin("Backpack","Visit collection  •  Saves for this visit" if game.guest else ("Moonwater Museum" if game.in_museum else "Firefly Woods   /   Gear"))
	var slot := _button("Bug Net    •    "+("In hand" if game.out else "Packed") if game.owned else "Bug Net    •    Find at camp",_gear)
	slot.icon=ICON
	slot.toggle_mode=true
	slot.button_pressed=game.out
	if game.out:
		slot.add_theme_stylebox_override("pressed",_frame(Color("286456"),MINT))
		slot.add_theme_color_override("font_pressed_color",MINT)
		slot.add_theme_color_override("font_hover_pressed_color",MINT)
	_button("Bug Case    •    %d"%game.items.size(),guide,true)
	if game.room:
		if not game.gallery.residents.is_empty(): _button("Find a resident",finder)
		if game.room==game.me and game.in_museum and not game.native:
			_button("Visitors    •    "+("Open" if game.visitors else "Closed"),_visitors)
		_button("Back to lobby",_act.bind("exit"))
		if game.greeting()!="": _button(game.greeting(),game.greet,true)
	_label(column,"Supplies    %d / 12"%list.size(),16,MINT)
	if list.size(): _label(column,"   •   ".join(list),14)
	_button("Close",close)


func _visitors() -> void:
	_begin("Garden visitors","Visitors will return to the lobby." if game.visitors else "Friends can visit even when you're away.")
	_button("Close my garden" if game.visitors else "Open my garden",_act.bind("visitors",{"open":not game.visitors}),true)
	_button("Back",open)


func _gear() -> void:
	_begin("Bug Net","Pick it up beside the orange tent." if not game.owned else "Hold still when the leaves start to shake.")
	if game.owned and not game.room and not game.in_museum:
		_button("Put Away" if game.out else "Equip",_act.bind("stow" if game.out else "draw"),true).icon=ICON
	elif game.room or game.in_museum: _label(column,"Nets rest in the museum.")
	_button("Back",open)


func guide(start := 0) -> void:
	var known := []
	for k in BUG.BOOK.data.species.size():
		if game.counts[k]>0: known.append(k)
	_begin("Bug Case","%d / %d discovered    •    %d in your collection"%[known.size(),game.counts.size(),game.items.size()])
	for i in range(start,mini(start+5,known.size())):
		var k: int=known[i]
		var entry: Dictionary=BUG.BOOK.data.species[k]
		_button(entry.name+"    •    "+str(game.counts[k]),species.bind(k,0),entry.rare)
	if start: _button("Previous",guide.bind(start-5))
	if start+5<known.size(): _button("Next",guide.bind(start+5))
	if known.is_empty(): _label(column,"Face a bug and sweep when the rim glows.",15,MINT)
	_button("Back",open)


func species(k: int, index: int) -> void:
	var stack: Array=game.items.filter(func(b):return int(b.kind)==k)
	var resident_count := stack.filter(func(b):return b.home).size()
	_begin(BUG.BOOK.data.species[k].name,"%d caught   •   %d living in your room"%[game.counts[k],resident_count])
	if game.room==game.me and resident_count==4 and stack.size()>resident_count:
		_label(column,"Pick a bug marked Case to swap.",15,GOLD)
	var entry: Dictionary=BUG.BOOK.data.species[k]
	var habitat: String=preload("rules.gd").SITES.data.habitats[int(entry.habitat)]
	_label(column,("Rare   •   " if entry.rare else "")+habitat,16,MINT)
	for note in [entry.wild,entry.home]:
		var line := _label(column,note,15)
		line.custom_minimum_size.x=326.
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var start := clampi(index,0,maxi(stack.size()-1,0))
	for i in range(start,mini(start+5,stack.size())):
		var o: Dictionary=stack[i]
		var b := _button("%02d    %s    /    %s"%[i+1,BUG.color_name(o),"Room" if o.home else "Case"],detail.bind(o,index))
		b.add_theme_color_override("font_color",BUG.paint(o).lightened(.42))
	if index>0: _button("Previous",species.bind(k,index-5))
	if stack.size()>index+5: _button("Next",species.bind(k,index+5))
	var page: int=game.counts.slice(0,k).filter(func(n):return n>0).size()
	_button("Back",guide.bind(page-page%5))


func _display(parent: Control, item: Dictionary, size: int) -> void:
	var image := SubViewportContainer.new()
	parent.add_child(image)
	image.custom_minimum_size=Vector2(size,size)
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	viewport.size=Vector2i(size,size)
	image.add_child(viewport)
	var lens := Camera3D.new()
	viewport.add_child(lens)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.size=1.47 if item.kind>=3 else (1.21 if item.kind==2 else 1.02)
	lens.position=Vector3(.72,1.24,1.35)
	lens.look_at(Vector3.ZERO)
	var light := DirectionalLight3D.new()
	viewport.add_child(light)
	light.rotation_degrees=Vector3(-58,24,0)
	var bug := BUG.new()
	viewport.add_child(bug)
	bug.form(item)
	displays.append(bug)


func detail(o: Dictionary, index: int) -> void:
	_begin(BUG.color_name(o),BUG.title(o))
	var center := CenterContainer.new()
	column.add_child(center)
	_display(center,o,148)
	if game.room==game.me:
		if o.home:
			_button("Find in garden",_track.bind(o.id),true)
			if o.get("portrait",false): _label(column,"On my garden door",15,MINT)
			else: _button("Put on my garden door",_act.bind("portrait",{"id":o.id}))
			_button("Return to Case",_act.bind("return",{"id":o.id}))
		else:
			var here: Array=game.items.filter(func(b):return b.kind==o.kind and b.home)
			if here.size()<4: _button("Move into room",_act.bind("place",{"id":o.id}),true)
			else: _button("Choose a swap",swap.bind(o,here),true)
			_button("Release outdoors",confirm.bind(o,index))
	else: _label(column,"Visit your own room to move or release.",15,MINT)
	_button("Back",species.bind(int(o.kind),index))


func swap(o: Dictionary, here: Array) -> void:
	_begin("Four already live here","Pick one to return to your Bug Case.")
	for i in here.size():
		var current: Dictionary=here[i]
		_button("%d   •   %s"%[i+1,BUG.color_name(current)],compare.bind(o,current,here))
	_button("Keep in Case",close)


func compare(o: Dictionary, resident: Dictionary, here: Array) -> void:
	_begin("Swap these two?","Into room                        Into case")
	var row := HBoxContainer.new()
	column.add_child(row)
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	for item in [o,resident]:
		var cell := VBoxContainer.new()
		row.add_child(cell)
		_display(cell,item,164)
		_label(cell,BUG.color_name(item),16,MINT)
	_button("Swap",_act.bind("place",{"id":o.id,"swap":resident.id}),true)
	_button("Back",swap.bind(o,here))


func confirm(o: Dictionary, index: int) -> void:
	_begin("Release this bug?",BUG.color_name(o)+"  •  "+BUG.title(o))
	var center := CenterContainer.new()
	column.add_child(center)
	_display(center,o,166)
	_label(column,"You keep the discovery. The bug flies free.",15,MINT)
	_button("Keep",detail.bind(o,index))
	_button("Release",_act.bind("release",{"id":o.id,"confirm":o.id}))


func _track(key: String) -> void:
	close()
	game.gallery.tracking=key
	if key!="": host.badge.say("Follow the gold lights.",2.6)


func finder(index := 0, invite := false) -> void:
	var keys: Array=game.gallery.residents.keys()
	if invite: _begin("Hold out a hand","Pick a bug to visit you for a moment.")
	else: _begin("Find a resident","Follow the lights to a favorite")
	for i in range(index,mini(index+5,keys.size())):
		var r: Dictionary=game.gallery.residents[keys[i]]
		var known: bool=game.counts[int(r.item.kind)]>0
		var where: String=BUG.title(r.item) if known else game.gallery.GARDENS[r.bed]
		var choose := _act.bind("hand",{"id":keys[i]}) if invite else _track.bind(keys[i])
		var busy: bool=invite and game.gallery.visits.guests.has(keys[i])
		var b := _button("%02d   %s   •   %s"%[i+1,BUG.color_name(r.item),"Visiting" if busy else where],choose)
		b.disabled=busy
		b.add_theme_color_override("font_color",r.color.lightened(.49))
	if index: _button("Previous",finder.bind(index-5,invite))
	if index+5<keys.size(): _button("Next",finder.bind(index+5,invite))
	if not invite and game.gallery.tracking!="": _button("Stop following",_track.bind(""))
	_button("Close",close)


func _garden_row(title: String, rank: int, total: int, caught: int) -> String:
	var prefix := "#%d   "%rank if rank>0 else ""
	var label := prefix+title+"    •    %d "%total+("resident" if total==1 else "residents")
	if total==int(BUG.BOOK.data.museum.capacity): label+="    •    %d caught"%caught
	return label


func doors(index := 0) -> void:
	var total := 0
	for item in game.items:
		if item.home: total+=1
	var own := "My garden"
	if total>0:
		var caught := 0
		for count in game.counts: caught+=int(count)
		own=_garden_row(own,game.garden_rank,total,caught)
	_begin("Guest book","Choose a garden to visit")
	if not game.doors.is_empty():
		_label(column,"Most residents first. At %d, total catches break ties."%BUG.BOOK.data.museum.capacity,14,MINT)
	_button(own,_act.bind("enter",{"owner":game.me}),true)
	for i in range(index,mini(index+5,game.doors.size())):
		var d: Dictionary=game.doors[i]
		var label := _garden_row(d.name,int(d.get("rank",0)),int(d.total),int(d.get("caught",0)))
		_button(label,_act.bind("enter",{"owner":d.owner}))
	if index: _button("Previous",doors.bind(index-5))
	if index+5<game.doors.size(): _button("Next",doors.bind(index+5))
	_button("Back",close)


func dismiss() -> void:
	toast.hide()
	_reset(toast)


func reveal(item: Dictionary) -> void:
	dismiss()
	var row := HBoxContainer.new()
	toast.add_child(row)
	_display(row,item,128)
	var info := VBoxContainer.new()
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	_label(info,"New discovery!" if game.counts[int(item.kind)]==1 else "Added to Bug Case",16,MINT)
	_label(info,BUG.title(item),19,GOLD)
	_label(info,BUG.color_name(item))
	var x := Button.new()
	x.text="Close"
	x.focus_mode=Control.FOCUS_NONE
	x.pressed.connect(dismiss)
	info.add_child(x)
	toast.show()
	until=time+3.6
	host.badge.say("",.1)
	host.sound.play([7,12,16,19],.11)


func input(event: InputEvent) -> bool:
	var k:int=event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
	var j:int=event.button_index if event is InputEventJoypadButton and event.pressed else JOY_BUTTON_INVALID
	if toast.visible and (k==KEY_ESCAPE or j==JOY_BUTTON_B):
		dismiss()
		return true
	if layer.visible:
		if k in [KEY_ESCAPE,KEY_I] or j==JOY_BUTTON_B: close()
		elif rows.size() and (k in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT] or j in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]):
			var step := -1 if k in [KEY_UP,KEY_LEFT] or j in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP] else 1
			for i in rows.size():
				selected=posmod(selected+step,rows.size())
				if not rows[selected].disabled: break
			rows[selected].grab_focus()
		elif rows.size() and (k in [KEY_ENTER,KEY_SPACE] or j in [JOY_BUTTON_X,JOY_BUTTON_A]):
			if selected>=0 and selected<rows.size() and not rows[selected].disabled: rows[selected].pressed.emit()
		else: return false
		return true
	if host._world_input_blocked(): return false
	if game.room and (k==KEY_H or j==JOY_BUTTON_LEFT_SHOULDER):
		game.greet()
		return true
	if k==KEY_I:
		open()
		return true
	if (game.room or game.in_museum) and (k==KEY_F or j==JOY_BUTTON_Y):
		open()
		return true
	if game.out and not game.room:
		if k==KEY_G:
			game.sweep()
			return true
		if k==KEY_SHIFT or j==JOY_BUTTON_LEFT_SHOULDER:
			game.tiptoe()
			return true
	return false


func tick(dt: float) -> void:
	time+=dt
	# In River Valley, Woods opens the backpack. Net controls stay independent.
	var available: bool=game.online and not host._world_input_blocked()
	launcher.visible=separate_launcher and available
	swing.visible=available and game.can_swing()
	if game.in_museum:
		sneak.text=game.greeting()
		sneak.visible=available and sneak.text!=""
	else:
		sneak.visible=available and game.out and not game.room and host.camp.pose()==""
		sneak.text="Walk" if game.slow else "Tiptoe"
	for i in range(displays.size()-1,-1,-1):
		if not is_instance_valid(displays[i]):
			displays.remove_at(i)
			continue
		var bug: Node3D=displays[i]
		bug.animate(dt,0.,.25,true)
		bug.rotation.y=.72*sin(time*1.9)
	if toast.visible:
		var dims: Vector2=host.get_viewport().get_visible_rect().size
		toast.reset_size()
		toast.scale=Vector2.ONE*minf(scale,(dims.x-14)/toast.size.x)
		toast.position=Vector2((dims.x-toast.size.x*toast.scale.x)*.5,10)
		if time>=until: dismiss()

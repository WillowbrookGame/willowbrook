extends Node3D
## A personal puzzle in the shared reef. Only geometry leaves with a sector.
const LOG:=preload("res://game/scuba/city_log.gd")
const SITE:=preload("res://game/scuba/city_site.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const BLOCKS:=[Rect2(-111,-108,50,19),Rect2(-108,-128,46,26),Rect2(-115,-175,57,49),
	Rect2(-115,-181,104,23),Rect2(-115,-169,61,76),Rect2(-158,-226,168,152)]
const RIDGE:=Vector3(-46,-6,-73)
const CROSSING:=Vector3(-51,-7,-87)
const ARCH:=Vector3(-84,-17,-92)
const SEA_GATE:=Vector3(-48,-21,-166)
var reef: Node3D
var account: Node
var blocks: Array[Node3D]=[]
var sites: Array[SITE]=[]
var panel:=preload("res://game/scuba/city_panel.gd").new()
var outer:=Button.new()
var inner:=Button.new()
var record:=0
var mask:=0
var selected:=-1
var pending:=false
var inside:=false
var framing:=0.0
var reveal:=0.0
var _awakening:=0.0
var _touch:=false
var _wait:=0.0
var _cool:=0.0
var _sound:=AudioStreamPlayer.new()
var _fade:=ColorRect.new()
var _returning:=false
var _last_action:=-1

func setup(scene: Node3D,session: Node) -> void:
	name="SunkenCity"
	reef=scene
	account=session
	reef.add_child(self)
	if account!=null and account.has_signal("seal_reply"): account.seal_reply.connect(_reply)
	blocks.resize(BLOCKS.size())
	sites.resize(4)
	_sync(false)
	var stream: RefCounted=reef.art.stream
	for i in blocks.size():
		stream.add("City"+str(i),BLOCKS[i],_block.bind(i),"res://game/scuba/reef_kit/city-%d.res"%i,
			stream.ROCK,_drop_block.bind(i))
	for i in sites.size():
		var p:=LOG.site(i)
		stream.add("Seal"+str(i),Rect2(p.x-4,p.z-4,8,8),_build.bind(i),"res://game/scuba/reef_kit/city-site-%d.res"%i,
			stream.GARDEN if i==3 else stream.LIFE,_drop_site.bind(i))
	add_child(_sound)
	_sound.stream=reef.caverns._turn_sound.stream
	_sound.volume_db=-11
	reef.hud.add_child(panel)
	for b in [outer,inner]:
		b.focus_mode=Control.FOCUS_NONE
		reef.hud.add_child(b)
		b.hide()
	outer.pressed.connect(act.bind(0))
	inner.pressed.connect(act.bind(1))
	_fade.color=Color("#a3fff2")
	_fade.modulate.a=0
	_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	reef.hud.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.hide()

func _block(asset: Resource,i: int) -> Node3D:
	blocks[i]=asset.build(self,mask==15)
	return blocks[i]

func _drop_block(i: int) -> void:
	blocks[i]=null

func _build(asset: Resource,i: int) -> Node3D:
	var site:=SITE.new()
	sites[i]=site
	add_child(site)
	site.setup(i,asset)
	site.display(record,false)
	return site

func _drop_site(i: int) -> void:
	sites[i]=null

func layout(s: float,area: Vector2,touch: bool,row: float) -> void:
	_touch=touch
	panel.layout(s,area)
	for i in 2:
		var b:=inner if i else outer
		UI.button(b,s,i==1)
		b.size=Vector2(111,44)*s
		b.position=Vector2(12+117*i,row+(100 if touch else 50))*s

func _read() -> int:
	if account!=null: return int(account.city_log) if account.get("admitted") and account.get("city_log")!=null else 0
	return reef._profile.snapshot().get("city_log",0) if reef._profile!=null else 0

func _sync(animate: bool) -> void:
	var old:=mask
	var previous:=record
	record=_read()
	mask=LOG.prizes(record)
	for i in sites.size():
		if sites[i]!=null and (i==3 or not animate or LOG.rings(previous,i)!=LOG.rings(record,i)):
			sites[i].display(record,animate)
	if (old==15)!=(mask==15):
		for block in blocks:
			if block!=null and block.has_node("Windows"): block.get_node("Windows").visible=mask==15
	if not animate: return
	if old!=15 and mask==15:
		_cool=3.3
		_awakening=4.4
	if _sound.stream:
		_sound.pitch_scale=1.3 if mask!=old else .67
		_sound.play()
	for i in 4:
		if mask&~old&(1<<i):
			var title: String="Guardian awake!" if i==3 else LOG.TITLES[i]+" earned"
			_banner(title+"   ·   +%d Stars"%int(LOG.RULES.data.sites[i].stars))
			break

func _banner(message: String) -> void:
	reef.treasure_banner.text=message
	reef.treasure_banner.add_theme_color_override("font_color",UI.GOLD)
	reef._banner_time=3.4
	reef.treasure_banner.show()

func _reply(ok: bool) -> void:
	if not pending: return
	pending=false
	_sync(ok)
	if not ok: _banner("Turn missed. Move closer and retry.")

func _free() -> bool:
	return not reef.nursery.riding and not reef.valley.riding and not reef.canyon.ride.riding and not reef.cargo.towing and not _returning

func can_act() -> bool:
	if not _free() or selected<0: return false
	return mask>=7 if selected==3 else not (mask&(1<<selected))

func act(button: int) -> void:
	if not reef.swim_controls_active() or not can_act() or pending or _cool>0: return
	if reef.diver.position.distance_to(LOG.site(selected))>LOG.RULES.data.reach: return
	if selected==3 and button!=1: return
	if mask==15:
		_returning=true
		_fade.show()
		var trip:=create_tween()
		trip.tween_property(_fade,"modulate:a",1.0,.45)
		trip.tween_callback(_surface)
		trip.tween_property(_fade,"modulate:a",0.0,.74)
		trip.tween_callback(_arrive)
		return
	_cool=.21
	pending=true
	_wait=5
	if account!=null:
		if not account.turn_seal(record,selected,button): _reply(false)
	else: _reply(LOG.save(reef._profile,record,selected,button))

func _surface() -> void:
	reef.diver.position=reef.spawn_position
	reef.diver.velocity=Vector3.ZERO
	var d: Vector3=reef.boarding.ladder.global_position-reef.diver.global_position
	reef._yaw=atan2(-d.x,-d.z)
	reef._pitch=.12
	reef.avatar.rotation.y=reef._yaw+PI
	framing=0
	reef.art.stream.update(reef.diver.position,true)
	reef._update_camera(0)

func _arrive() -> void:
	_returning=false
	_fade.hide()
	_banner("Home current   ·   Back at the boat")

func entrance(p: Vector3) -> Vector3:
	if p.z< -148:
		if p.z> -160 and p.x> -46: return Vector3(-29,-14,-166)
		return SEA_GATE
	if p.z> -76: return RIDGE if p.z> -70 or p.x> -41 else CROSSING
	if p.x> -55 and p.z> -88: return CROSSING if p.z> -81 or p.x> -47 else ARCH
	return ARCH

func home(p: Vector3) -> Vector3:
	if p.z< -88 or p.x< -55: return CROSSING
	return RIDGE

func bearing() -> Dictionary:
	if not inside or can_act(): return {}
	var p: Vector3=reef.diver.position
	if p.x> -47 and p.z< -154 and p.z>=-177: return {"point":entrance(p),"label":"Sea gate"}
	if p.x> -75 and p.z> -99: return {"point":ARCH,"label":"Sun gate"}
	var best:=INF
	var next:=3
	for i in 3:
		if mask&(1<<i): continue
		var d:=p.distance_squared_to(LOG.site(i))
		if d<best:
			best=d
			next=i
	var label: String=LOG.TASKS[next] if mask<15 else "Home current"
	return {"label":label,"point":LOG.site(next)}

func status() -> String:
	if selected>=0 and not _free(): return "Swim freely to use the shrine"
	if mask==15 and reef.nursery.step<4: return "Beacon lit   ·   Find the nursery"
	if mask==15: return "Beacon lit   ·   Ride the current home"
	if mask==7: return "Light the beacon to wake the guardian"
	var count: int=(mask&1)+((mask>>1)&1)+((mask>>2)&1)
	return "Align the carvings   ·   %d / 3"%count

func update(dt: float,blocked: bool) -> void:
	_cool=maxf(0,_cool-dt)
	if pending:
		_wait-=dt
		if _wait<=0: _reply(false)
	if account!=null and not pending and record!=_read(): _sync(false)
	var p: Vector3=reef.diver.position
	var was_inside:=inside
	inside=(p.x< -58 and p.z<=-78) or (p.x<=0 and p.z< -154) or (p.z< -81 and p.x< -47 and reef.caverns.current<0)
	selected=-1
	if inside:
		for i in 4:
			if sites[i]!=null and p.distance_to(LOG.site(i))<=LOG.RULES.data.reach:
				selected=i
				break
	var active:=can_act()
	_awakening=maxf(0,_awakening-dt)
	# Show the first wingbeat above the altar. Swimming away cancels the view.
	if selected!=3 or blocked: _awakening=0
	reveal=lerpf(reveal,smoothstep(0,1,_awakening),1-exp(-dt*3.6))
	framing=lerpf(framing,1.0 if active else 0.0,1-exp(-dt*5))
	var action:=selected if active else -1
	if action!=_last_action or inside!=was_inside:
		_last_action=action
		reef._layout()
	inner.visible=active and not blocked
	outer.visible=inner.visible and selected<3
	panel.visible=outer.visible
	if inside and _free() and not blocked: reef.cargo.button.hide()
	if not inner.visible: return
	reef.cargo.signal_button.hide()
	if panel.visible: panel.track(selected,record)
	outer.text="Outer" if _touch else "B   Outer" if reef._pad_hint else "Q   Outer"
	var title:="Inner" if selected<3 else "Light" if mask==7 else "To boat"
	inner.text=("" if _touch else "X   " if reef._pad_hint else "E   ")+title
	outer.disabled=pending
	inner.disabled=pending or (mask==15 and _cool>0)

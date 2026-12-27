extends Control
## Screen-space guidance works even if the diver has the camera pointed away.
const UI := preload("res://game/scuba/dive_style.gd")
var cargo: Node3D
var panel := UI.box(UI.INK,14,UI.GOLD,1)
var friend_panel := UI.box(UI.INK,14,UI.FOAM,1)
var _tick := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(dt: float) -> void:
	_tick -= dt
	if _tick <= 0:
		_tick = .04
		queue_redraw()

func _draw_bloom(reef: Node3D) -> void:
	var night: Node3D=reef.night
	var s: float=reef.sonar.factor
	var area:=size/s
	var center:=Vector2(area.x-74,128)
	if area.y<485 or area.x<540: center=Vector2(area.x*.5,area.y-76)
	var r:=39.0
	var v: Vector3=reef.diver.position-night.LOG.site(night.near)
	var delta:=Vector2(v.x,v.z).rotated(reef._yaw)
	var point: Vector2=center+delta.limit_length(6.35)*(r/4.4)
	var c: Color=night.LOG.COLORS[night.near]
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*s)
	draw_circle(center,59,Color("#041629cd"))
	draw_circle(center,r,c,false,1.6,true)
	draw_circle(center,6,c)
	if absf(night.arc)>.012:
		draw_arc(center,r,delta.angle()-night.arc,delta.angle(),56,UI.GOLD,4.5,true)
	draw_circle(point,6.2,UI.INK)
	draw_circle(point,4.5,Color.WHITE)

func _draw() -> void:
	var reef: Node3D = cargo.reef
	if reef.is_book_open() or reef._network_modal or reef._changing: return
	if reef.sub.aboard: return
	if reef.sub.inside and not cargo.towing:
		var sub: Dictionary=reef.sub.target()
		if not sub.is_empty(): _draw_cue(sub,false)
		return
	if reef.storm.job>=0: return
	if not reef.sonar.enabled and not cargo.tracking:
		var otter: Dictionary=reef.theft.target()
		if not otter.is_empty() and reef.diver.position.distance_to(otter.point)<24 and reef.theft._free():
			_draw_cue(otter,false)
			return
		var drop: Dictionary=reef.storm.target()
		if not drop.is_empty() and reef.diver.position.distance_to(drop.point)<16:
			_draw_cue(drop,false)
			return
	if reef.theft.active: return
	var cue: Dictionary = cargo.bearing()
	var ping: Dictionary = cargo.state.get("ping",{})
	if not ping.is_empty() and ping.id != cargo.state.viewer and not cue.get("postcard",false):
		_draw_cue({"label":"Friend", "point":Vector3(ping.x,ping.y,ping.z)},true)
	if reef.night!=null and reef.night._swimming() and not cargo.tracking:
		if reef.night.near>=0:
			_draw_bloom(reef)
			return
		var next: int=reef.night.nearest(reef.diver.position)
		if next>=0 and not reef.sonar.enabled and reef.diver.position.distance_to(reef.night.LOG.site(next))<24:
			_draw_cue({"point":reef.night.LOG.site(next),"label":reef.night.LOG.TITLES[next]},false)
			return
	if reef.deep.inside and not cargo.towing:
		var deep: Dictionary=reef.deep.bearing()
		if not deep.is_empty(): _draw_cue(deep,false)
		return
	var nursery: Dictionary=reef.nursery.bearing()
	if not nursery.is_empty():
		_draw_cue(nursery,false)
		return
	if reef.nursery.riding or (reef.nursery.inside and reef.city.mask==15): return
	if reef.caverns.current>=0 and not cargo.towing:
		var light: Dictionary=reef.caverns.bearing()
		if not light.is_empty(): _draw_cue(light,false)
		return
	if reef.city.inside and not cargo.towing:
		var city: Dictionary=reef.city.bearing()
		if not city.is_empty(): _draw_cue(city,false)
		return
	var canyon: Dictionary=reef.canyon.bearing()
	if not canyon.is_empty():
		_draw_cue(canyon,false)
		return
	if reef.canyon.ride.riding or reef.canyon._inside: return
	if reef.valley.riding:
		var gate: Dictionary=reef.valley.bearing()
		if not gate.is_empty(): _draw_cue(gate,false)
		return
	if reef.rescue.button.visible and not reef.rescue._escorting() and not cargo.towing: return
	if cue.is_empty(): cue = reef.kingdom.bearing()
	if cue.is_empty(): cue = reef.rescue.bearing()
	if cue.is_empty(): return
	_draw_cue(cue,false)

func _draw_cue(cue: Dictionary, friend: bool) -> void:
	var reef: Node3D = cargo.reef
	var s: float = cargo._s
	var area := size/s
	var point := Vector2(area.x*.5, area.y*.36)
	if cue.get("postcard",false):
		point.y = maxf(112,area.y*.25)
		if area.x < 760: point.y = maxf(164,point.y)
	var direction := Vector2.ZERO
	var label: String = cue.label
	var arrived := not cue.has("point")
	if not arrived:
		var camera: Camera3D = reef.camera
		var view := camera.to_local(cue.point)
		var projected := camera.unproject_position(cue.point)/s if view.z < -.15 else area*.5 + Vector2(-area.x if view.x<0 else area.x,clampf(-view.y*25,-area.y,area.y))
		var left := 112.0
		var top := 213.0 if area.x < 760 else 119.0
		var bottom := area.y - (177.0 if cargo._touch else 102.0)
		if bottom < top:
			top = area.y*.55
			bottom = top
		var lift := 122.0 if not cargo.towing and reef.diver.position.distance_to(cue.point) < 7 else 64.0
		point = (projected - Vector2(0,lift)).clamp(Vector2(left,top), Vector2(area.x-left,bottom))
		if reef.city.inside and not friend and area.x>=760 and absf(point.x-area.x*.5)<160:
			point.y=minf(point.y,area.y*.34)
		if point.x > area.x-206:
			point.y = minf(point.y,reef.rise.position.y/s-32)
		if point.x < 325 and point.y < 194 and area.x>760: point.y = 194
		if friend:
			if area.x >= 760:
				point.x = maxf(point.x,393)
				point.y = 73
			else:
				point.y = 202
		elif area.x < 760 and not cargo.state.get("ping",{}).is_empty():
			point.y = maxf(point.y,250)
		for control: Control in [reef.deep.action,reef.nursery.panel,reef.nursery.action,reef.city.panel,reef.city.outer,reef.city.inner,reef.caverns.panel,reef.caverns.left,reef.caverns.right,reef.canyon.meter,reef.canyon.ability,reef.canyon.action,cargo.encounter.meter,cargo.encounter.button,reef.rescue.meter,reef.rescue.button,reef.kingdom.meter,reef.kingdom.button]:
			if not control.visible: continue
			var obstacle := Rect2(control.position/s,control.size/s).grow_individual(99,22,99,22)
			if obstacle.has_point(point):
				point.y = obstacle.end.y if obstacle.end.y<area.y-32 else obstacle.position.y
		direction = point.direction_to(projected)
		var delta: Vector3 = cue.point - reef.diver.position
		var up_down := "↑" if delta.y>1.8 else ("↓" if delta.y < -1.8 else "·")
		label += "  %s  %d m" % [up_down,roundi(delta.length())]
	var half := Vector2(99,17)
	draw_set_transform(point*s,0,Vector2.ONE*s)
	if cue.get("postcard",false):
		_postcard()
	if not arrived:
		var edge := direction/maxf(.001,maxf(absf(direction.x)/half.x,absf(direction.y)/half.y))
		var normal := direction.orthogonal()*6
		draw_colored_polygon([edge+normal,edge-normal,edge+direction*12],UI.GOLD)
	draw_style_box(friend_panel if friend else panel,Rect2(-half,half*2))
	draw_string(ThemeDB.fallback_font,Vector2(-half.x,5.5),label,HORIZONTAL_ALIGNMENT_CENTER,half.x*2,15,UI.FOAM if friend else UI.GOLD)

func _postcard() -> void:
	draw_rect(Rect2(-97,8,194,121),Color("#fff1c7"))
	draw_rect(Rect2(-91,15,182,86),Color("#1aa5b3"))
	draw_colored_polygon([Vector2(-91,87),Vector2(-65,44),Vector2(-30,27),Vector2(38,31),
		Vector2(62,48),Vector2(91,92),Vector2(91,101),Vector2(-91,101)],Color("#3d6186"))
	draw_circle(Vector2(0,70),32,Color("#112c5c"))
	draw_colored_polygon([Vector2(-91,84),Vector2(0,76),Vector2(91,84),Vector2(91,102),Vector2(-91,102)],Color("#26949e"))
	for side in [-1,1]:
		for i in 4:
			var base := Vector2(side*(30+10*i),88+i*2)
			var tip := base + Vector2(side*(i-1)*5,-26-(i%3)*10)
			draw_colored_polygon([base+Vector2(-8,0),tip,base],Color("#b096fc"))
			draw_colored_polygon([base,tip,base+Vector2(8,0)],Color("#87fff2"))
	for i in 5: draw_circle(Vector2(sin(i*1.1)*9,80+i*4),2,UI.GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(-96,121),"Crystal Caverns",HORIZONTAL_ALIGNMENT_CENTER,192,15,UI.INK)

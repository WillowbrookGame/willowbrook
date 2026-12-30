extends Control
## Camera-relative bearings for the return boat, rings and treasure.
const UI = preload("res://game/scuba/dive_style.gd")
var reef: Node3D
var factor := 1.0
var enabled := false:
	set(value):
		enabled = value
		visible = value
		set_process(value)
var _tick := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	enabled = false

func _process(delta: float) -> void:
	visible = enabled and not reef._network_modal and not reef.is_book_open()
	if not visible: return
	_tick -= delta
	if _tick <= 0.0:
		_tick = .05
		queue_redraw()

func _draw() -> void:
	var area := size / factor
	var from: Vector3 = reef.diver.position
	var nearest: Node3D
	var best := INF
	for item: Dictionary in reef.treasures.items:
		if not item.found:
			var dist := from.distance_squared_to(item.node.position)
			if dist < best:
				best = dist
				nearest = item.node
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE*factor)
	var tags: Array[Rect2] = []
	if reef.sub.aboard: return
	if not reef.boarding.in_reach():
		var home := home_target(from)
		var name := ("Ladder" if reef.get("platform") else "Boat") if home.is_equal_approx(reef.boarding.ladder.global_position) else "Exit"
		tags.append(_mark(home,name,Color("#ffbd99"),area,tags,1.5))
	if reef.sub.inside: return
	var salvage: Dictionary=reef.storm.target()
	if salvage.is_empty(): salvage=reef.theft.target()
	if not salvage.is_empty():
		tags.append(_mark(salvage.point,salvage.label,UI.GOLD,area,tags,1.5))
	if reef.sub.event.get("id")=="kestrel" and not reef.valley.race.active() and not reef.city.inside and not reef.deep.inside and reef.caverns.current<0:
		var contact: Vector3=reef.sub.ship.origin if from.x>105 else reef.sub.GATE
		var label: String="Signal" if from.x<93 else "Kestrel"
		tags.append(_mark(contact,label,UI.GOLD,area,tags))
	var guiding_to_deep:=false
	if reef.night!=null and not reef.valley.race.active():
		var i: int=reef.night.nearest(from)
		if i>=0:
			var dest: Vector3=reef.night.LOG.site(i)
			var name: String=reef.night.LOG.TITLES[i]
			if i==3 and not reef.deep.inside:
				dest=_deep_entrance(from)
				guiding_to_deep=true
			tags.append(_mark(dest,name,reef.night.LOG.COLORS[i],area,tags,2.))
	if reef.deep.inside:
		for i in 2:
			var pocket: Vector3=reef.deep.LOG.pocket(i)
			tags.append(_mark(pocket,("West" if i==0 else "East")+" air",UI.FOAM,area,tags))
		return
	if not guiding_to_deep and reef.caverns.current<0 and not reef.valley.race.active():
		tags.append(_mark(_deep_entrance(from),"The Deep",Color("#dfaaff"),area,tags))
	if reef.caverns.current>=0 or reef.city.inside: return
	if not reef.valley.race.active() and not reef.canyon._inside:
		tags.append(_mark(reef.caverns.entrance(from),"Mirrors",Color("#f7b2ff"),area,tags))
		var gate: Vector3=reef.city.entrance(from)
		tags.append(_mark(gate,"City",UI.GOLD,area,tags,1.5))
		var entry: Vector3=reef.canyon.ENTRY
		if from.x<58 and from.z< -54: entry=Vector3(60,-7,-67)
		tags.append(_mark(entry,"Canyon",Color("#78ffeb"),area,tags))
	if reef.nursery.riding or reef.valley.riding or reef.canyon.ride.riding or reef.canyon._inside: return
	var dock: Node3D=reef.valley.nearest_dock()
	if from.distance_to(dock.global_position)>4:
		tags.append(_mark(dock.global_position,"Scooter",UI.GOLD,area,tags))
	var photo: Dictionary = reef.finder.bearing()
	if not photo.is_empty() and reef.finder.subject.is_empty():
		tags.append(_mark(photo.point,photo.label,Color("#83ffcf"),area,tags,1.5))
	var rescue: Node3D = reef.rescue
	if not rescue.button.visible or rescue._escorting():
		tags.append(_mark(rescue.target(),rescue.marker(),Color("#baff91"),area,tags))
	var garden: Dictionary = reef.kingdom.target(from)
	if not garden.is_empty() and (from.distance_to(garden.point)>3 or reef.kingdom.busy()):
		# Keep room for the distance on the compact sonar tags.
		var short := {"Peach arch":"Peach","Mint arch":"Mint","Turn here":"Turn","Crown Garden":"Crown","Shell beds":"Shells"}
		tags.append(_mark(garden.point,short.get(garden.label,garden.label),Color("#ffcf77"),area,tags))
	if reef.rings.lead != null:
		tags.append(_mark(reef.rings.lead.global_position,"Ring",UI.GOLD,area,tags))
	if nearest != null:
		tags.append(_mark(nearest.global_position,"Treasure",Color("#a0fff1"),area,tags))
	var whale: Vector3 = reef.wildlife.whale.global_position
	if from.distance_to(whale)>10 and not reef.cargo.towing:
		_mark(whale,"Whale",Color("#afd0ff"),area,tags)

func _deep_entrance(from: Vector3) -> Vector3:
	if reef.caverns.current>=0: return reef.caverns.home(from)
	if reef.city.inside or from.x<0 and from.z< -78: return Vector3(16,-10,-164)
	return Vector3(66,-7,-70) if from.z> -78 and from.x<58 else Vector3(68,-8,-116)

func home_target(from: Vector3) -> Vector3:
	if reef.sub.inside: return reef.sub.GATE
	if reef.caverns.current>=0: return reef.caverns.home(from)
	if reef.deep.inside: return Vector3(65,-6,-103)
	if reef.nursery.inside: return Vector3(-84,-5,-147)
	if reef.city.inside: return reef.city.home(from)
	# In the tunnel, follow the postcard route out under the shelf before
	# pointing up toward the boat. A straight ascent would hit the ceiling.
	var trail: Array = reef.cargo.TRAIL
	if from.z >= -64 and from.z < -20 and from.y < reef.art.floor_at(from)+10:
		for i in range(2,trail.size()):
			var next: Vector3 = trail[i]
			if next.z < from.z+1.5: continue
			if absf(next.x-from.x) < 9: return next
			break
	return reef.boarding.ladder.global_position

func tag_bounds(area: Vector2) -> Rect2:
	var edge := area.x < 810
	var low := Vector2(68 if edge else 126, 203 if edge else 178)
	var high := Vector2(area.x - low.x, maxf(low.y + 70, area.y - (165 if edge else 94)))
	if reef.look_stick.visible:
		# Touch targets can be larger than the HUD scale on HiDPI screens.
		# Leave room for the arrow as well as the label. On short screens
		# use the space between the sticks instead of covering either one.
		var ceiling: float = reef.rise.position.y / factor - 30
		if ceiling >= low.y + 70:
			high.y = minf(high.y, ceiling)
		else:
			var inset := maxf(-reef.look_stick.offset_left / factor, 105) + 76
			low.x = minf(area.x * .5, maxf(low.x, inset))
			high.x = area.x - low.x
	return Rect2(low, high-low)

func _mark(at: Vector3, title: String, tint: Color, area: Vector2, avoid: Array[Rect2], depth_threshold:=INF) -> Rect2:
	var cam: Camera3D = reef.camera
	var here: Vector3 = reef.diver.position
	var view := cam.to_local(at)
	var target := cam.unproject_position(at) / factor if view.z < -.1 else Vector2(-area.x if view.x < 0 else area.x*2,area.y*.5)
	var bounds := tag_bounds(area)
	var low := bounds.position
	var high := bounds.end
	var point := (target - Vector2(0,48)).clamp(low,high)
	var tag := Rect2(point - Vector2(59,14),Vector2(118,28))
	for dy in [0,-35,35,-70,70]:
		tag.position.y = clampf(point.y+dy,low.y,high.y)-14
		if not avoid.any(func(other: Rect2): return tag.grow(3).intersects(other)):
			break
	point = tag.get_center()
	var dir := point.direction_to(target)
	var arrow := point + dir * (19.0 / maxf(.001,maxf(absf(dir.y),absf(dir.x)*.29)))
	draw_line(point,arrow,UI.INK,3.0,true)
	var normal := dir.orthogonal()*5.5
	draw_colored_polygon(PackedVector2Array([arrow-normal,arrow+normal,arrow+dir*9]),tint)
	draw_style_box(UI.box(UI.INK,13,tint,1),tag)
	var meters := roundi(here.distance_to(at))
	UI.bearing(self,tag,"%s  %d m"%[title,meters],tint,14,at.y-here.y,depth_threshold)
	return tag

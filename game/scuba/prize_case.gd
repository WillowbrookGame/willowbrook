extends Node3D
## Identical display in the physical shop and the inspection viewport.
const REWARDS := preload("res://game/scuba/coral_rewards.gd")
const MODELS := [
	preload("res://game/scuba/shop_art/sunfin-medal.glb"),
	preload("res://game/scuba/shop_art/rose-spiral.glb"),
	preload("res://game/scuba/shop_art/jade-spire.glb"),
	preload("res://game/scuba/shop_art/sunset-fan.glb"),
]
const METAL := [Color("#79abb9"),Color("#ee8c49"),Color("#c8d9ff"),Color("#ffd032"),Color("#9ffff3")]
const TASKS := ["Herd the sunfins","Help Pip","Help Fizz","Help Dot"]
const RECORDS := preload("res://game/scuba/race_records.gd")
const RACE_ART := preload("res://game/scuba/race_art.gd")
const CANYON:=preload("res://game/scuba/canyon_log.gd")
var canyon_prizes:=0
const PRISMS:=preload("res://game/scuba/prism_path.gd")
const CAVE_ART:=preload("res://game/scuba/cavern_art.gd")
const RUINS:=preload("res://game/scuba/city_log.gd")
const NURSERY:=preload("res://game/scuba/nursery_log.gd")
const DEEP:=preload("res://game/scuba/deep_log.gd")
const NIGHT:=preload("res://game/scuba/night_log.gd")
const SUB:=preload("res://game/scuba/reef_events.gd")
const STORM:=preload("res://game/scuba/reef_rotation.gd")
const GEAR:=preload("res://game/scuba/otter_game.gd")
var gear_prizes:=0
var gallery_mode:=false
var _rack: MeshInstance3D
var storm_prizes:=0
var sub_prizes:=0
var night_prizes:=0
var deep_prizes:=0
var nursery_prizes:=0
var city_prizes:=0
enum Shelf { CORAL, RACING, CANYON, CAVERNS, CITY, NURSERY, DEEP, NIGHT, SUB, STORM, GEAR }
const HEADERS:=["C O R A L   K I N G D O M","C U R R E N T   V A L L E Y","S H A R K   C A N Y O N","C R Y S T A L   C A V E R N S","S U N K E N   C I T Y","M A N T A   N U R S E R Y","T H E   D E E P","N I G H T   D I V E","L A N T E R N   S O U N D","S T O R M   S A L V A G E","S T O L E N   G E A R"]
const TITLES:=[REWARDS.TITLES,RECORDS.TITLES,CANYON.TITLES,PRISMS.TITLES,RUINS.TITLES,NURSERY.TITLES,DEEP.TITLES,NIGHT.TITLES,SUB.TITLES,STORM.TITLES,GEAR.TITLES]
var prism_prizes:=0
var _page:=Shelf.CORAL
var race_cups := 0
var _header: Label3D
var _titles: Array[Label3D]=[]
var _shelf := Node3D.new()
var wins: Array = []
var items: Array[Node3D] = []
var plates: Array[Label3D] = []
var _enamel := StandardMaterial3D.new()

func _ready() -> void:
	_enamel.vertex_color_use_as_albedo = true
	_enamel.roughness = .48
	$Cabinet/Enamel.material_override = _enamel
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.8,1,1,.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	$Cabinet.get_node("Glints").material_override = glass
	add_child(_shelf)
	_header=_inscription("C O R A L   K I N G D O M",Vector3(0,1.777,.483),.00214,Color("#ffda77"))
	for i in 4:
		var x := slot_x(i)
		_titles.append(_inscription(REWARDS.TITLES[i],Vector3(x,.668,.443),.00146,Color("#fff7db")))
		plates.append(_inscription("",Vector3(x,.594,.443),.00131,METAL[0]))
		items.append(null)
	fill([0,0,0,0])

static func slot_x(i: int) -> float:
	return -1.2+i*.8

func _inscription(text: String, at: Vector3, scale_px: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = scale_px
	label.modulate = tint
	label.position = at
	add_child(label)
	return label

func _trophy(i: int) -> MeshInstance3D:
	var model:=MeshInstance3D.new()
	model.mesh=RACE_ART.new().trophy(i)
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model

func display_cups(mask: int) -> void:
	if race_cups==mask: return
	race_cups=mask
	for child in _shelf.get_children(): child.free()
	for i in 4:
		if mask & (1<<i):
			var cup:=_trophy(i)
			_shelf.add_child(cup)
			cup.position=Vector3(slot_x(i),1.904,0)
			cup.scale=Vector3.ONE*.65

func _relic(i: int) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=preload("res://game/scuba/dolphin_art.gd").new().prize(i)
	if i==0:
		var echo:=preload("res://game/scuba/dolphin.gd").new()
		echo.royal=canyon_prizes==15
		piece.add_child(echo)
		echo.position=Vector3(0,.417,0)
		echo.rotation=Vector3(-.32,-1.21,.14)
		echo.scale=Vector3.ONE*.204
	return piece

func _moon(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	var bell:=MeshInstance3D.new()
	bell.mesh=preload("res://game/scuba/moon_jelly.gd").new().build(i)
	base.add_child(bell)
	bell.position.y=.59
	bell.scale=Vector3.ONE*.207
	return base

func _gear(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	var model:=preload("res://game/scuba/pockets.gd")
	if i==GEAR.TROPHY:
		var otter:=model.new()
		base.add_child(otter)
		otter.build(true)
		otter.position.y=.425
		otter.scale=Vector3.ONE*.232
	else:
		var piece:=model.part(base,model.ART.new().gear(i))
		piece.position.y=.425
		piece.scale=Vector3.ONE*.55
		if i==1: piece.rotation.z=-.49
		if i==9: piece.rotation.y=-.36
		if i==12: piece.rotation=Vector3(.36,-.38,.08)
	return base

func _storm(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	var piece:=MeshInstance3D.new()
	piece.mesh=preload("res://game/scuba/storm_art.gd").new().prize(i)
	base.add_child(piece)
	piece.position.y=.16
	piece.scale=Vector3.ONE*(.41 if i==2 else .43)
	return base

func _sub(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	var kit:=preload("res://game/scuba/kestrel.gd")
	var piece:=MeshInstance3D.new()
	base.add_child(piece)
	piece.position.y=.55
	if i==3:
		piece.mesh=load(kit.KIT+"hull.res")
		piece.scale=Vector3.ONE*.026
		piece.rotation=Vector3(.18,-.36,.18)
		kit.add_mesh(piece,load(kit.KIT+"screw.res"),Vector3.LEFT*14.2)
	else:
		piece.mesh=kit.ART.new().instrument(i,true)
		piece.scale=Vector3.ONE*.326
	return base

func _deep(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	if i==3:
		var inky:=preload("res://game/scuba/octopus.gd").new()
		inky.setup()
		base.add_child(inky)
		inky.scale=Vector3.ONE*.122
		inky.position.y=.45
	else:
		var piece:=MeshInstance3D.new()
		piece.mesh=preload("res://game/scuba/deep_art.gd").new().prize(i)
		base.add_child(piece)
		piece.scale=Vector3.ONE*.219
		piece.position.y=.43
	return base

func _nursery(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	var model:=MeshInstance3D.new() if i!=2 else preload("res://game/scuba/manta.gd").new()
	base.add_child(model)
	model.position.y=.419
	if i==2:
		model.setup(true,.56)
		model.rotation.x=.64
	else:
		model.mesh=preload("res://game/scuba/nursery_art.gd").new().prize(i)
		model.scale=Vector3.ONE*.17
	return base

func _city(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	var kit: Resource=load("res://game/scuba/reef_kit/city-site-%d.res"%i)
	var piece:=MeshInstance3D.new()
	piece.mesh=kit.guardian if i==3 else kit.emblem
	piece.scale=Vector3.ONE*(.036 if i==3 else .23)
	piece.position.y=.42
	if i==3: piece.rotation.x=.58
	base.add_child(piece)
	return base

func _crystal(i: int) -> MeshInstance3D:
	var base:=MeshInstance3D.new()
	base.mesh=CAVE_ART.new().stand(i)
	var item:=MeshInstance3D.new()
	base.add_child(item)
	item.position.y=.404
	match i:
		0: item.mesh=CAVE_ART.new().star(PRISMS.COLORS[0],true)
		1: item.mesh=CAVE_ART.new().mirror()
		2: item.mesh=CAVE_ART.new().prism(PRISMS.COLORS[2])
		3: item.mesh=CAVE_ART.new().lamp()
	item.scale=Vector3.ONE*[.18,.183,.245,.36][i]
	return base

static func prize_counts(mask: int,page:=Shelf.CORAL) -> Array:
	var counts: Array=[]
	for i in (GEAR.TITLES.size() if page==Shelf.GEAR else 4):
		counts.append((mask>>i)&1)
	return counts

func _build_rack() -> void:
	_rack=MeshInstance3D.new()
	_rack.mesh=preload("res://game/scuba/otter_art.gd").new().cabinet()
	add_child(_rack)
	var heading:=_inscription("P O C K E T S    •    S T O L E N   G E A R",Vector3(0,2.466,.383),.00151,METAL[3])
	heading.reparent(_rack,false)
	for i in GEAR.TITLES.size():
		var pos:=Vector3(slot_x(i%4),1.76-floori(i/4.)*.56,.344)
		var label:=_inscription(GEAR.TITLES[i],pos,.00122,METAL[3] if GEAR.rare(i) else Color("#fff7db"))
		label.reparent(_rack,false)

func _fill_gear(counts: Array) -> void:
	if not gallery_mode and _rack==null: _build_rack()
	if _rack!=null: _rack.show()
	for i in counts.size():
		if not wins.is_empty() and wins[i]==counts[i]: continue
		if items[i]!=null: items[i].free()
		items[i]=null
		if counts[i]==0: continue
		var cup:=_gear(i)
		add_child(cup)
		items[i]=cup
		cup.position=Vector3(slot_x(i%4),1.823-floori(i/4.)*.56,0)
		cup.scale=Vector3.ONE*.615
	wins=counts.duplicate()

# The inspection viewport lays out the same models over screen-sized labels.
func layout_gear(cell: Vector2) -> void:
	for i in items.size():
		if items[i]==null: continue
		items[i].position=Vector3((i%4-1.5)*cell.x,(1.5-floori(i/4.))*cell.y-.25,0)
		items[i].scale=Vector3.ONE*.90

func fill(counts: Array, bag := 0, page:=Shelf.CORAL) -> void:
	var canyon:=page==Shelf.CANYON
	if _page!=page:
		for item in items:
			if item!=null: item.free()
		items.clear()
		items.resize(counts.size())
		_page=page
		wins=[]
		if _rack!=null: _rack.hide()
		$Cabinet.visible=page!=Shelf.GEAR
		_shelf.visible=page!=Shelf.GEAR
		_header.visible=page!=Shelf.GEAR
		_header.text=HEADERS[page]
		for i in 4:
			_titles[i].visible=page!=Shelf.GEAR
			plates[i].visible=page!=Shelf.GEAR
			_titles[i].text=TITLES[page][i]
	if page==Shelf.GEAR:
		_fill_gear(counts)
		return
	if canyon and canyon_prizes!=(counts[0]+2*counts[1]+4*counts[2]+8*counts[3]):
		canyon_prizes=counts[0]+2*counts[1]+4*counts[2]+8*counts[3]
		wins=[]
	for i in 4:
		var tier := mini(4,counts[i])
		var plate := plates[i]
		plate.text = TASKS[i] if tier==0 else REWARDS.tier(tier)+"  ×"+str(counts[i])
		if canyon: plate.text="Found" if tier else CANYON.TASKS[i]
		if canyon and i==0 and tier: plate.text="Golden fins" if canyon_prizes==15 else "Friend"
		if page==Shelf.RACING: plate.text="Earned" if tier else RECORDS.TASKS[i]
		if page==Shelf.STORM: plate.text="In tank" if tier else ("Rare" if i==3 else "Lift cargo")
		if page==Shelf.SUB: plate.text="Earned" if tier else SUB.TASKS[i]
		if page==Shelf.NIGHT: plate.text="Earned" if tier else NIGHT.TASKS[i]
		if page==Shelf.DEEP: plate.text="Earned" if tier else DEEP.TASKS[i]
		if page==Shelf.NURSERY: plate.text="Earned" if tier else NURSERY.TASKS[i]
		if page==Shelf.CITY: plate.text="Earned" if tier else RUINS.TASKS[i]
		if page==Shelf.CAVERNS: plate.text="Earned" if tier else PRISMS.TASKS[i]
		if i>0 and (bag & (1<<(i-1)))!=0: plate.text = "Shell in pouch"
		plate.modulate = METAL[tier]
		if not wins.is_empty() and mini(4,wins[i])==tier: continue
		if items[i]!=null:
			items[i].free()
			items[i] = null
		if tier==0: continue
		if page!=Shelf.CORAL:
			var cup: MeshInstance3D
			match page:
				Shelf.STORM: cup=_storm(i)
				Shelf.SUB: cup=_sub(i)
				Shelf.NIGHT: cup=_moon(i)
				Shelf.DEEP: cup=_deep(i)
				Shelf.NURSERY: cup=_nursery(i)
				Shelf.CITY: cup=_city(i)
				Shelf.CAVERNS: cup=_crystal(i)
				Shelf.CANYON: cup=_relic(i)
				_: cup=_trophy(i)
			add_child(cup)
			cup.position=Vector3(slot_x(i),.873,0)
			cup.scale=Vector3.ONE*_display_scale(i)
			items[i]=cup
			continue
		var prize := MODELS[i].instantiate() as Node3D
		add_child(prize)
		prize.position = Vector3(slot_x(i),.873,0)
		prize.scale = Vector3.ONE*_display_scale(i)
		prize.get_node("Enamel").material_override = _enamel
		var medal := StandardMaterial3D.new()
		medal.albedo_color = METAL[tier]
		medal.roughness = .25
		medal.metallic = .25
		medal.emission_enabled = tier==4
		medal.emission = METAL[tier]*.38
		prize.get_node("Medal").material_override = medal
		items[i] = prize
	wins = counts.duplicate()

func _display_scale(i: int) -> float:
	return .83 if i==2 else .89

func isolate(index: int) -> void:
	var cabinet:=index<0 and _page!=Shelf.GEAR
	$Cabinet.visible = cabinet
	_shelf.visible = cabinet
	for child in get_children():
		if child is Label3D: child.visible = cabinet
	for i in items.size():
		if items[i]!=null:
			items[i].visible = index<0 or i==index
			items[i].position = Vector3(slot_x(i) if index<0 else 0,.873,0)
			items[i].scale = Vector3.ONE*(_display_scale(i) if index<0 else 1.0)

func near_front(at: Vector3) -> bool:
	var local := to_local(at)
	return absf(local.x)<1.93 and local.z>.32 and local.z<2.23 and local.y<1.65

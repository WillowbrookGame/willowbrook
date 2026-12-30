extends Node3D

const HUD_FIT := preload("res://game/hud_fit.gd")
const LAYOUT := preload("res://game/scuba/shop_layout.tscn")
const LOGBOOK:=preload("res://game/scuba/dive_log.gd")
const LOCKER:=preload("res://game/scuba/dive_locker.gd")
const TRIP := preload("res://game/scuba/departure.gd")
const PHOTO_BOOK := preload("res://game/photo_book_ui.gd")
const REEF_PHOTOS := preload("res://game/scuba/reef_photos.gd")
const FISHING := preload("res://game/fishing_game.gd")
const CASE := preload("res://game/scuba/prize_case.gd")
const AQUARIUM := preload("res://game/scuba/aquarium.gd")
const BOARD := preload("res://game/scuba/aquarium_panel.gd")
const MISSION := preload("res://game/scuba/photo_missions.gd")
const GALLERY := preload("res://game/scuba/prize_gallery.gd")
const DOOR := Vector3(2.20,0,4.15)

var _host: Node3D
var _player: CharacterBody3D
var _hud: CanvasLayer
var _panel: Control
var _trip: Control
var _book: Control
var _actor: Node3D
var _tank: AQUARIUM
var _case: CASE
var _gallery: GALLERY
var _reward: Button
var _gear_return:=false
var _front_shelf:=CASE.Shelf.CORAL

func setup(_id: String, host: Node3D, player: CharacterBody3D, hud: CanvasLayer, interior: PackedScene = null) -> void:
	if get_tree().has_meta("scuba_shop_return"):
		_gear_return=get_tree().get_meta("scuba_shop_return")=="gear"
		get_tree().remove_meta("scuba_shop_return")
	_host=host
	_player=player
	_hud=hud
	var layout := LAYOUT.instantiate() as Node3D
	if interior:
		# The streamed facade supplies the doorway and front collision.
		# The connected Island already lights the case. A local omni forces
		# new lighting variants on the surrounding beach and sand materials.
		layout.get_node("ReefPrizeCase/DisplayLight").free()
		var walls := layout.get_node("RoomStructure")
		for part in ["FrontWallBody","DoorCameraGuard","InteriorArt"]:
			walls.get_node(part).free()
		var art := interior.instantiate()
		art.name = "InteriorArt"
		walls.add_child(art)
	add_child(layout)
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .88
	for mesh: MeshInstance3D in layout.get_node("RoomStructure/InteriorArt").find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = palette
	_tank = layout.get_node("ReefAquarium")
	var account := REEF_PHOTOS.browser_session(get_tree())
	if account!=null: account.survey_reply.connect(_survey_reply)
	_refresh_tank()
	_case = layout.get_node("ReefPrizeCase")
	_refresh_case()
	if get_tree().has_meta("scuba_unlock"):
		var number:=int(get_tree().get_meta("scuba_unlock"))
		get_tree().remove_meta("scuba_unlock")
		_announce.call_deferred(number)
	_actor = layout.get_node("DiveMaster")
	for item in _actor.find_children("*","AnimationPlayer",true,false):
		var animation := item as AnimationPlayer
		if animation.has_animation("idle"):
			animation.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			animation.play("idle")
			break


func spawn_yaw() -> float:
	return .65


func camera_profile() -> Dictionary:
	return {"tight_enter": 2.25, "tight_leave": 2.68, "collision_mask": 5}


func spawn_position() -> Vector3:
	return Vector3(2.11,.04,3.15)

func bounds() -> Vector2:
	return Vector2(6.25,5.55)

func interaction_prompt() -> String:
	if is_modal_open(): return ""
	var p := to_local(_player.global_position)
	if not _host.get("ferry_link") and p.z > 3.20 and p.distance_to(DOOR) < 1.48:
		return "Exit to beach"
	if _tank.near_front(_player.global_position): return "View reef aquarium"
	if _case.near_front(_player.global_position): return "View reef prizes"
	if p.z > -1.66 and p.z < 1.5 and is_instance_valid(_actor) and _player.global_position.distance_to(_actor.global_position) < 3.55:
		return "Talk to Dive Master"
	return ""

func interact() -> bool:
	match interaction_prompt():
		"Exit to beach":
			_host.go_to_town()
			return true
		"View reef aquarium":
			open_aquarium()
			return true
		"View reef prizes":
			open_prizes()
			return true
		"Talk to Dive Master":
			_open_dialogue()
			return true
	return false

func controller_panel() -> Control:
	if is_instance_valid(_trip): return _trip
	if is_instance_valid(_book) and _book.visible: return _book
	return _panel

func is_modal_open() -> bool:
	return is_instance_valid(_panel) or is_instance_valid(_trip) or (is_instance_valid(_book) and _book.visible)

func _input(event: InputEvent) -> void:
	# The room's world controls consume A before normal UI dispatch.
	if not (event is InputEventJoypadButton and event.pressed and is_modal_open()):
		return
	var modal := _trip if is_instance_valid(_trip) else (_book if is_instance_valid(_book) else _panel)
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and not modal.is_ancestor_of(focused):
		return
	if event.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		close_modal()
	elif event.button_index == JOY_BUTTON_A and focused is Button and focused.is_visible_in_tree() and not focused.disabled:
		get_viewport().set_input_as_handled()
		focused.pressed.emit()


func close_modal() -> void:
	if is_instance_valid(_gallery):
		_gallery.go_back()
		return
	if is_instance_valid(_trip):
		_trip.cancel()
		return
	if is_instance_valid(_book):
		_book.queue_free()
		_book=null
	if is_instance_valid(_panel):
		_panel.queue_free()
		_panel=null
	_host.set_zone_modal(false)

func _open_dialogue() -> void:
	if is_instance_valid(_actor):
		var target := _player.global_position
		target.y = _actor.global_position.y
		if target.distance_squared_to(_actor.global_position)>.01:
			_actor.look_at(target,Vector3.UP,true)
	_host.set_zone_modal(true)
	_panel=Control.new()
	_hud.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color=Color(.08,.22,.31,.58)
	_panel.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	center.add_child(card)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x=295
	box.add_theme_constant_override("separation",12)
	card.add_child(box)
	var talk := Label.new()
	talk.theme_type_variation = &"MenuTitle"
	talk.text="Dive Master\nReady to explore the reef?"
	var session := REEF_PHOTOS.browser_session(get_tree())
	if session and session.get("island_enabled"):
		talk.text="Dive Master\nHave you seen the dive platform?"
		session.dive_introduction.connect(func(ok: bool):
			if is_instance_valid(talk):
				talk.text="Dive Master\nTry the lockers on the dive platform!\nSwim by the ladder and watch for boats." if ok else "Dive Master\nCome closer and talk to me again\nto unlock the platform lockers."
		,CONNECT_ONE_SHOT)
		session._send_pose()
		session._send_packet({"type":"islandTravel","op":"introduction"})
	talk.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	talk.add_theme_font_size_override("font_size",22)
	box.add_child(talk)
	var trips:=HBoxContainer.new()
	box.add_child(trips)
	var start := Button.new()
	start.text="Day dive"
	start.custom_minimum_size.y=50
	start.pressed.connect(_start_trip)
	trips.add_child(start)
	var moon:=Button.new()
	moon.name="NightDive"
	moon.text="Night dive"
	moon.pressed.connect(_start_trip.bind(true))
	trips.add_child(moon)
	if session and session.get("world_clock"):
		# The connected clock owns the sky. Keep the original choices when disabled.
		start.text="Dive"
		moon.hide()
		var notice:=Label.new()
		notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(notice)
		var timer:=Timer.new()
		timer.wait_time=1.
		notice.add_child(timer)
		timer.timeout.connect(_jelly_notice.bind(session,notice))
		_jelly_notice(session,notice)
		timer.start()
	for choice: Button in [start,moon]:
		choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if moon.visible:
		start.focus_neighbor_right=start.get_path_to(moon)
		moon.focus_neighbor_left=moon.get_path_to(start)
	var missions := Button.new()
	missions.text="Photo missions & aquarium"
	missions.pressed.connect(open_aquarium)
	box.add_child(missions)
	var book_btn := Button.new()
	book_btn.text="Photo Book"
	book_btn.custom_minimum_size.y=44
	book_btn.pressed.connect(open_photo_book)
	var extras:=HBoxContainer.new()
	box.add_child(extras)
	extras.add_child(book_btn)
	var prizes := Button.new()
	prizes.text = "Reef prizes"
	prizes.custom_minimum_size.y = 44
	prizes.pressed.connect(open_prizes)
	extras.add_child(prizes)
	for button in [book_btn,prizes]: button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var locker:=Button.new()
	var count:=int(LOGBOOK.read(REEF_PHOTOS.resolve_profile(get_tree()),REEF_PHOTOS.browser_session(get_tree())).dives)
	locker.text="Dive locker   ·   %d dive%s"%[count,"" if count==1 else "s"]
	locker.pressed.connect(open_locker)
	box.add_child(locker)
	var back := Button.new()
	back.text="Not now"
	back.custom_minimum_size.y=44
	back.pressed.connect(close_modal)
	box.add_child(back)
	var viewport := _panel.get_viewport()
	var resize_dialogue := func():
		var factor := HUD_FIT.touch_scale(viewport)
		var width := viewport.get_visible_rect().size.x / factor
		box.custom_minimum_size.x = minf(298.0,maxf(160.0,width - 30.0))*factor
		box.add_theme_constant_override("separation",roundi(8*factor))
		talk.add_theme_font_size_override("font_size",roundi(16*factor))
		for button: Button in [start,moon,missions,book_btn,prizes,locker,back]:
			button.custom_minimum_size.y=44.0*factor
			button.add_theme_font_size_override("font_size",roundi(15*factor))
	resize_dialogue.call()
	viewport.size_changed.connect(resize_dialogue)
	_panel.tree_exited.connect(func():
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(resize_dialogue):
			viewport.size_changed.disconnect(resize_dialogue),CONNECT_ONE_SHOT)
	if session and session.get("ocean_entry"):
		trips.hide()
		locker.hide()
		missions.grab_focus()
	else: start.grab_focus()

func _survey_reply(_subject: String,ok: bool,_text: String) -> void:
	if ok: _refresh_tank()

func _refresh_tank() -> void:
	var state := MISSION.read(REEF_PHOTOS.resolve_profile(get_tree()),REEF_PHOTOS.browser_session(get_tree()))
	_tank.fill(state.get("done",0))

func _announce(number: int) -> void:
	if not is_inside_tree(): return
	var prize:=LOGBOOK.reward(number)
	_reward=Button.new()
	_reward.name="DiveReward"
	_hud.add_child(_reward)
	var s:=HUD_FIT.touch_scale(get_viewport())
	preload("res://game/scuba/dive_style.gd").button(_reward,s,true)
	_reward.add_theme_font_size_override("font_size",roundi(s*15.))
	_reward.text="Dive %d logged   ·   Open locker"%number
	if not prize.is_empty(): _reward.text=prize+"\nUnlocked!   ·   Open locker"
	if number<0: _reward.text="Dive save unconfirmed   ·   Check locker"
	_reward.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_reward.grow_horizontal=Control.GROW_DIRECTION_BOTH
	_reward.custom_minimum_size=Vector2(310,56)*s
	_reward.position.y=64*s
	_reward.pressed.connect(open_locker.bind(number))
	get_tree().create_timer(10.).timeout.connect(_reward.queue_free,CONNECT_ONE_SHOT)

func open_locker(unlock:=0) -> void:
	var session := REEF_PHOTOS.browser_session(get_tree())
	if session and session.get("ocean_entry"): return
	if is_instance_valid(_reward): _reward.queue_free()
	if is_instance_valid(_panel): _panel.queue_free()
	_host.set_zone_modal(true)
	var locker:=LOCKER.new()
	_panel=locker
	_hud.add_child(locker)
	locker.display(self,REEF_PHOTOS.resolve_profile(get_tree()),REEF_PHOTOS.browser_session(get_tree()),_host.arena_avatar.get_meta("avatar_id","male-a"),unlock)

func open_aquarium() -> void:
	if is_instance_valid(_panel): _panel.queue_free()
	_host.set_zone_modal(true)
	var board := BOARD.new()
	_panel=board
	_hud.add_child(board)
	board.display(self,REEF_PHOTOS.resolve_profile(get_tree()),REEF_PHOTOS.browser_session(get_tree()))

func _refresh_case() -> Dictionary:
	var account := REEF_PHOTOS.browser_session(get_tree())
	var scores: Dictionary = {}
	if account!=null and account.admitted: scores = account.coral_prizes
	elif not OS.has_feature("web"): scores = REEF_PHOTOS.resolve_profile(get_tree()).snapshot().coral_prizes
	var race: Dictionary={}
	if account!=null and account.admitted: race=account.reef_race
	elif not OS.has_feature("web"): race=REEF_PHOTOS.resolve_profile(get_tree()).snapshot().reef_race
	_case.display_cups(race.get("cups",0))
	var logbook:=0
	var gear:=0
	var storm:=0
	var sub:=0
	var night:=0
	var deep:=0
	var nursery:=0
	var city:=0
	var prisms:=0
	if account!=null and account.admitted:
		logbook=account.canyon_log
		prisms=account.prism_log
		gear=int(account.get("gear_log")) if account.get("gear_log")!=null else 0
		storm=int(account.get("storm_log")) if account.get("storm_log")!=null else 0
		sub=int(account.get("sub_log")) if account.get("sub_log")!=null else 0
		night=int(account.get("night_log")) if account.get("night_log")!=null else 0
		deep=int(account.get("deep_log")) if account.get("deep_log")!=null else 0
		nursery=int(account.get("nursery_log")) if account.get("nursery_log")!=null else 0
		city=int(account.get("city_log")) if account.get("city_log")!=null else 0
	elif not OS.has_feature("web"):
		var saved:=REEF_PHOTOS.resolve_profile(get_tree()).snapshot() as Dictionary
		logbook=saved.canyon_log
		prisms=saved.prism_log
		gear=saved.gear_log
		storm=saved.storm_log
		sub=saved.sub_log
		night=saved.night_log
		deep=saved.deep_log
		nursery=saved.nursery_log
		city=saved.city_log
	_case.gear_prizes=gear
	_case.storm_prizes=storm
	_tank.decorate(storm)
	_case.sub_prizes=sub
	_case.night_prizes=night
	_case.deep_prizes=preload("res://game/scuba/deep_log.gd").prizes(deep)
	_case.nursery_prizes=preload("res://game/scuba/nursery_log.gd").prizes(nursery)
	_case.city_prizes=preload("res://game/scuba/city_log.gd").prizes(city)
	_case.prism_prizes=preload("res://game/scuba/prism_path.gd").prizes(prisms)
	_case.canyon_prizes=preload("res://game/scuba/canyon_log.gd").prizes(logbook)
	var coral: Array=scores.get("wins",[0,0,0,0])
	var bag:=int(scores.get("bag",0))
	# The room and inspection view should open on the same earned set.
	if gear>0 and (_gear_return or (coral.max()==0 and bag==0)):
		_front_shelf=CASE.Shelf.GEAR
		_case.fill(CASE.prize_counts(gear,_front_shelf),0,_front_shelf)
	else:
		_front_shelf=CASE.Shelf.CORAL
		_case.fill(coral,bag,_front_shelf)
	return scores

func open_prizes() -> void:
	var account := REEF_PHOTOS.browser_session(get_tree())
	if OS.has_feature("web") and (account==null or not account.admitted): return
	var scores := _refresh_case()
	var balance: int = REEF_PHOTOS.resolve_profile(get_tree()).get_stars() if account==null else account.saved_stars()
	var dialogue := is_instance_valid(_panel)
	if dialogue: _panel.queue_free()
	else: _host.set_zone_modal(true)
	_gallery = GALLERY.new()
	_gallery.own_cups=_case.race_cups
	_gallery.own_canyon=_case.canyon_prizes
	_gallery.own_gear=_case.gear_prizes
	_gallery.own_storm=_case.storm_prizes
	_gallery.own_sub=_case.sub_prizes
	_gallery.own_night=_case.night_prizes
	_gallery.own_deep=_case.deep_prizes
	_gallery.own_nursery=_case.nursery_prizes
	_gallery.own_city=_case.city_prizes
	_gallery.own_prisms=_case.prism_prizes
	_panel = _gallery
	_hud.add_child(_gallery)
	var session := account if account!=null else get_node_or_null("/root/WillowbrookSession")
	var close_gallery:=func():
		_gallery.queue_free()
		_gallery=null
		_panel=null
		if dialogue: _open_dialogue()
		else: _host.set_zone_modal(false)
	_gallery.display(scores.get("wins",[0,0,0,0]),balance,scores.get("bag",0),session,close_gallery,_front_shelf)

func open_photo_book(account_override: Node = null) -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
		_panel=null
	if is_instance_valid(_book):
		_book.queue_free()
	var account := account_override if account_override != null else REEF_PHOTOS.browser_session(get_tree())
	if account != null and not bool(account.get("admitted")):
		_host.set_zone_modal(false)
		return
	var profile := REEF_PHOTOS.resolve_profile(get_tree())
	var caught: Array = REEF_PHOTOS.load_collection_fishing(profile, account)
	var reef_found: Array[String] = REEF_PHOTOS.load_collection_reef(profile, account)
	_book = PHOTO_BOOK.new()
	_hud.add_child(_book)
	_book.closed.connect(close_modal)
	var tabs: Array[Dictionary]=[
		FISHING.book_tab(caught),
		REEF_PHOTOS.book_tab(reef_found),
	]
	_book.configure_tabs(tabs)
	_book.open("reef")

func _jelly_notice(session: Node,notice: Label) -> void:
	var now: Dictionary=session.world_time()
	if now.get("phase")=="Night":
		notice.text="Moon jellies are out!"
	elif session.moon_starts:
		notice.text="Finish your moon jelly circle"
	elif now.get("nightMs",0)>now.get("serverMs",0):
		var minutes:=ceili((now.nightMs-now.serverMs)/60000.0)
		notice.text="Moon jellies in %dh %02dm"%[floori(minutes/60.),minutes%60] if minutes>=60 else "Moon jellies in %dm"%minutes
	else:
		notice.text="Moon jellies at night"

func _start_trip(night:=false) -> void:
	if is_instance_valid(_trip): return
	_panel.queue_free()
	_panel=null
	if _host.get("ferry_link") != null:
		get_tree().set_meta("connected_dive_shop",true)
	_trip=TRIP.new()
	var session:=REEF_PHOTOS.browser_session(get_tree())
	_trip.night=session.world_light.weights.x>=.5 if session and session.get("world_clock") else night
	_trip.set_passenger(_host.arena_avatar)
	_trip.look=LOGBOOK.read(REEF_PHOTOS.resolve_profile(get_tree()),REEF_PHOTOS.browser_session(get_tree())).look
	_hud.add_child(_trip)
	_trip.cancelled.connect(func():
		_trip=null
		if _host.get("ferry_link") != null: get_tree().remove_meta("connected_dive_shop")
		_host.set_zone_modal(false))

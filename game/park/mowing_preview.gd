extends Node3D
## Local prototype. Physically follow the player, and track four authored lawns.
const SHAPE := preload("res://game/park/mow_mask.gd")
const MOWER := preload("res://game/park/mowing_art/willow-mower.glb")
const TURF := preload("res://game/park/mowing_art/turf.gdshader")
const TUFTS := preload("res://game/park/mowing_art/tufts.gdshader")
const BAY := Vector3(16,.115,-17.55)
const START := Vector3(16,.06,-16.36)
const DECK_RADIUS := .54
const BAY_RADIUS := 2.05
const TITLES := ["NW","NE","SW","SE"]

var terrain: SHAPE
var town: Node3D
var player: CharacterBody3D
var avatar: Node3D
var rig: Skeleton3D
var arms: Array[int] = []
var mower: Node3D
var wheels: Array[Node3D] = []
var mower_base := .10
var pushing := false
var yaw := 0.0
var _last_deck := Vector2(INF,INF)
var _last_walker := Vector3.INF
var _body_material: Material
var _floor: MeshInstance3D
var _sign: Label3D
var _panel: PanelContainer
var _status: Label
var _numbers: Array[Label] = []
var _bars: Array[ProgressBar] = []
var _notice_for := 0.0
var _completed := false
var _saved := false
var _put_away: Button

func setup(world: Node3D,hud: CanvasLayer) -> void:
	town=world
	player=world.player
	var existing := world.get_node("TownLayout/TownScenery/VillageGreen")
	_floor=existing.get_node("MeshInstance3D1")
	_body_material=_floor.material_override
	mower_base=_floor.global_position.y+_floor.get_aabb().end.y+.006
	var solids: Array[CollisionShape3D] = []
	for shape in existing.find_children("*","CollisionShape3D",true,false):
		if not shape.disabled: solids.append(shape)
	var trees := existing.get_parent().get_node_or_null("Trees")
	if trees != null:
		for shape in trees.find_children("*","CollisionShape3D",true,false):
			if not shape.disabled and shape.global_position.distance_to(Vector3(16,1.0,-24))<13.0:
				solids.append(shape)
	var crossings: Array[MeshInstance3D] = [existing.get_node("MeshInstance3D2"),existing.get_node("MeshInstance3D3")]
	terrain=SHAPE.new()
	terrain.setup(_floor,crossings,solids)
	_install_grass()
	mower=MOWER.instantiate()
	mower.name="WillowMower"
	add_child(mower)
	for child in mower.find_children("Wheel_*","Node3D",true,false):
		wheels.append(child)
	_sign=Label3D.new()
	_sign.text="MOWER BAY"
	_sign.font_size=42
	_sign.pixel_size=.0062
	_sign.modulate=Color("#fff0b2")
	_sign.outline_size=8
	_sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_sign)
	_sign.global_position=BAY+Vector3(0,1.36,0)
	_hud(hud)
	_park()
	get_viewport().size_changed.connect(_fit)

func _install_grass() -> void:
	var area := terrain.lawn
	var bounds := Vector4(area.position.x,area.position.y,area.size.x,area.size.y)
	var shader := ShaderMaterial.new()
	shader.shader=TURF
	shader.set_shader_parameter("cut_mask",terrain.mask)
	shader.set_shader_parameter("map_bounds",bounds)
	shader.set_shader_parameter("base_color",(_body_material as StandardMaterial3D).albedo_color)
	_floor.material_override=shader

	# One low-poly tuft mesh batched for the whole park, no per-cell scene nodes.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := float(i)*1.5708
		var side := Vector3(cos(a),0,sin(a))
		var tilt := Vector3(sin(a)*.044,0,-cos(a)*.044)
		var root := tilt*.41
		for v in [root-side*.016,root+side*.016,root+tilt+Vector3.UP*(.20-float(i)*.018)]:
			surface.add_vertex(v)
	surface.generate_normals()
	var batch := MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=surface.commit()
	var instances: Array[Vector2] = []
	var rng := RandomNumberGenerator.new()
	rng.seed=15470
	for i in terrain.cells.size():
		if terrain.cells[i]<0 or rng.randf()<.55: continue
		var spot:=terrain.center(i%terrain.sized.x,int(float(i)/terrain.sized.x))
		instances.append(spot+Vector2(rng.randf_range(-.06,.06),rng.randf_range(-.06,.06)))
	batch.instance_count=instances.size()
	for i in instances.size():
		var p := instances[i]
		var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.65,1.34))
		batch.set_instance_transform(i,Transform3D(basis,Vector3(p.x,mower_base-.003,p.y)))
	var tufts := MultiMeshInstance3D.new()
	tufts.name="ParkGrassTufts"
	tufts.multimesh=batch
	tufts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var grass := ShaderMaterial.new()
	grass.shader=TUFTS
	grass.set_shader_parameter("cut_mask",terrain.mask)
	grass.set_shader_parameter("map_bounds",bounds)
	tufts.material_override=grass
	add_child(tufts)

func _hud(hud: CanvasLayer) -> void:
	_panel=PanelContainer.new()
	_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(_panel)
	var card:=StyleBoxFlat.new()
	card.bg_color=Color("#223d31ed")
	card.set_corner_radius_all(8)
	card.content_margin_left=11
	card.content_margin_right=11
	card.content_margin_bottom=9
	card.content_margin_top=8
	_panel.add_theme_stylebox_override("panel",card)
	var v:=VBoxContainer.new()
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	_status=_label(v,"",16)
	var grid:=GridContainer.new()
	grid.columns=2
	grid.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.add_child(grid)
	for i in 4:
		var row:=HBoxContainer.new()
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		grid.add_child(row)
		var msg:=_label(row,"",13)
		msg.custom_minimum_size.x=76
		_numbers.append(msg)
		var bar:=ProgressBar.new()
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.max_value=SHAPE.TARGET
		bar.show_percentage=false
		bar.custom_minimum_size=Vector2(34.0,6.0)
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		_bars.append(bar)
	_put_away=Button.new()
	_put_away.text="Put mower away"
	_put_away.custom_minimum_size.y=32
	_put_away.focus_mode=Control.FOCUS_NONE
	_put_away.pressed.connect(_button_action)
	v.add_child(_put_away)
	_fit()
	_panel.hide()

func _label(parent: Control,words: String, font_size: int) -> Label:
	var label:=Label.new()
	label.text=words
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("#fff4cc"))
	parent.add_child(label)
	return label

func _fit() -> void:
	var view:=get_viewport().get_visible_rect().size
	var aspect:=view.x/maxf(1.0,view.y)
	var density:=clampf(1.24/maxf(.55,aspect),1.0,1.80)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left=-162*density
	_panel.offset_right=162*density
	_panel.offset_top=86 if view.x>view.y else 126
	_panel.offset_bottom=_panel.offset_top+1
	_status.add_theme_font_size_override("font_size",roundi(16*density))
	_put_away.add_theme_font_size_override("font_size",roundi(16*density))
	_put_away.custom_minimum_size.y=36*density
	for i in 4:
		_numbers[i].add_theme_font_size_override("font_size",roundi(13*density))
		_numbers[i].custom_minimum_size.x=76*density
		_bars[i].custom_minimum_size=Vector2(48.0,7.0)*density

func _progress_text(words: String) -> void:
	_sync_button()
	_status.text=words
	_panel.show()
	for i in 4:
		var done:=terrain.fraction(i)>=SHAPE.TARGET
		_numbers[i].text="%s %s" % [TITLES[i],"✓" if done else "%d%%" % floori(100*terrain.fraction(i))]
		_bars[i].value=terrain.fraction(i)

func _sync_button() -> void:
	_put_away.visible=pushing and (not _completed or _within_bay())
	_put_away.text="Return mower" if _completed else "Put mower away"

func _button_action() -> void:
	if _completed:
		_paid_return()
	else:
		abandon()

func _within_bay() -> bool:
	return Vector2(player.global_position.x-BAY.x,player.global_position.z-BAY.z).length()<=BAY_RADIUS

func prompt() -> String:
	if not _within_bay(): return ""
	if pushing: return "Return mower" if _completed else "Put mower away"
	if not town.profile.memberships().has("park"): return "Talk to the Mayor to mow"
	return "Take the mower"

func interact() -> bool:
	if prompt().is_empty(): return false
	if not town.profile.memberships().has("park"):
		_notice_for=4.5
		_progress_text("Talk to the Mayor to get hired.")
		return true
	if not pushing:
		if town.profile.active():
			_notice_for=4.5
			_progress_text("Finish your current activity first.")
			return true
		if player.is_on_floor(): _take()
	elif _completed:
		_paid_return()
	else:
		_abandon("Mower put away. Start again anytime.")
	return true

func _take() -> void:
	pushing=true
	_completed=false
	_saved=false
	terrain.toss()
	terrain.sync()
	player.world_walk_scale=.54
	player.jump_buffer=0.0
	_last_deck=Vector2(INF,INF)
	_last_walker=Vector3.INF
	yaw=town.look_yaw
	_sign.text="MOWER BAY"
	_notice_for=0.0
	_progress_text("Mow all four lawns • 88% each")

func _park() -> void:
	pushing=false
	player.world_walk_scale=1.0
	mower.global_position=BAY
	mower.global_rotation=Vector3.ZERO
	if is_instance_valid(avatar): avatar.rotation.y=PI
	_sign.text="MOWER BAY"
	_last_deck=Vector2(INF,INF)
	_last_walker=Vector3.INF

func _abandon(words: String) -> void:
	_park()
	_completed=false
	_saved=false
	terrain.toss()
	terrain.sync()
	_notice_for=5.0
	_progress_text(words)

func abandon() -> void:
	if pushing: _abandon("Mower back at the bay.")

func _paid_return() -> void:
	if not pushing or not _completed or _saved or not terrain.ready() or not _within_bay(): return
	var saved: Dictionary=town.profile.snapshot()
	var value: int=mini(town.profile.work_reward("park"),town.profile.MAX_STARS-int(saved.stars))
	saved.stars+=value
	if not town.profile.commit(saved):
		_progress_text("Couldn't save your Stars. Return mower again to retry.")
		return
	_saved=true
	_notice_for=6.0
	_park()
	_progress_text("Park mowed! +%d Stars saved." % value)

func _collides(walker: Vector3,direction: Vector3) -> bool:
	var from := Vector3(walker.x,mower_base+.25,walker.z)
	for side in [-.29,0.0,.29]:
		var shift: Vector3 = from+direction.cross(Vector3.UP)*float(side)
		var query := PhysicsRayQueryParameters3D.create(shift,shift+direction*1.72,3,[player.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return true
	return false

func tick(delta: float) -> void:
	if not pushing:
		if _notice_for>0:
			_notice_for-=delta
			if _notice_for<=0: _panel.hide()
		return
	_sync_button()
	var at:=player.global_position
	if town.changing or not terrain.lawn.grow(3.1).has_point(Vector2(at.x,at.z)):
		_abandon("Mower back at the bay.")
		return
	var motion:=player.get_real_velocity()
	motion.y=0
	var moving: bool = motion.length()>.28 and player.is_on_floor() and not town.zone_modal
	if moving:
		yaw=lerp_angle(yaw,atan2(-motion.x,-motion.z),minf(1.0,delta*17.0))
	var ahead:=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var blocked:=_collides(at,ahead)
	var target:=Vector3(at.x,mower_base,at.z)+ahead*(.66 if blocked else 1.16)
	var walk_jump:=at.distance_to(_last_walker)>.75
	_last_walker=at
	var travel:=0.0
	if walk_jump:
		mower.global_position=target
		_last_deck=Vector2(INF,INF)
	else:
		var old:=mower.global_position
		mower.global_position=old.lerp(target,minf(1.0,delta*22.0))
		travel=old.distance_to(mower.global_position)
	mower.global_rotation=Vector3(0,yaw,0)
	for wheel in wheels:
		wheel.rotate_object_local(Vector3.RIGHT,-travel/.13)
	_fit_arms()
	var deck:=Vector2(mower.global_position.x,mower.global_position.z)
	if moving and not blocked and not walk_jump:
		_sweep(_last_deck,deck)
	_last_deck=deck
	if terrain.dirty:
		terrain.sync()
		_completed=terrain.ready()
		if _completed: _sign.text="RETURN MOWER"
		_progress_text("All four done! Return the mower." if _completed else "Mow all four lawns  •  Aim for 88% each")

func _sweep(from: Vector2,to: Vector2) -> void:
	# Never paint a teleport or a town transition across the lawn.
	var distance:=from.distance_to(to)
	if distance>.75: return
	var strokes:=maxi(1,ceili(distance/.14))
	for i in range(1,strokes+1):
		terrain.paint(from.lerp(to,float(i)/strokes),DECK_RADIUS)

func _fit_arms() -> void:
	var current := town.get("arena_avatar") as Node3D
	if not is_instance_valid(current): return
	if current!=avatar:
		avatar=current
		var found:=avatar.find_children("*","Skeleton3D",true,false)
		rig=found.front() as Skeleton3D if not found.is_empty() else null
		arms.clear()
		if rig!=null:
			arms.assign([rig.find_bone("arm-left"),rig.find_bone("arm-right")])
	avatar.rotation.y=yaw+PI-player.global_rotation.y
	if not is_instance_valid(rig): return
	for i in arms.size():
		var b:=arms[i]
		if b<0: continue
		var point:=mower.to_global(Vector3(.235 if i==0 else -.235,1.034,.925))
		var parent:=rig.get_bone_global_pose(rig.get_bone_parent(b))
		var aim: Vector3=(rig.global_transform*parent).affine_inverse()*point-rig.get_bone_pose_position(b)
		if aim.length_squared()>.001:
			rig.set_bone_pose_rotation(b,rig.get_bone_pose_rotation(b).slerp(Quaternion(Vector3.DOWN,aim.normalized()),.9))

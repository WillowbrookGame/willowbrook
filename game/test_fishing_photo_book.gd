extends SceneTree
## Run headlessly: godot --headless --path . --script res://game/test_fishing_photo_book.gd
const Fishing = preload("res://game/fishing_game.gd")
const Schema = preload("res://game/network/browser/message_schema.gd")
const Profile = preload("res://game/progression/profile.gd")
const PhotoBook = preload("res://game/photo_book_ui.gd")
const BEACH_SCENE := "res://game/beach.tscn"
const THUMB_PATH := "res://game/fish_thumbs/"


class MockAccount extends Node:
	signal fishing_reply(message: Dictionary)
	signal star_balance_changed(balance: int)
	var balance := 0
	var admitted := true
	var snapshot_data: Dictionary = {}
	var last_request_id := ""
	var server_now := 100.0

	func send_fishing(_operation: String, request_id: String, _fields: Dictionary = {}) -> bool:
		last_request_id = request_id
		return true

	func fishing_snapshot() -> Dictionary:
		return snapshot_data

	func fishing_world() -> Dictionary:
		return {}

	func saved_stars() -> int:
		return balance

	func fishing_now() -> float:
		return server_now

	func fishing_peer(_id: int) -> Node3D:
		return null

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var pid := OS.get_process_id()
	var legacy_path := "user://fishing-book-legacy-%d.cfg" % pid
	var town_path := "user://fishing-book-town-%d.cfg" % pid

	# 1. Old standalone save without fish_discovered loads cleanly and does NOT infer from bag.
	var old_cfg := ConfigFile.new()
	old_cfg.set_value("profile", "fish", ["goldfish", "clownfish"])
	old_cfg.set_value("profile", "stars", 12)
	old_cfg.save(legacy_path)
	var legacy_game := Fishing.new(legacy_path, 7)
	_check(legacy_game.inventory.size() == 2, "Old standalone save loads fish bag")
	_check(legacy_game.discovered.is_empty(), "Old standalone save does not infer discoveries from fish bag")

	# 2. Old shared town profile without fish_discovered loads cleanly and does NOT infer from bag.
	var town_cfg := ConfigFile.new()
	town_cfg.set_value("profile", "version", Profile.PROFILE_VERSION)
	town_cfg.set_value("profile", "data", {
		"stars": 5, "fish": ["tetra"], "fishing_migrated": true, "employed": "", "memberships": [],
		"classes": {}, "home": {}, "loan": {}, "pet": {}, "furniture": [], "furniture_stock": {},
		"deliveries": [], "portfolio": {}, "job": {"stage": "none", "deliveries": 0},
		"work": {}, "work_completed": {}, "starter": {"completed": {}, "rewarded": {}, "run": {}},
	})
	town_cfg.save(town_path)
	var town_profile := Profile.new(town_path, 11)
	var game := Fishing.new("", 57)
	game.attach_town_profile(town_profile)
	_check(game.inventory == ["tetra"], "Old shared town profile loads fish bag")
	_check(game.discovered.is_empty(), "Old shared town profile does not infer discoveries from fish bag")

	# 3. Catching reveals species once, persists with town profile, and stays revealed after selling.
	game.start_population()
	game.equip_pole()
	var shadow: Vector3 = game.population[0].position
	var expected_species: String = game.population[0].type
	_check(game.cast_at(shadow).ok, "Cast at fish shadow succeeds")
	var bite_at: float = game.line.bite_at
	game.advance(bite_at + 0.05)
	_check(game.reel().ok and game.discovered.is_empty(), "Hook alone does not reveal species")
	var catch_res: Dictionary = {}
	var prior := false
	for i in Fishing.REEL_STEPS:
		prior = float(game.line.reel.tension)<(.69 if prior else .29)
		game.set_reeling_held(prior)
		catch_res = game.advance(Fishing.REEL_STEP)
		if game.line.is_empty(): break
	_check(catch_res.ok and bool(catch_res.get("new_discovery", false)), "First catch marks species as new discovery")
	_check(game.is_discovered(expected_species) and game.discovered_count() == 1, "Discovered species recorded once")

	# Sell all fish and reload from disk.
	var quote: Dictionary = game.sale_preview()
	_check(quote.ok and game.confirm_sale().ok, "Sale succeeds")
	_check(game.inventory.is_empty(), "Fish bag cleared after sale")
	_check(game.is_discovered(expected_species), "Discovery remains after selling")

	var reloaded_profile := Profile.new(town_path, 11)
	var reloaded_game := Fishing.new("", 57)
	reloaded_game.attach_town_profile(reloaded_profile)
	_check(reloaded_game.inventory.is_empty(), "Reloaded bag remains empty after sale")
	_check(reloaded_game.is_discovered(expected_species) and reloaded_game.discovered_count() == 1, "Discovery persists across reload after sale")

	# 4. PhotoBook UI: single tab hides tab bar, shows discovered vs ???, and fits 360x640 & 640x360.
	var host := CanvasLayer.new()
	root.add_child(host)
	var book := PhotoBook.new()
	host.add_child(book)

	var entries: Array[Dictionary] = []
	for fish: Dictionary in Fishing.CATALOG:
		var id := String(fish.id)
		entries.append({
			"id": id,
			"name": String(fish.name),
			"thumb": THUMB_PATH + id + ".png",
			"discovered": reloaded_game.is_discovered(id),
		})
	book.configure_tabs([{
		"id": "fishing",
		"label": "Fishing",
		"title": "Fishing Photo Book",
		"entries": entries,
	}])
	book.open("fishing")
	await process_frame

	var tab_bar := book.find_child("BookTabs", true, false) as Control
	var progress := book.find_child("BookProgress", true, false) as Label
	var panel := book.find_child("BookPanel", true, false) as Control
	var grid := book.find_child("EntryGrid", true, false) as GridContainer
	_check(tab_bar != null and not tab_bar.visible, "Single-tab book hides tab bar (no empty Reef tab)")
	_check(progress != null and progress.text == "1 / 35 discovered", "Book progress reflects discovered count")
	var found_card := book.find_child("Entry_" + expected_species, true, false)
	var found_caption := found_card.find_child("Caption", true, false) as Label if found_card != null else null
	var hidden_species := "goblinshark" if expected_species != "goblinshark" else "goldfish"
	var hidden_card := book.find_child("Entry_" + hidden_species, true, false)
	var hidden_caption := hidden_card.find_child("Caption", true, false) as Label if hidden_card != null else null
	_check(found_caption != null and found_caption.text != "???", "Discovered species displays its real name")
	_check(hidden_caption != null and hidden_caption.text == "???", "Undiscovered species displays ???")

	# Narrow 360x640 viewport fit check.
	root.size = Vector2i(360, 640)
	await process_frame
	var view_rect := book.get_viewport().get_visible_rect()
	var panel_rect := panel.get_global_rect()
	_check(grid.columns == 2, "360px viewport uses 2-column grid")
	_check(panel_rect.position.x >= 0.0 and panel_rect.end.x <= view_rect.size.x + 1.0 and panel_rect.end.y <= view_rect.size.y + 1.0, "Book fits cleanly in 360x640 viewport: %s in %s" % [panel_rect, view_rect.size])

	# Short 640x360 landscape viewport fit check.
	root.size = Vector2i(640, 360)
	await process_frame
	view_rect = book.get_viewport().get_visible_rect()
	panel_rect = panel.get_global_rect()
	_check(panel_rect.position.x >= 0.0 and panel_rect.end.x <= view_rect.size.x + 1.0 and panel_rect.end.y <= view_rect.size.y + 1.0, "Book fits cleanly in 640x360 viewport: %s in %s" % [panel_rect, view_rect.size])

	# Multi-tab readiness check (for future Reef tab).
	book.configure_tabs([
		{"id": "fishing", "label": "Fishing", "title": "Fishing Photo Book", "entries": entries},
		{"id": "reef", "label": "Reef", "title": "Reef Photo Book", "entries": []},
	])
	book.open("reef")
	await process_frame
	_check(tab_bar.visible and book.active_tab_id() == "reef", "Multi-tab mode reveals tab bar and opens requested tab")

	host.queue_free()

	# 5. Beach scene integration with simulated account: disconnect closes & clears book;
	#    pending fishing request disables book button so landing cannot be swallowed.
	if change_scene_to_file(BEACH_SCENE) == OK:
		await scene_changed
		var beach := current_scene
		var fishing_ui: Node3D = beach.fishing_ui
		var mock := MockAccount.new()
		mock.snapshot_data = {"equipped": true, "inventory": [], "discovered": ["goldfish"], "_received_at": 100.0}
		beach.add_child(mock)
		fishing_ui.use_fishing_account(mock)
		await physics_frame
		await physics_frame
		_check(fishing_ui.game.discovered == ["goldfish"], "Beach syncs discovered species from account snapshot")
		mock.balance = 6
		mock.star_balance_changed.emit(mock.balance)
		_check(fishing_ui.stats.text.ends_with("Saved Stars: 6"), "Reef reward refreshes the balance without a fishing tick")

		# Open book, then drop admission -> book closes and clears stale discoveries.
		fishing_ui.open_photo_book()
		await process_frame
		var beach_book: Control = fishing_ui.photo_book
		var beach_progress := beach_book.find_child("BookProgress", true, false) as Label
		_check(beach_book.visible and beach_progress.text == "1 / 35 discovered", "Beach Fish Book opens with synced discoveries")
		mock.admitted = false
		await physics_frame
		await physics_frame
		_check(not beach_book.visible and not fishing_ui.is_modal_open(), "Disconnect closes open Fish Book")
		_check(beach_progress.text == "0 / 35 discovered", "Disconnect clears stale account discoveries from Fish Book")
		var beach_grid := beach_book.find_child("EntryGrid", true, false) as GridContainer
		var first_card := beach_grid.get_child(0)
		for _step in range(5):
			await physics_frame
		_check(is_instance_valid(first_card) and beach_grid.get_child(0) == first_card, "Staying disconnected does not rebuild Fish Book cards every frame")

		# Reconnect and start a pending reel request -> book button disabled and cannot open over landing.
		mock.admitted = true
		mock.snapshot_data = {"equipped": true, "inventory": [], "discovered": ["goldfish"], "_received_at": 200.0}
		await physics_frame
		await physics_frame
		var cast := {"id":"000000000000000000000001","fishId":"000000000000000000000002","x":-7,"z":-6,"startedAt":1000,"landAt":1580,"nibbles":[4500],"biteAt":5600,"expiresAt":23650,"reel":{"start":5650,"step":101,"tension":.22,"progress":.992,"heldUntil":114,"red":0}}
		_check(Schema._fish_cast(cast),"Tension visual snapshot validates")
		cast.reel.tension = 1.25
		_check(not Schema._fish_cast(cast),"Out-of-range tension is refused")
		cast.reel.tension = .22
		mock.snapshot_data["cast"] = cast
		mock.server_now = 10800
		fishing_ui.cast_origin = beach.player.global_position
		fishing_ui.tick(.016,true)
		_check(fishing_ui.reel_hud.visible and fishing_ui.game.line.reel.progress >= 1.0,"Server checkpoint projects progress from active lease")
		_check(not mock.last_request_id.is_empty(), "A full browser meter automatically asks the server to settle")
		_check(fishing_ui.book_button.disabled, "Fish Book button is disabled while a fishing request is pending")
		fishing_ui.open_photo_book()
		_check(not beach_book.visible, "Fish Book cannot open while a fishing request is pending")
		mock.snapshot_data = {"equipped": true, "inventory": [{"type": "tetra"}], "discovered": ["goldfish", "tetra"], "_received_at": 300.0}
		mock.fishing_reply.emit({"requestId": mock.last_request_id, "operation": "reel", "ok": true, "text": "Caught a Tetra!", "caught": {"type": "tetra"}, "newDiscovery": true})
		await process_frame
		_check(not fishing_ui.book_button.disabled, "Fish Book button re-enables after fishing reply arrives")
		_check(not fishing_ui.overlay.visible and not beach_book.visible and is_instance_valid(fishing_ui.landed), "A server catch lands in the world without opening a modal")

		_check(fishing_ui.guide._species == "Tetra" and fishing_ui.guide._worth.contains("New in Fish Book"), "Server catch shows the discovery on the landing card")

		# 6. Full Beach HUD overlap check with touch controls visible in portrait, compact and landscape layouts.
		fishing_ui.close_modal()
		fishing_ui._finish_landing()
		var hud := beach.get_node("WorldHUD") as CanvasLayer
		var jump_btn := hud.get_node_or_null("Jump") as Control
		var move_stick := hud.get_node_or_null("MovementThumbstick") as Control
		var cam_stick := hud.get_node_or_null("CameraThumbstick") as Control
		for ctrl: Control in [jump_btn, move_stick, cam_stick]:
			if ctrl != null:
				ctrl.show()
		fishing_ui._note("Watch the bobber.")
		for vp_size: Vector2i in [Vector2i(360, 640), Vector2i(320, 320), Vector2i(390, 320), Vector2i(640, 360)]:
			root.size = vp_size
			await process_frame
			await physics_frame
			await process_frame
			var vp_rect := beach.get_viewport().get_visible_rect()
			var book_rect: Rect2 = fishing_ui.book_button.get_global_rect()
			_check(book_rect.position.x >= 0.0 and book_rect.position.y >= 0.0 and book_rect.end.x <= vp_rect.size.x and book_rect.end.y <= vp_rect.size.y, "Fish Book button inside %s viewport: %s" % [vp_size, book_rect])
			for pair: Array in [
				["Jump", jump_btn],
				["Cast", fishing_ui.cast_button],
				["Put Away", fishing_ui.put_away_button],
				["MovementThumbstick", move_stick],
				["CameraThumbstick", cam_stick],
				["Stats", fishing_ui.stats],
				["Status", fishing_ui.status],
			]:
				var other: Control = pair[1]
				if other != null and other.visible:
					var other_rect := other.get_global_rect()
					if pair[0] in ["Jump","Cast","Put Away","MovementThumbstick","CameraThumbstick"]:
						_check(not fishing_ui.reel_hud.get_global_rect().intersects(other_rect),"Reel gauge overlaps %s at %s" % [pair[0],vp_size])
					_check(not book_rect.intersects(other_rect), "Fish Book button overlaps %s at %s: book=%s other=%s" % [pair[0], vp_size, book_rect, other_rect])
		beach.queue_free()
		await process_frame
		await create_timer(.2).timeout
	else:
		_check(false, "Failed to load beach scene for account integration test")

	for p: String in [legacy_path, legacy_path + ".bak", town_path, town_path + ".bak"]:
		var abs_path := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_path):
			DirAccess.remove_absolute(abs_path)

	if failures == 0:
		print("PASS: Fishing Photo Book persistence, old-save safety, sale retention, and responsive UI")
	quit(failures)


func _check(result: bool, detail: String) -> void:
	if not result:
		failures += 1
		push_error(detail)

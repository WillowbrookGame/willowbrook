extends SceneTree

const PROFILE := preload("res://game/progression/profile.gd")
const SESSION := preload("res://game/network/browser/account_session.gd")


class Board extends "res://game/progression/town_progression.gd":
	var session: Node

	func _account() -> Node:
		return session


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var board := Board.new()
	root.add_child(board)
	var hud := CanvasLayer.new()
	board.add_child(hud)
	board._host = board
	board._profile = PROFILE.new("")
	board._create_hud(hud)
	var account := SESSION.new()
	board.add_child(account)
	board.session = account
	account._class_state = {
		"park":{"tier":2,"reward":13}, "delivery":{"tier":1,"reward":5},
		"bank":{"tier":3,"reward":10}, "library":{"tier":2,"reward":8},
		"nursery":{"tier":3,"reward":10}, "salon":{"tier":3,"reward":10}, "singing":{"tier":3,"reward":10}
	}
	var expected := {"park":13,"delivery":5,"bank":10,"library":8,"nursery":1,"salon":1,"singing":2}
	for id: String in expected:
		board._jobs.select(board._profile.job_names().find(id))
		board._refresh_board()
		var pay := "%d %s per shift" % [expected[id],"star" if expected[id] == 1 else "stars"]
		if board._guide.text.get_slice("\n",0) != pay:
			push_error("Unexpected online pay for " + id + " in " + board._guide.text)
			quit(1)
			return
	board._jobs.select(board._profile.job_names().find("park"))
	account._class_state.clear()
	board._refresh_board()
	if not board._guide.text.begins_with("Waiting for server pay"):
		push_error("Missing online pay exposed a local rate")
		quit(1)
		return
	board.session = null
	board._refresh_board()
	if not board._guide.text.begins_with("8 stars per shift"):
		push_error("Offline board lost the local mowing rate")
		quit(1)
		return
	print("PASS Job Board displays online raises, fixed payouts and local offline pay")
	quit()

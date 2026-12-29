extends "res://voyage_trial.gd"
## Paired browser exercise. Both clients run normal physics, rendering and input.
var lead := false
var logged := {}
var user := 0
var held_since := 0
var drop_until := 0
var identity := ""
var start_craft := 0
var restored_home := false

func setup(game,args: PackedStringArray) -> void:
	super.setup(game,args)
	lead = "lead" in args

func once(label: String) -> bool:
	if logged.has(label): return false
	logged[label] = true
	mark(label)
	return true

func tap(key: String,label: String) -> void:
	if not client.buttons.has(key) or not once(label): return
	client._touch(key,true)
	client._touch(key,false)

func drop(label: String) -> void:
	if not once(label): return
	drop_until = Time.get_ticks_msec()+1300
	client.resume_at = drop_until
	client.ws.close()

func nearest_waypoint(pos: Vector2) -> void:
	# The outbound route doubles back near the pier. A new driver must start
	# at the boat's current leg instead of replaying the departure turn.
	var points: Array = client.routes.paths.outbound
	var best := INF
	for i in range(82,points.size()):
		var distance := pos.distance_squared_to(Vector2(points[i][0],points[i][1]))
		if distance<best:
			index = i
			best = distance

func delay_landing() -> bool:
	if lead or logged.has("ack"): return false
	if client.state.pending:
		if not held_since:
			held_since = Time.get_ticks_msec()
			once("delayed")
		if Time.get_ticks_msec()-held_since>1200:
			once("ack")
			return false
	return true

func observe() -> void:
	if done: return
	var s: Dictionary = client.state
	var ids := {}
	var pets := {}
	for row in s.riders:
		if ids.has(row.id): return finish(false)
		ids[row.id] = true
		if client.figures.has(row.id):
			var actor: Node3D = client.figures[row.id]
			if actor.get_child_count()!=2 or actor.get_child(1).get_meta("species")!=row.pet: return finish(false)
			pets[row.id] = row.pet
	if not ids.has(s.player) or user!=int(s.player) or identity!=s.pets.activeId: return finish(false)
	if s.aboard and not s.adrift and s.passenger:
		if not pets.has(s.player) or pets.size()<2: return finish(false)
		once("crew_visible")
	if s.adrift:
		if absf(s.boat.speed)>.001: return finish(false)
		if client.buttons.has("take") and client.buttons.has("tow"): once("choice")
	if s.waiting: once("held")
	if s.ships.size()>1: once("two_boats")
	if s.ashore and client.walking:
		if client.figures.has(s.player) or not client.rally.outdoor_pets._outside: return finish(false)
		once("owner_pet")
	if phase=="rescued" and not s.aboard and not s.ashore and s.port=="home":
		if once("home_again"):
			drop("reconnect_home")
			return
		if Time.get_ticks_msec()>drop_until+450:
			once("restored_home")
			var ok: bool = s.garage==original and s.writes==0 and s.visits==2 and not s.craft
			for label in (["crew_visible","swapped","passenger_drop","choice","regained","held","owner_pet"] if lead else ["crew_visible","driving","captain_drop","hand_back","delayed","ack","owner_pet","reconnect_snow"]):
				if not logged.has(label): ok = false
			finish(ok and (saw_entry or not lead))

func walk(dt: float) -> void:
	if not lead or phase=="rescued": return
	if phase=="back":
		if client.buttons.has("home"):
			tap("home","rescue")
			change("rescued")
		return
	super.walk(dt)

func sail() -> void:
	if done: return
	var s: Dictionary = client.state
	if not user:
		user = int(s.player)
		identity = s.pets.activeId
		original = s.garage.duplicate(true)
		change("pier_wait")
	client._send({"op":"idle"})
	if phase=="rescued": return
	if s.ashore:
		if not client.walking: return
		if not lead:
			if phase!="snow_visit": change("snow_visit")
			if Time.get_ticks_msec()-mark_tick>800: drop("reconnect_snow")
			if logged.has("reconnect_snow") and Time.get_ticks_msec()>drop_until+1000 and client.buttons.has("home"):
				tap("home","rescue")
				change("rescued")
		return
	if not s.aboard:
		if start_craft: return finish(false)
		if lead:
			tap("board","board")
		elif s.invite:
			tap("ride","join")
		return
	if not start_craft: start_craft = int(s.craft)
	if int(s.craft)!=start_craft: return finish(false)
	if lead and not logged.has("depart"):
		if not s.passenger:
			tap("invite","offered")
			return
		once("depart")
		change("untie")
	var dist := Vector2(s.boat.x+48,s.boat.z-151).length()
	if lead and not s.helm:
		once("swapped")
		if dist>95: drop("passenger_drop")
		return
	if not s.helm: return
	if lead and dist>64 and not logged.has("swapped"):
		tap("swap","pass_helm")
		return
	if lead and logged.has("swapped") and once("regained"):
		nearest_waypoint(Vector2(s.boat.x,s.boat.z))
	if not lead:
		if once("driving"):
			nearest_waypoint(Vector2(s.boat.x,s.boat.z))
			change("outbound")
		if dist>155 and not logged.has("captain_drop"):
			drop("captain_drop")
			return
		if dist>204:
			tap("swap","hand_back")
			return
	if not s.pending: super.sail()

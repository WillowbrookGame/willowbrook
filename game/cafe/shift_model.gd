extends RefCounted
## Deterministic practice shift; no profile, wallet or network mutations.
const FOOD := ["Grilled cheese", "Tomato soup"]
const COOK := [4.0, 6.0]
const PLATE_WINDOW := 6.0
const PATIENCE := 21.0
const END := 74.0
const ARRIVALS := [[0.0,0],[3.5,1],[12.0,0],[16.0,1],[25.0,1],[28.0,0],[40.0,0],[43.0,1],[51.0,0],[53.0,1]]
const GOAL := 7
enum {EMPTY, COOKING, READY, BURNT}
var state: Array[int] = [EMPTY, EMPTY]
var deadline: Array[float] = [0.0, 0.0]
var plated: Array[bool] = [false, false]
var tickets: Array[Dictionary] = [{},{},{}]
var time := 0.0
var arrival := 0
var served := 0
var missed := 0
var burnt := 0
var tips := 0
var started := false
var finished := false
var notice := ""

func start() -> void:
	state.assign([EMPTY, EMPTY])
	deadline.assign([0.0, 0.0])
	plated.assign([false, false])
	tickets.assign([{},{},{}])
	time = 0.0
	arrival = 0
	served = 0
	missed = 0
	burnt = 0
	tips = 0
	started = true
	finished = false
	notice = "First order in! Start at the matching station."
	tick(0.0)

func tick(delta: float) -> void:
	if not started or finished: return
	time = minf(time + maxf(0.0,delta), END)
	for i in state.size():
		if state[i] == COOKING and time >= deadline[i]:
			state[i] = READY
			deadline[i] += PLATE_WINDOW
		if state[i] == READY and time >= deadline[i]:
			state[i] = BURNT
			burnt += 1
			notice = "%s overcooked. Clear the station and try again." % FOOD[i]
	for i in tickets.size():
		if not tickets[i].is_empty() and time >= tickets[i].expires:
			tickets[i] = {}
			missed += 1
			notice = "A customer left. Keep an eye on the patience bars."
	while arrival < ARRIVALS.size() and time >= ARRIVALS[arrival][0]:
		var slot := tickets.find({})
		var order: Array = ARRIVALS[arrival]
		var expiry: float = minf(order[0]+PATIENCE,END)
		if slot < 0: break
		arrival += 1
		if expiry <= time:
			missed += 1
		else:
			tickets[slot] = {"dish":int(order[1]),"expires":expiry}
	if time >= END or (arrival == ARRIVALS.size() and tickets.count({}) == tickets.size()):
		finished = true

func station(i: int) -> void:
	if not started or finished or i < 0 or i >= state.size(): return
	match state[i]:
		EMPTY:
			if plated[i]:
				notice = "Serve the plated %s first." % FOOD[i].to_lower()
				return
			state[i] = COOKING
			deadline[i] = time + COOK[i]
			notice = "%s is cooking. You can start another dish." % FOOD[i]
		READY:
			state[i] = EMPTY
			plated[i] = true
			notice = "%s plated. Tap the matching order to serve." % FOOD[i]
		BURNT:
			state[i] = EMPTY
			notice = "Station clear. Ready for a fresh dish."

func serve(slot: int) -> bool:
	if not started or finished or slot < 0 or slot >= tickets.size() or tickets[slot].is_empty(): return false
	var i: int = tickets[slot].dish
	if not plated[i]:
		notice = "%s isn't plated yet." % FOOD[i]
		return false
	if tickets[slot].expires - time >= 10.0: tips += 1
	tickets[slot] = {}
	plated[i] = false
	served += 1
	notice = "Order served! Nice work."
	tick(0.0)
	return true

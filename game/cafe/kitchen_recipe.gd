extends RefCounted
## Independent skillet and stockpot, with shared customer timing. No account writes.
enum {PREP, RAW, SIDE_ONE, SIDE_TWO, PLATED, BURNT}
const SOUP_TIME := 5.5
const SOUP_BATCH := 3
const SIDE_ONE_TIME := 3.4
const SIDE_TWO_TIME := 2.8
const BURN_WINDOW := 6.0
const ORDER_LIMIT := 38.0
const COMBO_LIMIT := 52.0
const TOAST := 1
const SOUP := 2
const COMBO := TOAST | SOUP
const LEMONADE := 4
const SHIFT_ORDERS := 3

var ticket := TOAST
var delivered := 0
var ticket_closed := false
var earned_stars := 0
var glass_full := false
var soup_order: bool:
	get: return ticket==SOUP
var soup_started := -1.0
var soup_portions := 0
var soup_bowled := false
var first_order_waits := true # The separate 2D practice still teaches without a clock.
var order_limit := SHIFT_ORDERS # Zero keeps customers coming until the player clocks out.
var stage := PREP
var buttered := false
var cheese := false
var time := 0.0
var cook_started := 0.0
var customer_since := 0.0
var served := 0
var missed := 0
var spoiled := 0
var finished := false
var notice := ""

func reset_sandwich() -> void:
	stage = PREP
	buttered = false
	cheese = false

func reset() -> void:
	reset_sandwich()
	set_ticket(TOAST)
	earned_stars=0
	glass_full=false
	soup_started=-1.0
	soup_portions=0
	soup_bowled=false
	time = 0.0
	customer_since = 0.0
	served = 0
	missed = 0
	spoiled = 0
	finished = false
	notice = ""

func tick(delta: float, customer_waiting := true) -> void:
	if finished: return
	time += maxf(0.0,delta)
	if soup_started>=0.0 and time-soup_started>=SOUP_TIME:
		soup_started=-1.0
		soup_portions=SOUP_BATCH
	if stage in [SIDE_ONE,SIDE_TWO] and elapsed() >= cook_duration()+BURN_WINDOW:
		stage = BURNT
		spoiled += 1
		notice = "Overdone! Drag the sandwich to the scrap bowl."
	# The separate practice can give players an untimed first order.
	if customer_waiting and not ticket_closed and patience() <= 0.0:
		ticket_closed=true
		missed += 1
		_next("That customer left. The next order is up.")
		if order_limit>0: ticket_closed=false # The 2D practice advances immediately.

func _next(message: String) -> void:
	customer_since = time
	finished = order_limit > 0 and served + missed >= order_limit
	notice = message

func patience() -> float:
	return 1.0 if first_order_waits and served + missed == 0 else clampf(1.0-(time-customer_since)/ticket_limit(),0.0,1.0)

func elapsed() -> float:
	return maxf(0.0,time-cook_started)

func cook_duration() -> float:
	return SIDE_ONE_TIME if stage == SIDE_ONE else SIDE_TWO_TIME

func golden() -> bool:
	return stage in [SIDE_ONE,SIDE_TWO] and elapsed() >= cook_duration()

func set_ticket(kind: int) -> void:
	ticket=kind
	delivered=0
	ticket_closed=false
	notice=""

func ticket_limit() -> float:
	return COMBO_LIMIT if ticket==COMBO else ORDER_LIMIT

func needs(dish: int) -> bool:
	return not finished and not ticket_closed and (ticket & dish)!=0 and (delivered & dish)==0

func ready_to_serve(dish: int) -> bool:
	if not needs(dish): return false
	match dish:
		TOAST: return stage==PLATED
		SOUP: return soup_bowled
		LEMONADE: return glass_full
	return false

func pour_lemonade(source: String, target: String) -> bool:
	if finished or glass_full or source!="pitcher" or target!="glass": return false
	glass_full=true
	return true

func serve_dish(dish: int) -> bool:
	if not ready_to_serve(dish): return false
	match dish:
		TOAST: reset_sandwich()
		SOUP: soup_bowled=false
		LEMONADE: glass_full=false
	delivered|=dish
	if delivered==ticket:
		ticket_closed=true
		served+=1
		earned_stars+=3 if ticket==COMBO else 2
		_next("Order up! The customer got everything they ordered.")
		if order_limit>0: # The 2D practice advances immediately.
			delivered=0
			ticket_closed=false
	return true

func can_start_soup() -> bool:
	return soup_started<0.0 and soup_portions==0

func soup_ready() -> bool:
	return soup_portions>0

func soup_expected() -> Array[String]:
	if soup_bowled and needs(SOUP): return ["soup_meal","serve"]
	if not soup_bowled and soup_ready(): return ["ladle","soup_bowl"]
	if can_start_soup(): return ["tomatoes","pot"]
	return []

func soup_drop(source: String, target: String) -> bool:
	if finished: return false
	if source=="tomatoes" and target=="pot" and can_start_soup():
		soup_started=time
		return true
	if source=="ladle" and target=="soup_bowl" and soup_ready() and not soup_bowled:
		soup_portions-=1
		soup_bowled=true
		return true
	return false

func expected() -> Array[String]:
	if finished: return []
	match stage:
		PREP:
			if not buttered: return ["butter","board"]
			if not cheese: return ["cheese","board"]
			return ["lid","board"]
		RAW: return ["sandwich","skillet"]
		SIDE_ONE: return ["spatula","skillet"]
		SIDE_TWO: return ["sandwich","plate"]
		PLATED: return ["plated","serve"]
		BURNT: return ["sandwich","scrap"]
	return []

func hint() -> String:
	if finished: return "Kitchen closed! %d served, %d missed, %d overdone." % [served,missed,spoiled]
	if stage == SIDE_ONE and not golden(): return "Let the first side turn golden."
	if stage == SIDE_TWO and not golden(): return "Give the other side a moment."
	return {
		"butter":"Drag butter onto the bread.",
		"cheese":"Drag cheese onto the buttered bread.",
		"lid":"Drag the second slice onto the sandwich.",
		"spatula":"Drag the spatula over the skillet to flip.",
		"sandwich":"Drag the sandwich into the skillet." if stage == RAW else ("Drag onto the plate." if stage == SIDE_TWO else "Drag to the scrap bowl."),
		"plated":"Drag the plate to the customer."
	}.get(expected()[0],"")

func drop(source: String, target: String) -> bool:
	if finished: return false
	notice = ""
	if source=="plated" and target=="serve": return serve_dish(TOAST)
	if stage == SIDE_ONE and target == "skillet" and source == "spatula" and not golden():
		notice = "Not golden yet. Give it another moment."
		return false
	if stage == SIDE_TWO and target == "plate" and source == "sandwich" and not golden():
		notice = "Let the second side finish first."
		return false
	if expected() != [source,target]:
		notice = hint()
		return false
	match source:
		"butter": buttered = true
		"cheese": cheese = true
		"lid": stage = RAW
		"spatula":
			stage = SIDE_TWO
			cook_started = time
		"sandwich":
			match stage:
				RAW:
					stage = SIDE_ONE
					cook_started = time
				SIDE_TWO: stage = PLATED
				BURNT: reset_sandwich()
	return true

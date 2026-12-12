extends RefCounted
## One board trick at a time; the rider can keep spinning independently.
enum Trick { NONE, KICKFLIP, HEELFLIP, POP_SHOVE_IT, INDY, MELON }

const NAMES := ["", "Kickflip", "Heelflip", "Pop Shove-it", "Indy Grab", "Melon Grab"]
# Grabs complete their reach, hold, and release in a shorter window than flips.
const TIMES := [0.0, 0.43, 0.43, 0.38, 0.28, 0.28]
var active := Trick.NONE
var elapsed := 0.0
var reversed := false
var landed := ""
var _chain: Array[String] = []

func reset() -> void:
	active = Trick.NONE
	elapsed = 0.0
	landed = ""
	_chain.clear()

func request(trick: int) -> bool:
	if active != Trick.NONE or trick <= Trick.NONE or trick >= NAMES.size() or _chain.size() >= 4:
		return false
	active = trick
	elapsed = 0.0
	return true

func step(delta: float) -> void:
	if active == Trick.NONE:
		return
	elapsed += delta
	if elapsed >= TIMES[active]:
		_chain.append(NAMES[active])
		if active == Trick.POP_SHOVE_IT:
			reversed = not reversed
		active = Trick.NONE

func live_label() -> String:
	var result := " + ".join(_chain)
	if active != Trick.NONE:
		return NAMES[active] if result.is_empty() else result + " + " + NAMES[active]
	return result

func finish(clean: bool) -> void:
	landed = " + ".join(_chain) if clean else ""
	_chain.clear()
	active = Trick.NONE

func can_land() -> bool:
	# Every trick must finish before contact, including releasing either grab.
	return active == Trick.NONE

func progress() -> float:
	return 0.0 if active == Trick.NONE else clampf(elapsed / TIMES[active], 0.0, 1.0)

func pose_weight() -> float:
	var p := progress()
	return smoothstep(0.0, 0.25, p) * (1.0 - smoothstep(0.66, 1.0, p))

func board_basis() -> Basis:
	var p := progress()
	var stance := Basis(Vector3.UP, PI if reversed else 0.0)
	match active:
		Trick.KICKFLIP, Trick.HEELFLIP:
			return Basis(Vector3.FORWARD, TAU * smoothstep(0.0, 1.0, p) * (1.0 if active == Trick.KICKFLIP else -1.0)) * stance
		Trick.POP_SHOVE_IT:
			return Basis(Vector3.UP, PI * smoothstep(0.0, 1.0, p)) * stance
		Trick.INDY, Trick.MELON:
			return Basis(Vector3.FORWARD, pose_weight() * (0.32 if active == Trick.INDY else -0.32)) * stance
	return stance

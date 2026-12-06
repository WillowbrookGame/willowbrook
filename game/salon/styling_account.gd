extends Node
## Keep the animation responsive while sending validated steps in order.
signal paid(earned: int)
signal notice(message: String)
var session: Node
var request := ""
var order_kind := ""
var color := 0
var actions: Array[Dictionary] = []
var _order_ready := false
var active := false
var finishing := false
var confirmed := 0
var pending := ""
var deadline := 0

func attach(account: Node) -> void:
	session = account
	session.salon_reply.connect(_reply)

func reset(trim: bool, ribbon: int) -> void:
	request = Crypto.new().generate_random_bytes(12).hex_encode()
	order_kind = "trim" if trim else "ribbon"
	color = ribbon
	actions.clear()
	_order_ready = false
	finishing = false
	confirmed = 0
	pending = ""
	deadline = 0

func record(tool: String, target: int) -> void:
	actions.append({"tool":tool,"target":target})

func finish() -> void:
	finishing = true

func _process(_delta: float) -> void:
	if not active or request.is_empty() or Time.get_ticks_msec()<deadline: return
	var payload := {"request":request}
	if not _order_ready:
		pending = "start"
		payload.merge({"kind":order_kind,"color":color})
	elif confirmed<actions.size():
		pending = "step"
		payload.merge(actions[confirmed])
		payload["step"] = confirmed+1
	elif finishing:
		pending = "finish"
	else:
		return
	deadline = Time.get_ticks_msec()+1000
	if not session.salon_command(pending,payload) and finishing:
		notice.emit("Waiting to reconnect and save your Star.")

func _reply(m: Dictionary) -> void:
	if m.get("request")!=request or m.get("operation")!=pending or pending.is_empty(): return
	if m.get("ok")!=true:
		if m.get("restart")==true:
			_order_ready = false
			confirmed = 0
		if finishing: notice.emit(str(m.get("error","Waiting to save your Star.")))
		deadline = Time.get_ticks_msec()+350
		return
	if m.get("complete")==true and pending in ["start","finish"]:
		finishing = false
		_order_ready = true
		confirmed = actions.size()
		pending = ""
		paid.emit(int(m.get("earned",0)))
		return
	if pending=="step" and int(m.step)!=confirmed+1: return
	_order_ready = true
	confirmed = int(m.step)
	pending = ""
	deadline = Time.get_ticks_msec()+120

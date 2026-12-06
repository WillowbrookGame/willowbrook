extends Node
## Translate physical gestures to authenticated nursery commands. One in flight;
## retries reuse the server order ID and never add Stars locally.
signal acknowledged(operation: String, stage: int, earned: int)
signal notice(text: String)
signal reset_required()
var session: Node
var pending := {}
var request := ""
var order := ""
var deadline := 0
var opened := false

func attach(account: Node) -> void:
	session = account
	session.nursery_reply.connect(_reply)

func begin() -> void:
	if not is_instance_valid(session): return
	opened = true
	order = ""
	request = Crypto.new().generate_random_bytes(12).hex_encode()
	_send("start",{"request":request})

func close() -> void:
	if opened and is_instance_valid(session) and not request.is_empty():
		session.nursery_command("end",{"request":request})
	opened = false
	pending.clear()
	request = ""
	order = ""

func busy() -> bool:
	return not pending.is_empty() or order.is_empty()

func advance(stage: int) -> void:
	if not opened or busy(): return
	if stage < 4: _send("step",{"order":order,"step":stage+1})
	else: _send("serve",{"order":order})

func _send(operation: String, fields: Dictionary) -> void:
	pending = {"op":operation,"fields":fields}
	_retry()

func _retry() -> void:
	deadline = Time.get_ticks_msec()+1000
	if not session.nursery_command(pending.op,pending.fields):
		notice.emit("Waiting to reconnect…")

func _process(_dt: float) -> void:
	if opened and is_instance_valid(session) and not pending.is_empty() and Time.get_ticks_msec()>=deadline:
		_retry()

func _reply(message: Dictionary) -> void:
	if not opened or pending.is_empty() or message.get("operation") != pending.op: return
	var op: String = pending.op
	if op == "start" and message.get("request") != request: return
	if op != "start" and message.get("order") != order: return
	if message.get("ok") != true:
		notice.emit(str(message.get("error","Could not confirm the order.")))
		if message.get("retry") == true:
			if op == "serve":
				# Leave the completed pot visible and allow retrying its handoff.
				pending.clear()
			else:
				deadline = Time.get_ticks_msec()+275
			return
		close()
		reset_required.emit()
		return
	var step := int(message.get("step",0))
	if op == "step" and step != int(pending.fields.step): return
	pending.clear()
	if op == "start": order = str(message.order)
	acknowledged.emit(op,step,int(message.get("earned",0)))

extends "res://voyage.gd"
## Accelerated desktop streaming checks. Does not open a socket or change a save.
var failures := 0

func _connect_harbor(_port: int) -> void:
	pass

func _ready() -> void:
	super._ready()
	set_process(false)
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		if failures<8: push_error(label)

func _run() -> void:
	var around := (HOME-target).normalized()
	for slice_count in [1,7,13,45]:
		for i in slice_count:
			prepare(target+around*223.)
			await get_tree().physics_frame
		check(stage>=0,"approach did not start")
		prepare(target+around*272.)
		await get_tree().process_frame
		await get_tree().process_frame
		check(not shore_safe and stage<0 and not rally and not town,"stale landing work")
		print("REVERSED after ",slice_count," frames, nodes ",Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for key in ["willowbrook_cw","willowbrook_ccw","snowbell_cw","snowbell_ccw","eastern_detour","full_speed_reversal","outbound","marina_reversal","return"]:
		var points: Array = routes.paths[key]
		var seen := false
		for i in range(0,points.size(),10):
			var p := at(points[i])
			prepare(p)
			seen = seen or shore_safe
			check(is_instance_valid(details) or ridge.visible,"missing skyline")
			if details:
				check(proxy.visible or (is_instance_valid(rally) and rally.prepared),"missing circuit")
			if stage>=0: check(not pier_art.visible,"both ports active")
			await get_tree().physics_frame
		if key in ["outbound","marina_reversal"]: check(seen,"no ready path")
		print("SWEEP ",key," landing active ",seen," samples ",ceili(points.size()*.1))
	print("SWEEP failures ",failures)
	get_tree().quit(0 if failures==0 else 1)

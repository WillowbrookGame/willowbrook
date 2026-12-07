extends SceneTree
const DIVER := preload("res://game/scuba/diver_presentation.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: return
	push_error(label)
	failures += 1

func _run() -> void:
	var avatar := DIVER.instantiate("male-a")
	root.add_child(avatar)
	DIVER.fit(avatar)
	var bubbles := avatar.get_node("RegulatorBubbles")
	bubbles.set_process(false)
	bubbles._phase = 0.0
	var mouth := avatar.find_child("MouthRegulator",true,false) as Node3D
	bubbles._process(.07)
	_check(bubbles.multimesh.visible_instance_count == 2,"First puff emits a bubble from each vent")
	var start: Vector3 = bubbles._birth[0]
	_check(start.distance_to(mouth.to_global(Vector3(-.034,-.033,.057))) < .001,"Bubble originates at the regulator exhaust")
	var initial: Vector3 = bubbles._position_at(0,bubbles._age[0])
	avatar.position += Vector3(3,0,0)
	avatar.rotation.y += PI
	bubbles._process(.10)
	var rising: Vector3 = bubbles._position_at(0,bubbles._age[0])
	_check(bubbles.top_level and rising.y > initial.y and absf(rising.x-initial.x)<.2,"Released bubble rises without following the swimmer")
	_check(bubbles._birth[2].distance_to(mouth.to_global(Vector3(.034,-.033,.057))) < .001,"Next bubble follows the moved regulator")
	for i in 6: bubbles._process(.10)
	_check(bubbles._puff == 5 and bubbles._cursor == 10,"One clustered exhale contains ten bubbles")
	for i in 12: bubbles._process(.10)
	var high: Vector3 = bubbles._position_at(0,bubbles._age[0])
	_check(bubbles._age[0]<bubbles._ttl[0] and high.y-start.y>3.8,"Bubble remains visible nearly four meters above the regulator")
	_check(bubbles._cursor==10,"The longer trail does not emit new bubbles between exhales")
	for i in 9: bubbles._process(.10)
	_check(bubbles.multimesh.visible_instance_count == 0 and bubbles._cursor == 10,"The previous plume clears before the next exhale")
	for i in 10: bubbles._process(.10)
	_check(bubbles._puff > 0 and bubbles.multimesh.visible_instance_count > 0,"A second breath starts after the pause")
	avatar.queue_free()
	await process_frame
	if failures==0: print("PASS regulator exhale: attachment, world-space rise, discrete bursts and breathing pause")
	quit(1 if failures else 0)

extends SceneTree
## Deterministic driving comparisons. Run separately from the fast scene
## tests. "-- --full" uses all twelve seeds from the original track review.
const Race := preload("res://game/snowbell/race.gd")
enum { IDLE, GAS, TARGET, DRIFT }
const LABEL := ["No input","Gas only","Target pickups","Target pickups + drift"]
var failed := false

func _initialize() -> void:
	var count := 12 if "--full" in OS.get_cmdline_user_args() else 2
	var wins := [0,0,0,0]
	var times := [0.0,0.0,0.0,0.0]
	var near := [0.0,0.0,0.0,0.0]
	var finishes := [0,0,0,0]
	for id in 4:
		var course := Race.Course.new(id)
		for n in range(1,count+1):
			for mode in 4:
				var r := Race.new(course,n,[{}])
				var d := r.grid[0]
				while not r.done:
					r.step([_command(r,d,mode)])
					if r.tick<=0: continue
					if d.finish:
						r.settle()
						break
					for other in r.grid:
						if other!=d and absf(other.meters-d.meters)<12:
							near[mode] += Race.DT
							break
				if d.finish:
					finishes[mode] += 1
					times[mode] += d.finish
				if d.rank==1: wins[mode] += 1
	var trials := count*4
	for mode in 4:
		print("%s • %d/%d wins, %d finishes, %.2f s mean finish, %.2f s near rivals"%[
			LABEL[mode],wins[mode],trials,finishes[mode],
			times[mode]/maxi(1,finishes[mode]),near[mode]/trials])
	# These are aggregate checks for the default Rally class. Cozy deliberately
	# gives beginners a chance of a podium with very little steering.
	if wins[IDLE] or wins[TARGET]==trials or wins[DRIFT]<=wins[TARGET] or near[DRIFT]/trials<8:
		push_error("Check the pack and the reward for drifting on Rally difficulty.")
		failed = true
	quit(1 if failed else 0)

func _command(r: Race,d: Race.Driver,mode: int) -> int:
	if mode==IDLE: return 10
	var cmd := 10
	if r.tick>=-42: cmd |= Race.GAS
	if mode==GAS: return cmd
	var target := 0.0
	var curve := r.course.turn_at(d.meters+7)
	if d.next_gate<r.gates.size():
		var gate := r.gates[d.next_gate]
		if gate.m-d.meters<33 and gate.claimed_by<0:
			target = gate.x if gate.kind!=Race.BALL else (-3.9 if r.gate_lane(gate)>0 else 3.9)
	var steer := clampf((target-d.lane)*.39-d.side*.067+curve*.41,-1,1)
	cmd += roundi(steer*10)
	if mode==DRIFT and absf(curve)>.48: cmd |= Race.DRIFT
	return cmd

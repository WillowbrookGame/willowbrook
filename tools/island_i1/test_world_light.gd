extends SceneTree
## Copy this script to the connected stage and run it with --headless --script.
const Light := preload("res://game/network/browser/world_light.gd")
const Clock := preload("res://game/network/browser/world_clock.gd")
const BASE := 1798588800000
var failures := 0

func check(ok: bool, title: String) -> void:
	if ok:
		print("PASS ",title)
	else:
		printerr("FAIL ",title)
		failures += 1

func sweep(light: Light, phase: String) -> void:
	var sunset := phase == "Sunset"
	var following := "Night" if sunset else "Day"
	var clock := Clock.new({"phase":phase,"serverMs":BASE,"startMs":BASE,
		"endMs":BASE+3600000,"nextEndMs":BASE+43200000},0)
	light.update(clock,0,true)
	var last := light.weights
	var peak := 0.
	var monotonic := true
	for i in range(1,36001):
		light.update(clock,i*100)
		peak = maxf(peak,last.distance_to(light.weights))
		if (light.weights.x-last.x)*(1 if sunset else -1) < 0.: monotonic = false
		last = light.weights
	check(peak < .002 and monotonic,phase+" maximum 100 ms step "+str(peak))
	check(last == (Vector3.RIGHT if sunset else Vector3.ZERO),following+" endpoint")

func _initialize() -> void:
	var light := Light.new()
	var sand = load("res://game/ferry_art/IslandSand.scn").instantiate()
	var mat: ShaderMaterial = sand.get_node("Sand").material_override
	check(mat.shader.resource_path.ends_with("sand.gdshader"),"Streamed sand shader")
	light.tint_coast(mat)
	var original := StandardMaterial3D.new()
	var pane := light.lamp(original)
	sweep(light,"Sunset")
	check(pane.emission_energy_multiplier == 1. and not original.emission_enabled,"Isolated window glow")
	check(mat.get_shader_parameter("sky_tint").x < .6,"Moonlight on streamed sand")
	sweep(light,"Sunrise")
	light.update(null,0,true)
	check(not light.active and mat.get_shader_parameter("sky_tint") == Vector3.ONE,"Off restores daylight")
	sand.free()
	pane = null
	light.update(null,40000,true)
	check(light._panes.is_empty(),"Retire released windows")
	quit(failures)

extends RefCounted
const ART := preload("res://game/jetpack/academy_art.gd")
const SECONDS := 2.75
var cabin: Node3D
var start := Vector3.ZERO
var drift := Vector3.ZERO
var elapsed := 0.0
var active := false

func setup(host: Node3D, at: Vector3, heading: Vector3, caption: String) -> void:
	start = at
	drift = heading
	ART.station(host, at, caption)
	ART.span(host, at + Vector3.UP * 3.0, at + drift + Vector3.UP * 3.0, .034, ART.INK)
	cabin = ART.cabin(host, at)

func begin() -> void:
	active = true
	elapsed = 0.0

func tick(delta: float, camera: Camera3D) -> bool:
	elapsed += delta
	cabin.position = start + drift * smoothstep(0.0, 1.0, elapsed / SECONDS)
	camera.global_position = cabin.global_position + Vector3(6.5, 3.0, 6.1)
	camera.look_at(cabin.global_position + Vector3.UP * 1.1)
	return elapsed >= SECONDS

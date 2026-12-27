extends Resource
## A single streamable file per chamber. Only mirror angles, light paths,
## particles and the state of the door need to be set up on arrival.
@export var plinth: Mesh
@export var light: Mesh
@export var dark: Mesh
@export var prism: Mesh
@export var mirror: Mesh
@export var portal: Mesh
@export var shutter: Mesh

func bake(tint: Color,split: bool) -> void:
	const ART:=preload("res://game/scuba/cavern_art.gd")
	plinth=ART.new().plinth(tint)
	light=ART.new().star(tint,true)
	dark=ART.new().star(Color("#5373aa"))
	if split: prism=ART.new().prism(tint)
	mirror=ART.new().mirror()
	portal=ART.new().portal(tint)
	shutter=ART.new().shutter(tint)

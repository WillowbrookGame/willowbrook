extends "res://game/snowbell/shapes.gd"
## Only the top insert samples the sheet. All other geometry keeps its original
## vertex pigment. Zero UVs are reserved for the opaque untextured triangles.
var coords := PackedVector2Array()
var coat: ShaderMaterial

static func finish() -> ShaderMaterial:
	var shader := preload("res://game/balloon_climb/pigment.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("deck",true)
	mat.set_shader_parameter("treads",load("res://game/balloon_climb/art/treads.webp"))
	return mat

func _init(mat: ShaderMaterial) -> void:
	coat = mat

func insert(p: Vector3,w: float,d: float,region: int,tint: Color,amount: float) -> void:
	coords.resize(vertices.size())
	var u := Vector3.RIGHT*w
	var v := Vector3.BACK*d
	quad(p-u-v,p+u-v,p+u+v,p-u+v,Color(tint,amount))
	var start := Vector2(region%4,region/4)*.25+Vector2.ONE*(10.0/2048.0)
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		coords.append(start+uv*(492.0/2048.0))

func mesh() -> ArrayMesh:
	coords.resize(vertices.size())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surface.surface_set_material(0,coat)
	return surface

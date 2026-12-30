extends Node3D
## One outdoor view for the lifetime of Town. Inherit its viewport and World3D.
## Regions can retire independently without deleting the lens, sky or sun.
var sky: WorldEnvironment
var sun: DirectionalLight3D
var camera: Camera3D


func mount_sky(outdoors: WorldEnvironment, light: DirectionalLight3D) -> void:
	sky = outdoors
	sun = light
	add_child(sky)
	add_child(sun)


func mount_camera(lens: Camera3D) -> void:
	camera = lens
	add_child(camera)
	camera.make_current()


# Authored origins are in Town metres. Keep the rotation on the region so
# positions use to_global/to_local and directions use its basis only.
func mount_region(id: StringName, town_frame: Transform3D) -> Node3D:
	var region := Node3D.new()
	region.name = id
	region.transform = town_frame
	add_child(region)
	return region


# Town sites store global centers. A region streamer can request the same eye
# in its own frame. Honor temporary gameplay cameras, never a preview viewport.
func stream_eye(region: Node3D = null) -> Vector3:
	var active := get_viewport().get_camera_3d()
	if not active or not active.is_inside_tree(): return Vector3.INF
	if region == null: return active.global_position
	if not region.is_inside_tree() or region.get_world_3d() != get_world_3d():
		return Vector3.INF
	return region.to_local(active.global_position)

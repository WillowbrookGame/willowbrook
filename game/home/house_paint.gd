extends RefCounted
## Project a named paint color onto a single house instance.
const LABELS := {
	"default": "Default", "sage": "Sage", "sky": "Sky Blue",
	"peach": "Peach", "butter": "Butter Yellow", "slate": "Slate",
}
const COLORS := {
	"default": Color("#eadbbb"), "sage": Color("#87ac87"), "sky": Color("#7cafce"),
	"peach": Color("#e6a38c"), "butter": Color("#efd184"), "slate": Color("#7e8da3"),
}

static func apply_to(house: Node3D, selection: String) -> void:
	var paint := selection if COLORS.has(selection) else "default"
	if house.get_meta("house_paint", "") == paint:
		return
	var siding := house.find_child("HousePaint", true, false) as MeshInstance3D
	if siding == null or siding.mesh == null or siding.mesh.get_surface_count() != 1:
		return
	if paint == "default":
		siding.set_surface_override_material(0, null)
	else:
		var base := siding.mesh.surface_get_material(0) as StandardMaterial3D
		if base == null:
			return
		# Never tint other houses sharing this GLB or repaint the trim.
		var material := base.duplicate() as StandardMaterial3D
		material.albedo_color = COLORS[paint]
		siding.set_surface_override_material(0, material)
	house.set_meta("house_paint", paint)

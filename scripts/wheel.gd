class_name Wheel extends MeshInstance3D
## The turning part of the big wheel that stands on the Burgplatz at Christmas. Legs: LandmarksCenter._wheel.

static var _shape: ArrayMesh


func _init() -> void:
	name = "rim"
	if _shape == null: _shape = LandmarksCenter.wheel_rim()
	mesh = _shape
	set_surface_override_material(0, Landmarks._material("paint", true))
	if mesh.get_surface_count() > 1: set_surface_override_material(1, Landmarks._material("ink", true))
	position = Vector3(0, 24.0, 0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(dt: float) -> void:
	if is_visible_in_tree(): rotation.z = fposmod(rotation.z + dt * TAU / 240.0, TAU)

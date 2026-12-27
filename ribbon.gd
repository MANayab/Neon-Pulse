extends MeshInstance3D
# A trail built from the recent positions of a point on the runner.

var source: Node3D
var local := Vector3.ZERO
var width := 0.1
var color := Color.WHITE
var speed := 16.0
var points: Array[Vector3] = []
var trail := ImmediateMesh.new()

func _ready() -> void:
	mesh = trail
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	material_override = mat

func _process(delta: float) -> void:
	trail.clear_surfaces()
	if not source.visible or not get_parent().playing or get_parent().paused:
		return
	for i in points.size():
		points[i].z += speed * delta
	points.push_front(source.global_transform * local)
	if points.size() > 14:
		points.pop_back()
	if points.size() < 2:
		return
	trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var now := Time.get_ticks_msec() * 0.012
	for i in points.size():
		var fade := 1.0 - float(i) / points.size()
		var p := points[i] + Vector3(sin(now - i * 0.7) * 0.02 * i, 0, 0)
		for side in [-1.0, 1.0]:
			trail.surface_set_color(Color(color, fade))
			trail.surface_add_vertex(p + Vector3(side * width * fade, 0, 0))
	trail.surface_end()

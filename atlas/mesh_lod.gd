extends RefCounted

# Three distance bands for upgraded near meshes, with hysteresis so lamps and
# gate pieces do not flicker. Overview cameras restore original MultiMesh
# visibility so city silhouettes stay intact.

const LOD0_ENTER := 12.
const LOD0_LEAVE := 16.
const LOD1_ENTER := 40.
const LOD1_LEAVE := 52.
const LOD2_ENTER := 120.
const LOD2_LEAVE := 142.
const CLOSE_LEAVE := 228.
const MULTI_END := 920.
const MULTI_MARGIN := 48.

static func present(root:Node, close_view:bool, camera:Camera3D=null) -> void:
	if root == null: return
	var hold_close := close_view
	if not close_view and root.has_meta("lod_close") and bool(root.get_meta("lod_close")):
		if root.get("on_foot") == true:
			hold_close = true
		elif root.get("radius") != null:
			hold_close = float(root.radius) < CLOSE_LEAVE
	root.set_meta("lod_close", hold_close)
	present_multimesh(root, hold_close)
	if camera == null: return
	var eye := camera.global_position
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.has_meta("slice_lod") and not mesh.has_meta("walker_lod"):
			continue
		var lod := int(mesh.get_meta("slice_lod", mesh.get_meta("walker_lod", 0)))
		var previous := int(mesh.get_meta("lod_band", 0))
		var band := choose_band(eye.distance_to(mesh.global_position), previous)
		mesh.set_meta("lod_band", band)
		mesh.visible = band <= lod

static func choose_band(distance:float, previous:int) -> int:
	if previous <= 0:
		if distance < LOD0_LEAVE: return 0
		if distance < LOD1_LEAVE: return 1
		if distance < LOD2_LEAVE: return 2
		return 3
	if previous == 1:
		if distance < LOD0_ENTER: return 0
		if distance < LOD1_LEAVE: return 1
		if distance < LOD2_LEAVE: return 2
		return 3
	if previous == 2:
		if distance < LOD0_ENTER: return 0
		if distance < LOD1_ENTER: return 1
		if distance < LOD2_LEAVE: return 2
		return 3
	if distance < LOD0_ENTER: return 0
	if distance < LOD1_ENTER: return 1
	if distance < LOD2_ENTER: return 2
	return 3

static func batch_span(group:MultiMeshInstance3D) -> float:
	if group.has_meta("batch_span"):
		return float(group.get_meta("batch_span"))
	var aabb := group.custom_aabb if group.custom_aabb.size.length() > .01 else group.get_aabb()
	var span := aabb.size.length()
	if span > .01:
		group.set_meta("batch_span", span)
	return span

static func present_multimesh(root:Node, close_view:bool) -> void:
	for node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var group := node as MultiMeshInstance3D
		if group.visibility_range_end > 0. and not group.has_meta("runtime_lod"):
			continue
		# City-wide architecture batches keep every wall and hall in one MultiMesh.
		# Godot measures visibility against that AABB, whose centre sits kilometres
		# from a gate camera, so a 920 m node cull would hide the whole city shell.
		var wide := group.has_meta("city_shell") or batch_span(group) > MULTI_END
		if close_view and not wide:
			group.set_meta("runtime_lod", true)
			group.visibility_range_end = MULTI_END
			group.visibility_range_end_margin = MULTI_MARGIN
			group.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		elif group.has_meta("runtime_lod"):
			group.visibility_range_end = 0.
			group.visibility_range_end_margin = 0.
			group.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			group.remove_meta("runtime_lod")

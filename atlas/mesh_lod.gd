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

# One index per district. Additions are classified at the next present(),
# after constructors have assigned their tags and visibility ranges.
class DetailIndex:
	var district:Node
	var watched:={}
	var batches:={}
	var pending:={}
	var last_mode:Variant=null

	func _init(parent:Node):
		district=parent
		for node in parent.find_children("*","GeometryInstance3D",true,false):
			added(node)
		var tree:=parent.get_tree()
		tree.node_added.connect(added)
		tree.node_removed.connect(removed)
		parent.tree_exiting.connect(detach,CONNECT_ONE_SHOT)

	func detach():
		var tree:=district.get_tree()
		tree.node_added.disconnect(added)
		tree.node_removed.disconnect(removed)
		district.remove_meta("district_detail_index")

	func added(node:Node):
		if (node is MeshInstance3D or node is MultiMeshInstance3D) and district.is_ancestor_of(node):
			pending[node]=true

	func removed(node:Node):
		if node is MeshInstance3D:
			watched.erase(node)
			pending.erase(node)
		elif node is MultiMeshInstance3D:
			batches.erase(node)
			pending.erase(node)

	func collect()->bool:
		var changed:=false
		for node:Node in pending:
			if node is MultiMeshInstance3D:
				if node.visibility_range_end<=0. or node.has_meta("runtime_lod"):
					batches[node]=true
					changed=true
			elif node.has_meta("slice_lod") or node.has_meta("walker_lod"):
				watched[node]=int(node.get_meta("slice_lod",node.get_meta("walker_lod",0)))
		pending.clear()
		return changed

static func present(root:Node, close_view:bool, camera:Camera3D=null) -> void:
	if root == null: return
	var hold_close := close_view
	if not close_view and root.has_meta("lod_close") and bool(root.get_meta("lod_close")):
		if root.get("on_foot") == true:
			hold_close = true
		elif root.get("radius") != null:
			hold_close = float(root.radius) < CLOSE_LEAVE
	root.set_meta("lod_close", hold_close)
	var index:DetailIndex
	if root.has_meta("district_detail_index"):
		index=root.get_meta("district_detail_index")
	else:
		index=DetailIndex.new(root)
		root.set_meta("district_detail_index",index)
	if index.collect() or index.last_mode!=hold_close:
		present_multimesh(index.batches,hold_close)
		index.last_mode=hold_close
	if camera == null: return
	var eye := camera.global_position
	for mesh:MeshInstance3D in index.watched:
		var lod:int=index.watched[mesh]
		var previous := int(mesh.get_meta("lod_band", 0))
		var band := choose_band(eye.distance_to(mesh.global_position), previous)
		if band!=previous:mesh.set_meta("lod_band", band)
		mesh.visible = band <= lod

# In a downward field view most of the shadow atlas used to land far
# beyond the herd. Restore long shadows as the camera levels or pulls back.
static func shadow_reach(radius:float, elevation:float, field:bool, walking:bool, tracking:bool)->float:
	if tracking:return 48.
	if walking:return 145.
	var far:=clampf(140.+radius*.94,160.,1250.)
	if not field:return far
	var coverage:=minf(far, maxf(48.,19.+2.*radius))
	return lerpf(far,coverage,smoothstep(.08,.22,elevation))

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

static func present_multimesh(batches:Dictionary, close_view:bool) -> void:
	for group:MultiMeshInstance3D in batches:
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

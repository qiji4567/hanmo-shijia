extends RefCounted
## Express detail budgets in ordinary street-view distances. A narrow
## lens can enlarge people on screen without moving the camera closer.
## Only promote the forward cone, and bound the extra drawing distance.
static func distance2(camera:Camera3D,world:Vector3,already_loaded:=false)->float:
	var ray=world-camera.global_position
	var d=ray.length_squared()
	if camera.projection!=Camera3D.PROJECTION_PERSPECTIVE or camera.fov>=54.:return d
	var facing=-camera.global_basis.z.dot(ray)
	if facing<=0. or facing*facing<d*.44:return d
	var scale=clampf(tan(deg_to_rad(.5*camera.fov))/.50952545,.14 if already_loaded else .66,1.)
	return d*scale*scale

static func detailed(camera:Camera3D,world:Vector3,active:bool)->bool:
	return camera!=null and distance2(camera,world)<(35.*35. if active else 31.*31.)

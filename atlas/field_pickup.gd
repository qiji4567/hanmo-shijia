extends RefCounted
## The same tool stays beside the seated worker. Its lower iron edge is
## buried a little in the soil while the wooden handle points up.
const Sickle=preload("res://atlas/harvest_sickle.gd")
const GRIP=Vector3(0.,0.,-.20)
const TOE=Vector3(0.,-.182,-.903)

static func prepare(r:Dictionary,body,tool:Node3D,fields)->bool:
	var resting=r.stage=="meal" or r.has("finish_time")
	if not resting:
		r.erase("planted")
		return false
	var sickle=tool.get_node("Sickle").visible
	var grip=Vector3.ZERO if sickle else GRIP
	if not r.has("planted") or r.get("planted_sickle",false)!=sickle:
		r.planted_sickle=sickle
		var actor=r.row[0]
		var at:Vector3=actor.global_position+Vector3(.406,0.,-.191)
		var direction=Vector3(-.021,-.946,-.316).normalized()
		if sickle:
			at=actor.global_position+Vector3(.356,0.,-.17)
			direction=Vector3(.49,-.866,-.09).normalized()
		var axes=Basis.looking_at(direction,Vector3.UP)
		var relative=axes*(Vector3(-.101,0,-.373) if sickle else TOE-grip)
		var tip=at+relative
		at.y=fields.field_height(tip.x,tip.z)-(.01 if sickle else .022)-relative.y
		r.planted=Transform3D(axes,at-axes*grip)
	tool.show()
	body.pick_time=r.get("finish_time",0.)-2.84
	body.pick_target=body.to_local(r.planted*grip)
	return body.pick_time>0.

static func present(r:Dictionary,body,tool:Node3D,t:float):
	if r.has("planted"):
		tool.global_transform=r.planted
		if r.planted_sickle:
			if body.pick_time<=.238:return
			Sickle.hold(body,tool)
			var release=smoothstep(.238,.32,body.pick_time)
			var turn=smoothstep(.27,.88,body.pick_time)
			tool.global_transform=Transform3D(r.planted.basis.slerp(tool.global_basis,turn),r.planted.origin.lerp(body.palm(0),release))
			return
		if body.pick_time<=.39:return
		var lift=smoothstep(.39,.94,body.pick_time)
		body.carry_hoe(tool)
		var axes:Basis=r.planted.basis.slerp(tool.global_basis,lift)
		var palm:Vector3=(r.planted*GRIP).lerp(body.palm(0),smoothstep(.39,.46,body.pick_time))
		tool.global_transform=Transform3D(axes,palm-axes*GRIP)
		r.lift_end=t
		r.lift_basis=axes
	elif tool.visible and tool.get_node("Sickle").visible:
		Sickle.hold(body,tool)
	elif tool.visible and body.activity=="hoe":
		body.grip_hoe(tool,Vector3(0,-.176,-.87))
		if r.has("lift_end"):
			var reach=smoothstep(0.,.52,t-r.lift_end)
			if reach>=1.:
				r.erase("lift_end")
				r.erase("lift_basis")
				return
			var goal=tool.global_transform
			var axes:Basis=r.lift_basis.slerp(goal.basis.orthonormalized(),reach)
			axes=axes.scaled_local(Vector3.ONE.lerp(goal.basis.get_scale(),reach))
			var palm:Vector3=body.palm(0).lerp(goal*GRIP,reach)
			tool.global_transform=Transform3D(axes,palm-axes*GRIP)
	elif tool.visible and body.activity=="carry_hoe":
		body.carry_hoe(tool)
	elif tool.visible:
		tool.global_position=body.palm(0)
		tool.global_rotation=Vector3(-.43-.31*cos(2.6*body.action_time+body.identifier),r.row[0].rotation.y,0.)

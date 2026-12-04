extends "res://atlas/local_mesh_builder.gd"

# A whole ring shares vertices and pigment on both adjoining strips. This
# keeps the shoulder and belly smooth even under low, grazing sunlight.
func loft(sections:Array, upper:Color, lower:Color, sides:=12) -> void:
	var previous := PackedVector3Array()
	var shades := PackedColorArray()
	for j in sides:
		shades.append(lower.lerp(upper,smoothstep(-.84,.33,cos(TAU*j/sides))))
	for section:Vector4 in sections:
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU*j/sides
			ring.append(Vector3(section.x,section.y+cos(angle)*section.z,sin(angle)*section.w))
		if not previous.is_empty():
			for j in sides:
				var k := (j+1)%sides
				surface.set_color(shades[j])
				surface.add_vertex(previous[j])
				surface.add_vertex(ring[j])
				surface.set_color(shades[k])
				surface.add_vertex(previous[k])
				surface.set_color(shades[j])
				surface.add_vertex(ring[j])
				surface.set_color(shades[k])
				surface.add_vertex(ring[k])
				surface.add_vertex(previous[k])
		previous = ring

# Cross sections descend through hip, knee, hock and fetlock. Unlike a chain
# of cones the ankle and thigh remain connected when the animal takes a step.
func limb(stations:Array, z:float, upper:Color, lower:Color, sides:=12) -> void:
	var previous := PackedVector3Array()
	var last_shade := upper
	for station:Vector4 in stations:
		var ring := PackedVector3Array()
		var shade := lower.lerp(upper,smoothstep(.06,.38,station.y))
		for j in sides:
			var angle := TAU*j/sides
			ring.append(Vector3(station.x+cos(angle)*station.z,station.y,z+sin(angle)*station.w))
		if not previous.is_empty():
			for j in sides:
				var k := (j+1)%sides
				surface.set_color(last_shade)
				surface.add_vertex(previous[j])
				surface.set_color(shade)
				surface.add_vertex(ring[j])
				surface.set_color(last_shade)
				surface.add_vertex(previous[k])
				surface.set_color(shade)
				surface.add_vertex(ring[j])
				surface.add_vertex(ring[k])
				surface.set_color(last_shade)
				surface.add_vertex(previous[k])
		previous = ring
		last_shade = shade

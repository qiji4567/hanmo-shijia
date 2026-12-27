extends SceneTree
## Exercise the shared drought shader on the active GPU, including a change
## of terrain origin. Run with the same renderer as the game.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A rendering device is required")
		quit(1)
		return
	var target := SubViewport.new()
	target.size = Vector2i(512,512)
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)
	var patch := ColorRect.new()
	patch.size = target.size
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type canvas_item;
#include "res://atlas/terrain_detail.gdshaderinc"
#include "res://atlas/hazard_ground.gdshaderinc"
void fragment(){
	vec2 p = UV*4.-2.;
	vec3 soil = vec3(.5);
	float clean = abs(parched_soil(soil,p,0.,.5,.005).r-.5);
	COLOR = vec4(soil_fissures(p,.005),soil_fissures(p+vec2(64.,-64.),.005),
		soil_fissures(p,.05)+clean,1.);
}
"""
	patch.material = mat
	target.add_child(patch)
	for i in 3:
		await RenderingServer.frame_post_draw
	var pixels := target.get_texture().get_image()
	var visible := 0
	var mismatched := 0
	var residual := 0
	for y in pixels.get_height():
		for x in pixels.get_width():
			var color := pixels.get_pixel(x,y)
			if color.r8 > 24:visible += 1
			if absi(color.r8-color.g8)>1:mismatched += 1
			if color.b8>1:residual += 1
	print("near fissures ",visible,"/262144, changed across wrap ",mismatched,", distant or non-drought artifacts ",residual)
	var ok := visible>1000 and visible<40000 and mismatched==0 and residual==0
	if ok:print("PASS GPU drought detail, 64 m periodicity, distance and dryness masks")
	quit(0 if ok else 1)

extends SceneTree
# Bake distant fans from the articulated ringside mesh, in an orthographic studio.
# godot --resolution 1536x1536 -s tests/bake_spectators.gd
const Fans = preload("res://venues/spectators.gd")
func _initialize():
	render.call_deferred()


func render():
	var stage=SubViewport.new()
	stage.size=Vector2i(1536,1536)
	stage.transparent_bg=true
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=15.2
	camera.position=Vector3(0,0,-12.)
	camera.rotation.y=PI
	stage.add_child(camera)
	var cloth=ShaderMaterial.new()
	cloth.shader=preload("res://venues/ringside.gdshader")
	cloth.set_shader_parameter("wardrobe",preload("res://venues/portraits.png"))
	cloth.set_shader_parameter("studio",true)
	cloth.set_shader_parameter("clock",2.57)
	cloth.set_shader_parameter("cheer",.841)
	var cast=[]
	var rng=RandomNumberGenerator.new()
	rng.seed=177
	for i in 64:
		var x=(3.5-i%8)*1.9
		var y=(3.5-(i>>3))*1.9-.503
		var params=Color((i+.5)/64.,rng.randf(),rng.randf(),rng.randf())
		cast.append([Transform3D(Basis(Vector3.UP,rng.randf_range(-.27,.27)),Vector3(x,y,0)),params])
	stage.add_child(Fans.bank(cast,cloth,true))
	await process_frame
	await RenderingServer.frame_post_draw
	var pic=stage.get_texture().get_image()
	pic.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
	pic.fix_alpha_edges()
	assert(pic.save_png("res://supporters.png")==OK)
	quit()

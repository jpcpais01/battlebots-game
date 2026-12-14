extends SceneTree


# Original view picker illustrations. Run in GLES at 960 x 448 with a disposable save.
func _initialize():
	bake.call_deferred()


func bake():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.hud.visible = false
	game.scale_3d = 1.
	game.configure_quality()
	seed(78)
	game.parts = [0, 0, 0, 0, 0, 0]
	game.paint = 0
	game.start("quick")
	game.action("skip")
	var b = game.bout
	b.referee.visible = false
	for i in 121:
		game._process(1. / 30.)
	game.cam.position = Vector3(0, 1.53, 5.23)
	game.cam.look_at(Vector3(0, 1.28, 0))
	game.arena.sight(game.cam, .8, b.render_time)
	await capture("ringside")
	game.arena.visible = false
	var stage = MeshInstance3D.new()
	stage.mesh = BoxMesh.new()
	stage.mesh.size = Vector3(8, .18, 5.)
	stage.position.y = -.09
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type spatial;
	render_mode unshaded;
	varying vec3 p;
	void vertex(){p = VERTEX;}
	void fragment(){
		vec2 grid = abs(fract(p.xz*2.+.5)-.5);
		float edge = min(4.-abs(p.x),2.5-abs(p.z));
		float line = 1.-smoothstep(.0,.034,min(grid.x,grid.y));
		ALBEDO = vec3(.034,.12,.17)+vec3(.11,.63,.77)*(.07+line*.33+exp(-edge*24.)+.35*exp(-dot(p,p)*.33));
		if(p.y<.089)ALBEDO*=.36;
	}"""
	stage.material_override = mat
	game.add_child(stage)
	game.cam.position = Vector3(2.4, 3.78, 6.35)
	game.cam.look_at(Vector3(0, .87, 0))
	game.lighting.redraw(game.cam, b.bots)
	RenderingServer.set_default_clear_color(Color("0b1f2c"))
	await capture("tabletop")
	quit()


func capture(label):
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.save_png("res://" + label + ".png")

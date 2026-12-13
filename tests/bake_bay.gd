extends SceneTree
# Run with a GL display after bake_city.gd. Neither pass runs on the phone.
const CENTER = Vector3(0,0,-21)
const SUN = Vector3(-.72,.59,-.34)
const DISTRICTS = ["east_bank", "pearl_towers", "crossing"]
var pieces = []


func _initialize():
	bake.call_deferred()


func render(size, material):
	for piece in pieces:
		piece.material_override = material
	root.size = size
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	assert(image.get_size() == size)
	return image


func save_map(image,path,mips):
	image.convert(Image.FORMAT_RGB8 if mips else Image.FORMAT_RG8)
	if mips:
		image.generate_mipmaps()
	var tex = ImageTexture.create_from_image(image)
	if ResourceSaver.save(tex,"res://"+path+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error(path)
		quit(1)
	return tex


func bake():
	var cam = Camera3D.new()
	root.add_child(cam)
	for district in DISTRICTS:
		var piece = MeshInstance3D.new()
		piece.mesh = load("res://"+district+".res")
		root.add_child(piece)
		pieces.append(piece)
	# Orthographic sun depth, split into two channels to keep individual
	# balcony shadows sharp. Ignore crossed leaf cards when casting.
	RenderingServer.set_default_clear_color(Color.WHITE)
	var caster = ShaderMaterial.new()
	caster.shader = Shader.new()
	caster.shader.code = """
shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
void fragment(){
	if(abs(COLOR.a-.34)<.01)discard;
	float d=-VERTEX.z/80.;
	ALBEDO=vec3(floor(d*255.)/255.,fract(d*255.),0.);
}
"""
	cam.set_orthogonal(35.,.1,80.)
	cam.position = CENTER+SUN.normalized()*40.
	cam.look_at(CENTER)
	var depth = await render(Vector2i(1536,1536),caster)
	var shade = save_map(depth,"bay_shadow",false)
	# Mirror the inspection camera across sea level. Store the upper
	# half-frustum only. Reproject and perturb this view in estuary.
	var glass = ShaderMaterial.new()
	glass.shader = load("res://glasshouse.gdshader")
	glass.set_shader_parameter("facade",load("res://facade.res"))
	glass.set_shader_parameter("canopy",load("res://canopy.res"))
	glass.set_shader_parameter("clouds",load("res://trade_winds.png"))
	glass.set_shader_parameter("shadow_map",shade)
	RenderingServer.set_default_clear_color(Color("92d9fb"))
	cam.set_perspective(68.,.1,190.)
	cam.position = Vector3(0,-8.49,6.2)
	cam.rotation = Vector3.ZERO
	var reflection = await render(Vector2i(1536,896),glass)
	save_map(reflection.get_region(Rect2i(0,0,1536,448)),"bay_reflection",true)
	print("Pearl Bay sunlight and waterfront baked")
	quit()

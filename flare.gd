extends MeshInstance3D
# Depth-tested slices in a camera-aligned box. The scalar field stays
# in fist space as the viewer orbits it, including a handheld AR camera.
const Spec = preload("res://spec.gd")
const AFTER = .83
var slice_count: int
var shader_material = ShaderMaterial.new()


func _init(fine):
	slice_count = 18 if fine else 9
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in slice_count:
		var z = (i+.5)/slice_count-.5
		for p in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
			st.add_vertex(Vector3(p.x*.5,p.y*.5,z))
	mesh = st.commit()
	shader_material.shader = preload("res://solar_volume.gdshader")
	shader_material.set_shader_parameter("turbulence",preload("res://flare_noise.res"))
	material_override = shader_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func display(burst,clock,camera):
	var origin = burst[0]
	var axis = burst[1]
	var size = burst[2]
	var age = maxf(0.,clock-burst[3])
	var off = maxf(0.,clock-burst[4]-.016667)
	visible = off < AFTER
	if !visible:
		return
	var length1 = minf(Spec.FLARE_REACH*burst[5],burst[6]+.44)
	var impinge = 1.-smoothstep(1.28,Spec.FLARE_REACH,burst[6])
	shader_material.set_shader_parameter("impinge",impinge)
	var rise = minf(1.,age*1.94)
	var center = origin+size*(axis*length1*.57+Vector3.UP*(.33*rise+off*.84))
	var camera_axis = (camera-center).normalized()
	var side = Vector3.UP.cross(camera_axis)
	if side.length_squared() < .001:
		side = Vector3.RIGHT.cross(camera_axis)
	side = side.normalized()
	var view = Basis(side,camera_axis.cross(side),camera_axis)
	# Project the hot column and rising exhaust onto each view axis.
	var extent = Vector3.ONE*(.93+.49*rise+.25*off)
	extent += (view.transposed()*axis).abs()*length1
	extent += (view.transposed()*Vector3.UP).abs()*(.75*rise+.34*off)
	transform = Transform3D(view*Basis.from_scale(extent*size),center)
	shader_material.set_shader_parameter("mouth",origin)
	shader_material.set_shader_parameter("flow",axis)
	shader_material.set_shader_parameter("time_span",Vector4(age,off,length1,1./size))
	shader_material.set_shader_parameter("spacing",extent.z/slice_count)

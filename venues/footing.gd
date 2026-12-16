extends MultiMeshInstance3D
# Index just the contacts, so returning to an old 2v2 highlight costs the
# same as a live shot. Every grain and drop fits in one instanced draw.
const LIMIT = 32
var times = PackedFloat64Array()
var spots = PackedVector4Array()
var swing = [-1,-1,-1,-1]
var prone = [false,false,false,false]


func _init(index, detailed):
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://venues/footing.gdshader")
	mat.set_shader_parameter("place",index)
	mat.set_shader_parameter("grain",preload("res://finish.png"))
	var patch = SurfaceTool.new()
	patch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in (21 if detailed else 9):
		for j in [0,1,2,2,1,3]:
			patch.set_uv(Vector2(j%2,j>>1))
			patch.add_vertex(Vector3(j%2-.5,j/2-.5,k))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = patch.commit()
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-9,-1,-9),Vector3(18,3,18))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func reset():
	times.clear()
	spots.clear()
	swing.fill(-1)
	prone.fill(false)
	multimesh.visible_instance_count = 0


func record(sim):
	for i in sim.fighters.size():
		var a = sim.fighters[i]
		var j = swing[i]
		var down = a.down >= 1. and a.air <= 0.
		var strength = 0.
		var center = a.pos
		if down and !prone[i]:
			strength = clampf(a.fall.impact_speed*.24 if a.fall else 1.1,.81,1.46)
		elif j >= 0 and a.step < 0 and a.last_step == j and a.broken[5] != j and a.air <= 0. and a.down < .05:
			center = a.feet[j]
			strength = clampf((.26+.23*a.vel.length())*a.mass/130.,.21,.77)
		swing[i] = a.step
		prone[i] = down
		if strength > 0.:
			times.append(sim.clock)
			spots.append(Vector4(center.x,center.z,strength,a.yaw if down else a.foot_yaw[j]))


func present(clock):
	var last = times.bsearch(clock,false)
	var first = maxi(last-LIMIT,times.bsearch(clock-1.42))
	multimesh.visible_instance_count = last-first
	for i in range(first,last):
		var spot = spots[i]
		var pos = Transform3D(Basis(Vector3.UP,spot.w),Vector3(spot.x,.003,spot.y))
		multimesh.set_instance_transform(i-first,pos)
		multimesh.set_instance_custom_data(i-first,Color(clock-times[i],spot.z,fposmod(i*.618034,1.),0.))

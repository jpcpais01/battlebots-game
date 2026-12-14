extends MeshInstance3D
# The cloud atlas is baked once. Every visible puff in this shot shares
# one transparent draw, including the lingering tails from spent Comets.
const Y = Vector3.UP
var mist = ImmediateMesh.new()
var eye = Vector3.ZERO
var drawing = false
var fine = true


func _init(detail):
	fine = detail
	mesh = mist
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = preload("res://vapor.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = -1
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func puff(p, r, color, tile):
	if color.a < .012:
		return
	if !drawing:
		mist.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		drawing = true
	var front = (p-eye).normalized()
	var x = front.cross(Y).normalized()*r
	var y = x.cross(front)
	var uv = Vector2(tile%4,tile/4%4)*.25
	mist.surface_set_color(color)
	for k in [0,1,2,2,1,3]:
		var a = k%2
		var b = k/2
		mist.surface_set_uv(uv+Vector2(a,b)*.25)
		mist.surface_add_vertex(p+x*(2*a-1)+y*(1-2*b))


func smoke(trace, age):
	var fade = 1.-smoothstep(.0,.44,age)
	if fade < .02:
		return
	for k in range(0,trace.size(),2 if fine else 4):
		var life = age + (trace.size()-k)/60.
		var size = .098 + life*.82
		var center = trace[k]+Vector3(.32*life,.24*life, .11*life*sin(k*1.52))
		var warmth = 1.-smoothstep(.025,.19,life)
		var c = Color(.81,.85,.89).lerp(Color(1.42,.64,.19),warmth)
		c.a = .71*fade*(1.-smoothstep(.07,.53,life))
		puff(center,size,c,k)


func cloud(record,now):
	var age = now-record[0]
	if age < 0. or age > .72:
		return
	smoke(record[4],age)
	var kind = record[3]
	if kind == 3:
		return
	var dust = kind == 0
	var point = record[1]
	var normal = record[2]
	var progress = 1.-exp(-age*8.)
	var opacity = 1.-smoothstep(.08,.69,age)
	for i in (15 if fine else 8):
		var angle = i*2.39996
		var d = Vector3(cos(angle),0,sin(angle))
		var r = .71+.26*sin(i*1.4)
		var pos = point
		var c = Color(.78,.89,1.,.51*opacity)
		var size = (.14+.36*progress)*r
		if dust:
			pos += d*(.23+progress*(1.64+.16*r))+Y*(.022+age*.21)
			c.a *= .73
		else:
			d.y = sin(i*4.11)
			pos += (normal*.24+d*.57)*r*progress + Y*(age*.65)
			pos.y = maxf(.07,pos.y)
			size = r*(.19+.57*progress)
			var flame = 1.-smoothstep(.04,.31,age+.077*sin(i*3.59))
			c = Color(.27,.29,.34).lerp(Color(1.86,.71,.12),flame)
			c.a = opacity*.82
		puff(pos,size,c,i)


func paint(data, live, camera, now):
	mist.clear_surfaces()
	drawing = false
	eye = camera
	for record in data[0]:
		cloud(record,now)
	for k in range(2,live.size()):
		smoke(live[k][2],0.)
	if drawing:
		mist.surface_end()

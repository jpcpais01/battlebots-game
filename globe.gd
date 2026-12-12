extends Node3D
const Spec = preload("res://spec.gd")
const Hall = preload("res://hall.gd")
var earth = MeshInstance3D.new()
var spin = 0.
var tilt = .48


func _init():
	add_child(earth)
	var sphere = SphereMesh.new()
	sphere.radius = 1.36
	sphere.height = 2.72
	sphere.radial_segments = 96
	sphere.rings = 43
	earth.mesh = sphere
	var m = ShaderMaterial.new()
	m.shader = preload("res://earth.gdshader")
	m.set_shader_parameter("continents", preload("res://map.svg"))
	m.set_shader_parameter("weather", preload("res://weather.png"))
	earth.material_override = m
	Hall.mist(self, Vector3(0, 0, -.33), "2391ffcc", 4.91, 4.91)


func orient(cup, dt):
	var p = Spec.coords[cup]
	spin = lerp_angle(spin, -deg_to_rad(p.x), minf(1, dt * 4.))
	tilt = lerpf(tilt, deg_to_rad(p.y), minf(1, dt * 4.))
	earth.basis = Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, spin)


func pin(i):
	var p = Spec.coords[i]
	return (
		earth.global_transform
		* (Basis(Vector3.UP, deg_to_rad(p.x)) * Basis(Vector3.RIGHT, -deg_to_rad(p.y)) * Vector3(0, 0, 1.37))
	)

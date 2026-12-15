extends Node3D
const Spec = preload("res://spec.gd")
const DAMPING = 7.8
var earth = MeshInstance3D.new()
var spin = 0.
var tilt = .48
var velocity := Vector2.ZERO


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
	earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sky = MeshInstance3D.new()
	sky.mesh = QuadMesh.new()
	sky.mesh.size = Vector2(2, 2)
	sky.extra_cull_margin = 20.
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://orbit.gdshader")
	sky.material_override = sky_mat
	add_child(sky)


func orient(cup, dt):
	# Exact critically damped step. Changing destination mid-turn preserves
	# angular velocity, including when a turn crosses the date line.
	var p = Spec.coords[cup]
	var delta = Vector2(angle_difference(-deg_to_rad(p.x), spin), tilt - deg_to_rad(p.y))
	var slope = velocity + DAMPING * delta
	var attenuation = exp(-DAMPING * dt)
	var step = (delta + slope * dt) * attenuation - delta
	velocity = (velocity - DAMPING * dt * slope) * attenuation
	spin = wrapf(spin + step.x, -PI, PI)
	tilt += step.y
	var camera = get_viewport().get_camera_3d()
	if camera:
		basis = Basis.looking_at(camera.global_position - global_position, Vector3.UP, true)
	earth.basis = Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, spin)


func pin(i):
	var p = Spec.coords[i]
	return (
		earth.global_transform
		* (Basis(Vector3.UP, deg_to_rad(p.x)) * Basis(Vector3.RIGHT, -deg_to_rad(p.y)) * Vector3(0, 0, 1.37))
	)

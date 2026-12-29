extends RefCounted

# A pair of hands buys time to change levels. The post takes the weight,
# the other heel rolls, then the belt pulls the shoulders around it.
const Y = Vector3.UP
const Rig = preload("res://rig.gd")
var throwing: bool
var side: float
var wheel: float
var leverage: float
var brace: float
var span: float
var elapsed := 0.
var pull := 0.
var squat := 0.
var drive := 0.
var turn := 0.
var rise := 0.
var outside: int
var support := 0.
var released := -1.


func _init(a, b):
	throwing = a.state == "Throw"
	var axis: Vector3 = (b.pos - a.pos).normalized()
	var lateral: Vector3 = Y.cross(axis)
	var across: float = (b.vel - a.vel).dot(lateral)
	var plant: Vector3 = (a.feet[1] - a.feet[0]) / a.height
	# Carry an opponent already moving across us in that direction.
	# In a square catch turn away from the boot taking their weight.
	side = a.side
	var shear: float = across + .47 * a.turn_rate + .25 * plant.dot(axis)
	if absf(shear) > .67:
		side = signf(shear)
		a.side = side
	outside = int(side < 0.)
	var width := absf(plant.dot(lateral))
	var load: float = (a.vel - b.vel).dot(axis)
	var stance := smoothstep(.19, .62, width)
	brace = clampf(.54 * b.balance + .37 * b.guard - .31 * b.load_error, 0., 1.)
	var ratio := sqrt(a.mass / b.mass)
	leverage = clampf(.47 * ratio + .21 * a.balance + .13 * a.effort +
		.13 * stance + .11 * a.energy / 100. - .12 * a.load_error, .64, 1.16)
	# A lower center and forward momentum favor a lift. A heavier
	# resisting frame or a crossing step offers a turn instead.
	wheel = clampf(.43 + .26 * across * side + .57 * (1. - ratio)
		+ .64 * (a.height - b.height) + (a.curve - 1.) - .123 * load + .18 * brace, 0., 1.)
	if throwing:
		span = clampf(.452 / leverage + .05 * wheel + .031 * brace, .397, .567)
	else:
		span = clampf(.325 / leverage + .074 * brace + .055 * wheel, .306, .465)


func advance(t: float):
	elapsed = t
	var u := minf(1., t / span)
	pull = smoothstep(0., .133, t)
	# Drop first, pause momentarily against the posts and extend. The
	# shoulder girdles trail the hips through their suspension.
	drive = smoothstep(.48 if throwing else .39, 1.04, u)
	squat = smoothstep(0., .44, u) * (1. - drive)
	turn = smoothstep(.27, .99, u)


func couple(a, b, axis: Vector3, distance: float, dt: float) -> float:
	var scale1: float = (a.height + b.height) * .5
	var reach: float = (1.028 - squat * (.081 if throwing else .084)) * scale1
	var closing := clampf((distance - reach) * 14., -.33, 2.63)
	# The post leads the rotation. Resist a little before the defender's
	# trailing heel comes off the floor. A clinch wrenches back across
	# the first pull to send the other bot out of striking alignment.
	var tangent: float = (a.vel - b.vel).dot(axis.cross(Y))
	var pivot := side * (pull * .74 - turn * 2.08)
	if throwing:
		pivot = side * (-squat * .39 + turn * lerpf(1.38, 2.61, wheel))
		closing -= .64 * drive * drive
		if tangent * side > pivot * side:
			pivot = lerpf(pivot, tangent, .43 * turn)
	else:
		closing -= .72 * drive
	var relative := axis * closing + axis.cross(Y) * pivot
	var change: Vector3 = (relative - (a.vel - b.vel)).limit_length(dt * (24. + 10. * leverage))
	a.vel += change * b.mass / (a.mass + b.mass)
	b.vel -= change * a.mass / (a.mass + b.mass)
	return reach


func purchase(a, b, j: int) -> float:
	# A glove sliding off the rim of the socket stops supporting the load.
	if j == a.broken[3] or j == a.broken[4]:
		return 0.
	var hand := 7 + j * 9
	var slot: int = Rig.socket(b, 1 - j)
	var gap: float = b.vol[0][slot].distance_to(a.vol[0][hand]) - (a.vol[1][hand] + b.vol[1][slot])
	return 1. - smoothstep(.045, .184, gap)


func unweight(a, b, dt: float):
	if throwing and turn > 0.:
		support = move_toward(support, minf(purchase(a, b, 0), purchase(a, b, 1)), dt * 12.)
		var h := smoothstep(.695, 1.033, elapsed / span) * support
		var goal := Vector2.ZERO
		goal[1 - outside] = .182 * h
		goal[outside] = .061 * h * h
		b.hoist = b.hoist.move_toward(goal, dt * 1.97)


func heels(leading: bool) -> Vector2:
	var ankle := Vector2.ZERO
	if leading:
		ankle[outside] = drive * (.46 if throwing else .29)
	elif throwing:
		# Peel the far boot first, keeping a toe on the ground until
		# both hands have been checked for the final lift.
		ankle[1 - outside] = .64 * smoothstep(.393, .871, elapsed / span)
		ankle[outside] = .44 * smoothstep(.634, .94, elapsed / span)
	return ankle


func lead(a, p):
	var follow := 1.
	var coast := 0.
	if released >= 0.:
		var age: float = a.clock - released
		follow -= smoothstep(.026, .254, age)
		coast = sin(PI * smoothstep(0., .213, age))
	var lift := 1. if throwing else .42
	p.grab = maxf(p.grab, pull * follow)
	p.load = squat * (.101 + .096 * lift) - .147 * drive * lift * follow + .13 * coast
	# Get the outside shoulder below the counter-post. Carry the belt
	# through the turn before the arms pull. The elbow drive is solved
	# against the other bot's actual upper arm in Rig.bind_arms.
	var rotation := (.36 + .23 * wheel) * turn if throwing else -.329 * turn
	var haul := (rotation + .21 * coast) * follow
	# Square both breastplates before winding up. Leaving the boxing
	# stance here adds its yaw to one turn and subtracts it from the other.
	p.twist -= .277 * pull * follow
	p.haul = side * haul
	p.hip_turn = side * (-.22 * squat + .318 * turn - .172 * drive) * follow
	p.chest_turn = side * (-.218 * pull + .174 * turn) * follow
	# Torso pitch, knee flare and torso roll. Widen the driving
	# knees so the opponent can pass between them during the lift.
	p.wrestle = Vector3(
		.285 * squat + .264 * coast - .137 * drive * lift * follow,
		(.821 * pull - .132 * drive) * follow, side * (.331 * squat - (.23 + .13 * wheel) * haul - .21 * coast)
	)
	p.steer = Vector3(side * (.089 * squat - .064 * drive * follow), 0.,
		-.134 * squat + .074 * drive * follow)


func resist(p):
	p.press = pull * (1. - .895 * drive)
	p.load = squat * (.075 + .064 * brace) - drive * (.205 if throwing else .023)
	var roll := (.243 + .18 * wheel) * drive if throwing else -.21 * drive
	p.twist += side * (-.326 * pull + .573 * turn) - .277 * pull
	p.wrestle = Vector3(.123 * squat - .41 * drive, -.275 * pull, side * (.19 * squat + roll))
	p.steer = Vector3(side * (.072 * squat - .127 * roll), 0., -.12 * squat + .05 * drive)


func observe(b, dt: float):
	var speed: float = (b.vol[0][2].y - b.prev[0][2].y) / dt
	rise = lerpf(rise, clampf(speed, -2., 3.8), 1. - exp(-27. * dt))


func launch(a, b) -> Vector3:
	var axis: Vector3 = (b.pos - a.pos).normalized()
	var tangent := Y.cross(axis) * side
	if !throwing:
		return (axis - tangent * .47).normalized() * (1.42 + .52 * leverage)
	var sweep: float = (b.vel - a.vel).dot(tangent)
	var angle := clampf(.374 + .337 * wheel + .088 * sweep, .34, .943)
	var power := 3.08 + 1.09 * leverage + .21 * clampf(rise, 0., 2.)
	var lift := clampf((1.81 - .59 * wheel) * leverage + .325 * rise, 1.51, 2.79)
	return (axis * cos(angle) + tangent * sin(angle)) * power + Y * lift

class_name RideEngine extends RefCounted
## Turns measured power into speed. Integrates kinetic energy rather than force,
## because force = power / speed blows up when starting from a standstill.

const G := 9.81
const AIR := 1.225           # kg/m3
const EFFICIENCY := 0.97     # drivetrain loss
const CDA := 0.35            # m2, riding on the hoods
const CRR := 0.005
const MAX_SPEED := 75.0 / 3.6   # stand-in for the brakes the spin bike has no input for
const SUBSTEPS := 4

var mass := 84.0             # rider + bike, kg
var speed := 0.0             # m/s
var distance := 0.0          # m


func step(power: float, grade: float, dt: float) -> void:
	var angle := atan(grade)
	var h := dt / SUBSTEPS
	for i in SUBSTEPS:
		var force := mass * G * (sin(angle) + CRR * cos(angle)) + 0.5 * AIR * CDA * speed * speed
		# a downhill must be able to start a bike that stands still
		var v := maxf(speed, 0.2) if force < 0.0 else speed
		var energy := 0.5 * mass * speed * speed + (maxf(power, 0.0) * EFFICIENCY - force * v) * h
		speed = minf(sqrt(maxf(2.0 * energy / mass, 0.0)), MAX_SPEED)
		distance += speed * h


func reset() -> void:
	speed = 0.0
	distance = 0.0

class_name RideEngine extends RefCounted
## Turns measured power into speed. Integrates kinetic energy rather than force,
## because force = power / speed blows up when starting from a standstill.

const G := 9.81
const AIR := 1.225           # kg/m3
const EFFICIENCY := 0.97     # drivetrain loss
const CDA := 0.35            # m2, riding on the hoods
const CRR := 0.005
const MAX_SPEED := 75.0 / 3.6
const ROUGH := [0.0, 0.0035, 0.0018]     # what loose ground and stones add to the rolling resistance, see Track.surface
const BRAKE := 2.5           # m/s2
const SUBSTEPS := 4

var mass := 84.0             # rider + bike, kg
var air := 1.0               # share of the usual air resistance, by bike
var speed := 0.0             # m/s
var distance := 0.0          # m
var crr := CRR
var shelter := 0.0           # share of the air resistance that somebody in front takes away
var limit := INF             # as fast as the bend ahead allows; the bicycle brakes by itself, a spin bike has no levers
var braking := false


func step(power: float, grade: float, dt: float) -> void:
	var angle := atan(grade)
	var h := dt / SUBSTEPS
	braking = speed > limit + 0.01
	for i in SUBSTEPS:
		var before := speed
		var force := mass * G * (sin(angle) + crr * cos(angle)) + 0.5 * AIR * CDA * air * (1.0 - shelter) * speed * speed
		# a downhill must be able to start a bike that stands still
		var v := maxf(speed, 0.2) if force < 0.0 else speed
		var energy := 0.5 * mass * speed * speed + (maxf(power, 0.0) * EFFICIENCY - force * v) * h
		speed = minf(sqrt(maxf(2.0 * energy / mass, 0.0)), MAX_SPEED)
		if speed > limit:
			speed = minf(speed, maxf(limit, before - BRAKE * 1.4 * h))
		distance += speed * h


func reset() -> void:
	speed = 0.0
	distance = 0.0
	crr = CRR
	shelter = 0.0
	limit = INF
	braking = false

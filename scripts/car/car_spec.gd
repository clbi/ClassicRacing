class_name CarSpec
extends Resource
## Everything that makes one car model different from another.

## Same as the folder in res://cars/ and res://assets/cars/. Also picks the engine sound.
@export var id := &""
@export var display_name := ""
## One line for the start menu.
@export var description := ""
## See assets/cars/README.md for the nodes it must have. Empty gives a simple box car.
@export var model: PackedScene

@export_group("Chassis")
@export var mass := 1300.0
@export var size := Vector3(1.71, 1.43, 4.79)
@export var wheelbase := 2.65
@export var track_front := 1.42
@export var track_rear := 1.36
@export var wheel_radius := 0.31
@export var centre_of_mass_height := 0.54
@export_range(0.3, 0.7) var front_weight := 0.54
@export var max_steer_degrees := 36.0

@export_group("Suspension")
## Bounces per second. Family cars are around 1.4, rally cars around 2.
@export var ride_frequency := 1.7
@export var damping_ratio := 0.5
@export var travel_up := 0.13
@export var travel_down := 0.13
## Anti-roll bars, N per metre of difference between left and right.
@export var anti_roll_front := 9000.0
@export var anti_roll_rear := 4000.0

@export_group("Engine")
## Torque in Nm at full throttle, evenly spaced from 0 rpm to max_rpm.
@export var torque_curve := PackedFloat32Array([60, 130, 170, 190, 185, 170, 140, 90])
@export var idle_rpm := 850.0
@export var max_rpm := 6300.0
@export var engine_inertia := 0.18
## Extra torque at full boost, as a share of the curve. 0 means no turbo.
@export var turbo_gain := 0.0
@export var turbo_start_rpm := 2000.0
@export var turbo_full_rpm := 3500.0
## Seconds to build most of the boost.
@export var turbo_lag := 0.7

@export_group("Drivetrain")
@export var gear_ratios := PackedFloat32Array([4.03, 2.16, 1.37, 1.0, 0.82])
@export var reverse_ratio := 3.68
@export var final_drive := 3.73
## 0 is rear-wheel drive, 1 front-wheel drive, 0.5 four-wheel drive.
@export_range(0.0, 1.0) var front_drive := 0.0
## Nm per rad/s between the wheels of an axle. 0 is an open differential.
@export var differential_lock := 80.0
@export var shift_time := 0.22

@export_group("Brakes and air")
## Total brake torque in Nm, and the share on the front wheels.
@export var brake_torque := 4200.0
@export_range(0.0, 1.0) var brake_front := 0.6
@export var handbrake_torque := 2600.0
## Drag coefficient times frontal area.
@export var drag_area := 0.92


func torque_at(rpm: float) -> float:
	var position := clampf(rpm / max_rpm, 0.0, 1.0) * (torque_curve.size() - 1)
	var i := mini(int(position), torque_curve.size() - 2)
	return lerpf(torque_curve[i], torque_curve[i + 1], position - i)


## Engine turns per wheel turn. Gear -1 is reverse, 0 neutral.
func ratio(gear: int) -> float:
	if gear == 0:
		return 0.0
	if gear < 0:
		return -reverse_ratio * final_drive
	return gear_ratios[gear - 1] * final_drive


## Where a wheel's hub is with the car at rest. Front left, front right, rear left, rear right.
func wheel_mount(index: int) -> Vector3:
	return Vector3(
		(-0.5 if index % 2 == 0 else 0.5) * (track_front if index < 2 else track_rear),
		wheel_radius,
		wheelbase * (-0.5 if index < 2 else 0.5)
	)


## Moves the wheels of a model that is only for show to where they belong. Returns them.
func place_wheels(shown: Node3D) -> Array[Node3D]:
	var wheels: Array[Node3D] = []
	for i in 4:
		var wheel: Node3D = shown.find_child(["WheelFL", "WheelFR", "WheelRL", "WheelRR"][i], true, false)
		wheel.position = wheel_mount(i)
		wheels.append(wheel)
	return wheels

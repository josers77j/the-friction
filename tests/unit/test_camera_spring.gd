class_name TestCameraSpring
extends GdUnitTestSuite


func test_impulse_displaces_and_converges_back_to_zero() -> void:
	var spring := CameraSpring.new()
	spring.configure(140.0, 16.0)
	spring.add_impulse(Vector3(0.0, -1.5, 0.0))

	var peak_displacement: float = 0.0
	for i in range(90):
		var val: Vector3 = spring.step(1.0 / 60.0)
		peak_displacement = maxf(peak_displacement, absf(val.y))

	assert_float(peak_displacement).is_greater(0.02)
	assert_float(spring.value.length()).is_less(0.005)


func test_large_delta_remains_numerically_stable() -> void:
	var spring := CameraSpring.new()
	spring.configure(160.0, 18.0)
	spring.add_impulse(Vector3(1.0, -1.0, 0.5))

	for i in range(10):
		var val: Vector3 = spring.step(0.2)
		assert_bool(is_finite(val.x) and is_finite(val.y) and is_finite(val.z)).is_true()

	assert_float(spring.value.length()).is_less(0.01)

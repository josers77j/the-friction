class_name TestWhiteboardCanvas
extends GdUnitTestSuite


func test_starts_transparent_draws_ink_erases_and_redraws() -> void:
	var canvas := WhiteboardCanvasSim.new()
	canvas.setup(128, 80)

	# 1. Inicialmente transparente (deja ver el texto del tutorial debajo)
	var mid := Vector2(0.5, 0.5)
	assert_float(canvas.get_pixel_at_uv(mid).a).is_equal_approx(0.0, 0.001)

	# 2. Dibujar trazo continuo con plumón -> pinta tinta oscura en inicio, medio y fin
	var ok_draw: bool = canvas.draw_segment(Vector2(0.2, 0.5), Vector2(0.8, 0.5), 3)
	assert_bool(ok_draw).is_true()
	var inked: Color = canvas.get_pixel_at_uv(mid)
	assert_float(inked.a).is_greater(0.9)
	assert_float(inked.r).is_less(0.25)

	# 3. Una pasada de borrador sobre zona virgen (texto tutorial) difumina parcialmente
	var virgin := Vector2(0.5, 0.2)
	canvas.erase_segment(virgin, virgin, 8, 0.45)
	var smudged: Color = canvas.get_pixel_at_uv(virgin)
	assert_float(smudged.a).is_greater(0.3)
	assert_float(smudged.a).is_less(0.95)

	# 4. Varias pasadas de borrador cubren completamente con blanco pizarra opaco
	for i in range(4):
		canvas.erase_segment(Vector2(0.2, 0.5), Vector2(0.8, 0.5), 10, 0.55)
		canvas.erase_segment(virgin, virgin, 10, 0.55)

	var erased_ink: Color = canvas.get_pixel_at_uv(mid)
	var erased_text: Color = canvas.get_pixel_at_uv(virgin)
	assert_float(erased_ink.a).is_greater_equal(0.98)
	assert_float(erased_ink.r).is_greater(0.85)
	assert_float(erased_text.a).is_greater_equal(0.98)
	assert_float(erased_text.r).is_greater(0.85)

	# 5. Volver a pintar con plumón sobre una zona borrada vuelve a escribir tinta oscura
	canvas.draw_segment(mid, mid, 3)
	var redrawn: Color = canvas.get_pixel_at_uv(mid)
	assert_float(redrawn.r).is_less(0.25)
	assert_float(redrawn.a).is_greater(0.9)
